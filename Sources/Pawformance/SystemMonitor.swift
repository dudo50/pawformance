import Foundation
import PawKit

/// Samples the machine once per second and keeps a minute of history for the sparklines.
final class SystemMonitor: ObservableObject {
    static let historyLength = 60

    @Published private(set) var snapshot = SystemSnapshot()
    @Published private(set) var history: [Metric: [Double]] = [:]
    @Published private(set) var gpuAvailable = true
    /// CPU temperature history, normalized 20–110 °C, for the Thermals sparkline.
    @Published private(set) var thermalHistory: [Double] = []
    let hasBattery: Bool

    private let cpu = CPUSampler()
    private let memory = MemorySampler()
    private let gpu = GPUSampler()
    private let network = NetworkSampler()
    private let storage = StorageSampler()
    private let diskIO = DiskIOSampler()
    private let battery = BatterySampler()
    private let healthQueue = DispatchQueue(label: "pawformance.battery-health", qos: .utility)
    /// Sensor discovery and reads happen here, never on the main thread.
    private let sensorQueue = DispatchQueue(label: "pawformance.sensors", qos: .utility)
    private var thermalSampler: ThermalSampler?
    private var lastHealthCheck: Date?
    private var timer: Timer?
    private var ticks = 0

    init() {
        hasBattery = battery.hasBattery
        sensorQueue.async { [weak self] in self?.thermalSampler = ThermalSampler() }
    }

    func start() {
        guard timer == nil else { return }
        sample()
        let t = Timer(timeInterval: 1, repeats: true) { [weak self] _ in self?.sample() }
        t.tolerance = 0.15
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    func setDemo(snapshot: SystemSnapshot, history: [Metric: [Double]], thermalHistory: [Double] = []) {
        self.snapshot = snapshot
        self.history = history
        self.thermalHistory = thermalHistory
    }

    private func applyThermals(_ reading: ThermalReading) {
        snapshot.thermals = reading.isEmpty ? nil : reading
        guard let cpu = reading.cpu else { return }
        thermalHistory.append(max(0, min(1, (cpu - 20) / 90)))
        if thermalHistory.count > Self.historyLength { thermalHistory.removeFirst(thermalHistory.count - Self.historyLength) }
    }

    private func sample() {
        var s = snapshot
        if let c = cpu.sample() {
            s.cpu = c.total
            s.perCore = c.perCore
        }
        if let m = memory.sample() {
            s.memoryUsed = m.used
            s.memoryTotal = m.total
        }
        if let n = network.sample() {
            s.netDown = n.down
            s.netUp = n.up
        }
        if let d = diskIO.sample() {
            s.diskRead = d.read
            s.diskWrite = d.write
        }
        // Capacity changes slowly, and macOS takes ~30 ms to work out purgeable space: once a minute.
        if ticks % 60 == 0, let v = storage.sample() {
            s.storageName = v.name
            s.storageUsed = v.used
            s.storageTotal = v.total
        }
        // Battery readings move slowly: every 5 seconds. Health (Apple's maximum capacity) at
        // launch and every 6 hours, off the main thread.
        if ticks % 5 == 0 { s.battery = battery.sample() }
        if hasBattery, lastHealthCheck.map({ Date().timeIntervalSince($0) > 6 * 3600 }) ?? true {
            lastHealthCheck = Date()
            healthQueue.async { [weak self] in
                guard let self else { return }
                self.battery.refreshHealth()
                let fresh = self.battery.sample()
                DispatchQueue.main.async { self.snapshot.battery = fresh }
            }
        }
        // Temperatures every 3 seconds, read off the main thread.
        if ticks % 3 == 0 {
            sensorQueue.async { [weak self] in
                guard let self, let sampler = self.thermalSampler, sampler.isAvailable else { return }
                let reading = sampler.sample()
                DispatchQueue.main.async { self.applyThermals(reading) }
            }
        }
        ticks += 1
        s.gpu = gpu.sample()
        if s.gpu == nil, gpuAvailable { gpuAvailable = false }

        var h = history
        for m in Metric.allCases {
            var values = h[m] ?? []
            values.append(s.load(m))
            if values.count > Self.historyLength { values.removeFirst(values.count - Self.historyLength) }
            h[m] = values
        }
        snapshot = s
        history = h
    }
}
