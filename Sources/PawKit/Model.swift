import Foundation

/// What drives the runner's speed.
public enum Metric: String, CaseIterable, Identifiable, Sendable {
    case cpu, gpu, memory, network, disk
    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .cpu: return String(localized: "CPU")
        case .gpu: return String(localized: "GPU")
        case .memory: return String(localized: "Memory")
        case .network: return String(localized: "Network")
        case .disk: return String(localized: "Disk")
        }
    }
}

/// How eager the runner is.
public enum Pace: String, CaseIterable, Identifiable, Sendable {
    case chill, normal, zoomies
    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .chill: return String(localized: "Chill")
        case .normal: return String(localized: "Pace.Normal", defaultValue: "Normal", comment: "Pace: neither chill nor zoomies")
        case .zoomies: return String(localized: "Zoomies")
        }
    }
    var multiplier: Double {
        switch self {
        case .chill: return 0.7
        case .normal: return 1.0
        case .zoomies: return 1.45
        }
    }
}

/// Frame-rate ceiling. Pawformance never redraws faster than the stride needs.
public enum EnergyMode: String, CaseIterable, Identifiable, Sendable {
    case saver, balanced, smooth
    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .saver: return String(localized: "Saver")
        case .balanced: return String(localized: "Balanced")
        case .smooth: return String(localized: "Smooth")
        }
    }
    public var maxFPS: Double {
        switch self {
        case .saver: return 10
        case .balanced: return 24
        case .smooth: return 30
        }
    }
}

public enum Animator {
    /// Strides per second for a load in 0...1. Gentle trot when idle, full sprint at 100%.
    public static func strideRate(load: Double, pace: Pace = .normal) -> Double {
        let l = max(0, min(1, load.isFinite ? load : 0))
        return (0.55 + 3.0 * pow(l, 0.85)) * pace.multiplier
    }

    /// Seconds until the next frame is due, clamped to the energy budget.
    public static func frameInterval(strideRate: Double, frames: Int, maxFPS: Double) -> Double {
        let ideal = 1 / max(0.05, strideRate * Double(frames))
        return min(0.5, max(1 / maxFPS, ideal))
    }
}

/// One reading of the whole machine.
public struct SystemSnapshot: Equatable {
    public var cpu: Double = 0
    public var perCore: [Double] = []
    public var gpu: Double?
    public var memoryUsed: UInt64 = 0
    public var memoryTotal: UInt64 = 0
    public var netDown: Double = 0
    public var netUp: Double = 0
    public var storageName = "Macintosh HD"
    public var storageUsed: UInt64 = 0
    public var storageTotal: UInt64 = 0
    public var diskRead: Double = 0
    public var diskWrite: Double = 0
    public var battery: BatteryStatus?
    public var thermals: ThermalReading?

    public init() {}

    public var memory: Double { memoryTotal == 0 ? 0 : Double(memoryUsed) / Double(memoryTotal) }

    /// Fraction of the startup disk in use.
    public var storage: Double { storageTotal == 0 ? 0 : Double(storageUsed) / Double(storageTotal) }
    public var storageFree: UInt64 { storageTotal > storageUsed ? storageTotal - storageUsed : 0 }

    /// Disk throughput on a log scale: 1 KB/s ≈ 0, 1 MB/s = 0.5, 1 GB/s = 1.
    public var diskLoad: Double {
        let kb = (diskRead + diskWrite) / 1024
        return max(0, min(1, log10(1 + kb) / log10(1 + 1024 * 1024)))
    }

    /// Network throughput on a log scale: 1 KB/s ≈ 0, 100 KB/s ≈ 0.4, 10 MB/s ≈ 0.8, 100 MB/s = 1.
    public var networkLoad: Double {
        let kb = (netDown + netUp) / 1024
        return max(0, min(1, log10(1 + kb) / log10(1 + 100 * 1024)))
    }

    public func load(_ m: Metric) -> Double {
        switch m {
        case .cpu: return cpu
        case .gpu: return gpu ?? 0
        case .memory: return memory
        case .network: return networkLoad
        case .disk: return diskLoad
        }
    }

    /// Short text for the menu bar.
    public func label(_ m: Metric) -> String {
        switch m {
        case .network: return Format.rate(netDown + netUp, compact: true)
        case .disk: return Format.rate(diskRead + diskWrite, compact: true)
        default: return Format.percent(load(m))
        }
    }
}

public enum Format {
    public static func percent(_ v: Double) -> String {
        "\(Int((max(0, min(1, v)) * 100).rounded()))%"
    }

    /// Memory in binary gigabytes: 24.48 GB, or 32 GB for a whole size like installed RAM.
    public static func bytes(_ b: UInt64) -> String { "\(gigabytes(b)) GB" }

    /// The number alone, for "24.48 of 32 GB": two decimals, none for a whole number of gigabytes.
    public static func gigabytes(_ b: UInt64) -> String {
        let gib: UInt64 = 1_073_741_824
        return b % gib == 0 ? "\(b / gib)" : String(format: "%.2f", Double(b) / Double(gib))
    }

    /// Disk sizes in decimal units, like Finder: 512 GB, 994 GB, 1.82 TB.
    public static func storage(_ b: UInt64) -> String {
        let gb = Double(b) / 1_000_000_000
        if gb >= 1000 { return String(format: "%.2f TB", gb / 1000) }
        if gb >= 100 { return String(format: "%.0f GB", gb) }
        if gb >= 1 { return String(format: "%.1f GB", gb) }
        return String(format: "%.0f MB", gb * 1000)
    }

    /// 0 B/s, 512 B/s, 12 KB/s, 1.4 MB/s. Compact drops the "/s" and the space.
    public static func rate(_ bps: Double, compact: Bool = false) -> String {
        let units = ["B", "KB", "MB", "GB"]
        var v = max(0, bps), i = 0
        while v >= 1000, i < units.count - 1 { v /= 1024; i += 1 }
        let number = (v < 10 && i > 0) ? String(format: "%.1f", v) : String(format: "%.0f", v)
        return compact ? "\(number)\(units[i].prefix(1))" : "\(number) \(units[i])/s"
    }

    /// 0:45, 5:29 (hours:minutes).
    public static func duration(minutes: Int) -> String {
        String(format: "%d:%02d", minutes / 60, minutes % 60)
    }

    public static func uptime(_ seconds: TimeInterval) -> String {
        let s = Int(seconds), d = s / 86400, h = (s % 86400) / 3600, m = (s % 3600) / 60
        if d > 0 { return String(localized: "\(d)d \(h)h", comment: "Uptime: days and hours") }
        if h > 0 { return String(localized: "\(h)h \(m)m", comment: "Uptime: hours and minutes") }
        return String(localized: "\(m)m", comment: "Uptime: minutes")
    }
}
