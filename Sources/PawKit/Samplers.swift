import Darwin
import Foundation
import IOKit

// Lightweight samplers built on the same kernel APIs Activity Monitor uses.
// Each `sample()` is a handful of syscalls; Pawformance calls them once per second.

public struct CPUUsage: Equatable {
    public var total: Double
    public var user: Double
    public var system: Double
    public var perCore: [Double]
}

public final class CPUSampler {
    private let host = mach_host_self()
    private var previous: [UInt32] = []

    public init() { _ = sample() }

    /// Usage since the previous call. Returns nil on the very first call.
    public func sample() -> CPUUsage? {
        var cpuCount: natural_t = 0
        var info: processor_info_array_t?
        var infoCount: mach_msg_type_number_t = 0
        guard host_processor_info(host, PROCESSOR_CPU_LOAD_INFO, &cpuCount, &info, &infoCount) == KERN_SUCCESS,
              let info else { return nil }
        defer {
            vm_deallocate(mach_task_self_, vm_address_t(bitPattern: info),
                          vm_size_t(Int(infoCount) * MemoryLayout<integer_t>.stride))
        }
        let ticks = (0..<Int(infoCount)).map { UInt32(bitPattern: info[$0]) }
        defer { previous = ticks }
        guard previous.count == ticks.count else { return nil }
        return Self.usage(current: ticks, previous: previous, cores: Int(cpuCount))
    }

    /// Pure math, separated for tests. Tick counters wrap, so subtraction wraps too.
    static func usage(current: [UInt32], previous: [UInt32], cores: Int) -> CPUUsage {
        let states = Int(CPU_STATE_MAX)
        var perCore: [Double] = []
        var user: UInt64 = 0, system: UInt64 = 0, all: UInt64 = 0
        for c in 0..<cores {
            func delta(_ state: Int32) -> UInt64 {
                let i = c * states + Int(state)
                return UInt64(current[i] &- previous[i])
            }
            let u = delta(CPU_STATE_USER) + delta(CPU_STATE_NICE)
            let s = delta(CPU_STATE_SYSTEM)
            let total = u + s + delta(CPU_STATE_IDLE)
            perCore.append(total == 0 ? 0 : Double(u + s) / Double(total))
            user += u; system += s; all += total
        }
        guard all > 0 else { return CPUUsage(total: 0, user: 0, system: 0, perCore: perCore) }
        return CPUUsage(total: Double(user + system) / Double(all), user: Double(user) / Double(all),
                        system: Double(system) / Double(all), perCore: perCore)
    }
}

public struct MemoryUsage: Equatable {
    public var used: UInt64
    public var total: UInt64
    public var fraction: Double { total == 0 ? 0 : Double(used) / Double(total) }
}

public final class MemorySampler {
    private let host = mach_host_self()
    public init() {}

    /// "Memory Used" as Activity Monitor defines it: app + wired + compressed.
    public func sample() -> MemoryUsage? {
        var stats = vm_statistics64()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64_data_t>.stride / MemoryLayout<integer_t>.stride)
        let kr = withUnsafeMutablePointer(to: &stats) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics64(host, HOST_VM_INFO64, $0, &count)
            }
        }
        guard kr == KERN_SUCCESS else { return nil }
        var pageSize: vm_size_t = 0
        host_page_size(host, &pageSize)
        let page = UInt64(pageSize)
        let anonymous = UInt64(stats.internal_page_count)
        let purgeable = UInt64(stats.purgeable_count)
        let app = (anonymous > purgeable ? anonymous - purgeable : 0) * page
        let wired = UInt64(stats.wire_count) * page
        let compressed = UInt64(stats.compressor_page_count) * page
        let total = ProcessInfo.processInfo.physicalMemory
        return MemoryUsage(used: min(total, app + wired + compressed), total: total)
    }
}

public struct NetworkRate: Equatable {
    public var down: Double // bytes per second
    public var up: Double
}

public final class NetworkSampler {
    private var last: (counters: [String: (UInt32, UInt32)], time: TimeInterval)?
    public init() { _ = sample() }

    public func sample() -> NetworkRate? {
        guard let counters = Self.counters() else { return nil }
        let now = ProcessInfo.processInfo.systemUptime
        defer { last = (counters, now) }
        guard let last, now > last.time else { return nil }
        var rx: UInt64 = 0, tx: UInt64 = 0
        for (name, c) in counters {
            guard let p = last.counters[name] else { continue }
            rx += UInt64(c.0 &- p.0) // 32-bit counters wrap; wrapping subtraction handles it
            tx += UInt64(c.1 &- p.1)
        }
        let dt = now - last.time
        return NetworkRate(down: Double(rx) / dt, up: Double(tx) / dt)
    }

