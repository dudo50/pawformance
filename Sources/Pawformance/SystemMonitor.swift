import Foundation
import PawKit

/// Samples the machine once per second and keeps a minute of history for the sparklines.
final class SystemMonitor: ObservableObject {
    static let historyLength = 60

    @Published private(set) var snapshot = SystemSnapshot()
    @Published private(set) var history: [Metric: [Double]] = [:]
    @Published private(set) var gpuAvailable = true

    private let cpu = CPUSampler()
    private let memory = MemorySampler()
    private let gpu = GPUSampler()
    private let network = NetworkSampler()
    private var timer: Timer?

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

    func setDemo(snapshot: SystemSnapshot, history: [Metric: [Double]]) {
        self.snapshot = snapshot
        self.history = history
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