    /// Byte counters per active, non-loopback interface.
    static func counters() -> [String: (UInt32, UInt32)]? {
        var head: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&head) == 0, let first = head else { return nil }
        defer { freeifaddrs(head) }
        var result: [String: (UInt32, UInt32)] = [:]
        for ptr in sequence(first: first, next: { $0.pointee.ifa_next }) {
            let ifa = ptr.pointee
            guard let addr = ifa.ifa_addr, addr.pointee.sa_family == UInt8(AF_LINK),
                  ifa.ifa_flags & UInt32(IFF_LOOPBACK) == 0, ifa.ifa_flags & UInt32(IFF_UP) != 0,
                  let data = ifa.ifa_data?.assumingMemoryBound(to: if_data.self) else { continue }
            result[String(cString: ifa.ifa_name)] = (data.pointee.ifi_ibytes, data.pointee.ifi_obytes)
        }
        return result
    }
}

public final class GPUSampler {
    public init() {}

    /// GPU utilisation 0...1 from the accelerator's performance statistics, or nil if unavailable.
    public func sample() -> Double? {
        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("IOAccelerator"), &iterator) == KERN_SUCCESS
        else { return nil }
        defer { IOObjectRelease(iterator) }
        var best: Double?
        var service = IOIteratorNext(iterator)
        while service != 0 {
            if let stats = IORegistryEntryCreateCFProperty(service, "PerformanceStatistics" as CFString, kCFAllocatorDefault, 0)?
                .takeRetainedValue() as? [String: Any],
               let value = (stats["Device Utilization %"] as? NSNumber) ?? (stats["GPU Activity(%)"] as? NSNumber) {
                best = max(best ?? 0, min(1, value.doubleValue / 100))
            }
            IOObjectRelease(service)
            service = IOIteratorNext(iterator)
        }
        return best
    }
}

public struct StorageUsage: Equatable {
    public var name: String
    public var used: UInt64
    public var total: UInt64
    public var free: UInt64 { total > used ? total - used : 0 }
    public var fraction: Double { total == 0 ? 0 : Double(used) / Double(total) }
}

public final class StorageSampler {
    public init() {}

    /// Capacity of the volume holding `path` (the startup disk by default). "Free" counts
    /// purgeable space as available, matching Finder and System Settings → Storage.
    public func sample(path: String = "/") -> StorageUsage? {
        let keys: Set<URLResourceKey> = [.volumeTotalCapacityKey, .volumeAvailableCapacityForImportantUsageKey,
                                         .volumeAvailableCapacityKey, .volumeLocalizedNameKey]
        guard let v = try? URL(fileURLWithPath: path).resourceValues(forKeys: keys),
              let total = v.volumeTotalCapacity, total > 0 else { return nil }
        let available = v.volumeAvailableCapacityForImportantUsage.map { UInt64(max(0, $0)) }
            ?? UInt64(max(0, v.volumeAvailableCapacity ?? 0))
        let t = UInt64(total)
        return StorageUsage(name: v.volumeLocalizedName ?? "Macintosh HD", used: t > available ? t - available : 0, total: t)
    }
}

public struct DiskIO: Equatable {
    public var read: Double // bytes per second
    public var write: Double
}

public final class DiskIOSampler {
    private var last: (read: UInt64, write: UInt64, time: TimeInterval)?
    public init() { _ = sample() }

    /// Read/write throughput across all block storage devices since the previous call.
    public func sample() -> DiskIO? {
        guard let totals = Self.totals() else { return nil }
        let now = ProcessInfo.processInfo.systemUptime
        defer { last = (totals.read, totals.write, now) }
        // A disk being ejected makes the totals drop; skip that one sample.
        guard let last, now > last.time, totals.read >= last.read, totals.write >= last.write else { return nil }
        let dt = now - last.time
        return DiskIO(read: Double(totals.read - last.read) / dt, write: Double(totals.write - last.write) / dt)
    }

    /// Lifetime byte counters from every IOBlockStorageDriver (the source iostat uses).
    static func totals() -> (read: UInt64, write: UInt64)? {
        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("IOBlockStorageDriver"), &iterator) == KERN_SUCCESS
        else { return nil }
        defer { IOObjectRelease(iterator) }
        var read: UInt64 = 0, write: UInt64 = 0, found = false
        var service = IOIteratorNext(iterator)
        while service != 0 {
            if let stats = IORegistryEntryCreateCFProperty(service, "Statistics" as CFString, kCFAllocatorDefault, 0)?
                .takeRetainedValue() as? [String: Any] {
                if let r = stats["Bytes (Read)"] as? NSNumber { read &+= r.uint64Value; found = true }
                if let w = stats["Bytes (Write)"] as? NSNumber { write &+= w.uint64Value }
            }
            IOObjectRelease(service)
            service = IOIteratorNext(iterator)
        }
        return found ? (read, write) : nil
    }
}
