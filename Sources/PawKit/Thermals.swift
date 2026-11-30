import Foundation
import IOKit

/// Temperatures and fan speeds.
public struct ThermalReading: Equatable {
    /// Average of the CPU sensors, °C.
    public var cpu: Double?
    /// Hottest CPU sensor, °C.
    public var cpuMax: Double?
    public var gpu: Double?
    public var ssd: Double?
    public var battery: Double?
    /// Current speed of each fan, RPM.
    public var fans: [Int] = []
    /// Maximum speed of each fan, RPM (0 when unknown).
    public var fanMax: [Int] = []

    public init(cpu: Double? = nil, cpuMax: Double? = nil, gpu: Double? = nil, ssd: Double? = nil,
                battery: Double? = nil, fans: [Int] = [], fanMax: [Int] = []) {
        self.cpu = cpu; self.cpuMax = cpuMax; self.gpu = gpu; self.ssd = ssd; self.battery = battery
        self.fans = fans; self.fanMax = fanMax
    }

    public var isEmpty: Bool { cpu == nil && gpu == nil && ssd == nil && battery == nil && fans.isEmpty }
}

/// Reads temperatures and fans on any Mac, old or new.
///
/// Sources, in order of preference for each sensor group:
/// 1. **HID sensor hub** (Apple silicon, every generation). Per-core sensors where the chip names
///    them (M1/M2 "pACC/eACC MTR"), otherwise the PMU die sensors that newer chips expose.
/// 2. **SMC** (every Mac). Keys are discovered at runtime rather than hard-coded per chip, so new
///    models work without an update: Apple silicon `Tp/Te/Tf` CPU, `Tg` GPU; Intel `TC` CPU,
///    `TG` GPU; `TH` SSD and `TB?T` battery on both. Fans (`F?Ac`) always come from the SMC.
///
/// Discovery runs once, in `init` (call it off the main thread). Each `sample()` then reads only
/// the dozen or so sensors that matter. Not thread-safe: use one sampler from one queue.
public final class ThermalSampler {
    public enum Group: CaseIterable { case cpu, cpuFallback, gpu, ssd, battery }

    private let hid: HIDTemperatureSensors?
    private let smc: SMC?
    private var smcKeys: [Group: [String]] = [:]
    private var fanCount = 0
    private var fanMax: [Int] = []

    public init(useHID: Bool = true, useSMC: Bool = true) {
        hid = useHID ? HIDTemperatureSensors() : nil
        smc = useSMC ? SMC() : nil
        guard let smc else { return }
        fanCount = min(8, Int(smc.read("FNum") ?? 0))
        fanMax = (0..<fanCount).map { Int(smc.read("F\($0)Mx") ?? 0) }
        // Only enumerate SMC sensors for groups the HID hub doesn't cover (always on Intel).
        let missing = Group.allCases.filter { $0 != .cpuFallback && hid?.has($0) != true }
        if !missing.isEmpty {
            for key in smc.allKeys() where key.hasPrefix("T") {
                guard let group = Self.group(forSMCKey: key, appleSilicon: Self.isAppleSilicon), missing.contains(group),
                      let t = smc.read(key), Self.plausible(t) else { continue }
                smcKeys[group, default: []].append(key)
            }
            for (group, keys) in smcKeys { smcKeys[group] = Self.preferLiveReadings(keys) }
        }
    }

    /// True when at least one temperature or fan can be read.
    public var isAvailable: Bool {
        Group.allCases.contains { hid?.has($0) == true || !(smcKeys[$0] ?? []).isEmpty } || fanCount > 0
    }

    public func sample() -> ThermalReading {
        var r = ThermalReading()
        let cpu = values(.cpu)
        if !cpu.isEmpty {
            r.cpu = cpu.reduce(0, +) / Double(cpu.count)
            r.cpuMax = cpu.max()
        }
        r.gpu = Self.average(values(.gpu))
        r.ssd = Self.average(values(.ssd))
        r.battery = Self.average(values(.battery))
        if let smc {
            r.fans = (0..<fanCount).compactMap { smc.read("F\($0)Ac").map { Int(max(0, $0).rounded()) } }
            r.fanMax = fanMax
        }
        return r
    }

    /// Diagnostics: every SMC temperature key with a plausible reading, and its group.
    public func smcTemperatureSensors() -> [(key: String, celsius: Double, group: Group?)] {
        guard let smc else { return [] }
        return smc.allKeys().filter { $0.hasPrefix("T") }.compactMap { key in
            guard let t = smc.read(key), Self.plausible(t) else { return nil }
            return (key, t, Self.group(forSMCKey: key, appleSilicon: Self.isAppleSilicon))
        }
    }

    private func values(_ group: Group) -> [Double] {
        if let hid, hid.has(group) { return hid.read(group) }
        guard let smc else { return [] }
        return (smcKeys[group] ?? []).compactMap { smc.read($0) }.filter(Self.plausible)
    }

    // MARK: Classification (pure, unit-tested against names from many Mac generations)

    static var isAppleSilicon: Bool {
        #if arch(arm64)
        return true
        #else
        return false
        #endif
    }

    static func plausible(_ t: Double) -> Bool { t > 1 && t < 130 }

    static func average(_ values: [Double]) -> Double? {
        values.isEmpty ? nil : values.reduce(0, +) / Double(values.count)
    }

    /// Group for an HID sensor name ("pACC MTR Temp Sensor2", "PMU tdie3", "GPU MTR Temp Sensor1"...).
    public static func group(forSensor name: String) -> Group? {
        let n = name.lowercased()
        if n.contains("pacc") || n.contains("eacc") || n.contains("cpu") && n.contains("temp") { return .cpu }
        if n.contains("tdie") { return .cpuFallback }
        if n.hasPrefix("gpu") && n.contains("temp") { return .gpu }
        if n.hasPrefix("nand") || n.contains("ssd") { return .ssd }
        if n.contains("gas gauge") || n.hasPrefix("battery") { return .battery }
        return nil
    }

    /// Group for an SMC temperature key. CPU and GPU key families differ between Apple silicon and
    /// Intel (on Intel, `Tp..` is the power supply, not a CPU core).
    public static func group(forSMCKey key: String, appleSilicon: Bool) -> Group? {
        let c = Array(key)
        guard c.count == 4, c[0] == "T" else { return nil }
        if appleSilicon {
            if c[1] == "p" || c[1] == "e" || c[1] == "f" { return .cpu }   // Tp09, Te05, Tf04...
            if c[1] == "g" { return .gpu }                                  // Tg05, Tg0D...
        } else {
            if c[1] == "C", c[2].isNumber { return .cpu }                   // TC0P, TC0D, TC1C...
            if c[1] == "G", c[2].isNumber { return .gpu }                   // TG0P, TG0D...
        }
        if c[1] == "H", c[2].isNumber { return .ssd }                       // TH0a, TH0x...
        if c[1] == "B", c[2].isNumber, c[3] == "T" { return .battery }      // TB0T, TB1T...
        return nil
    }

    /// Recent Apple silicon firmware reports each sensor four ways (`Tp2a`, `Tp2b`, `Tp2x`, `Tp2z`);
    /// only the `a` variant is the live reading (the others track peaks). Keys without that
    /// pattern, as on older Macs, are kept as they are.
    public static func preferLiveReadings(_ keys: [String]) -> [String] {
        let set = Set(keys)
        return keys.filter { key in
            let stem = key.dropLast()
            let isQuartet = ["a", "z"].allSatisfy { set.contains(stem + $0) }
            return !isQuartet || key.hasSuffix("a")
        }
    }

    /// Decodes an SMC value of the given type (four-character code) from its raw bytes.
    public static func decodeSMC(type: String, bytes b: [UInt8]) -> Double? {
        switch type {
        case "flt ": return b.count >= 4 ? Double(Float(bitPattern: UInt32(b[0]) | UInt32(b[1]) << 8 | UInt32(b[2]) << 16 | UInt32(b[3]) << 24)) : nil
        case "fpe2": return b.count >= 2 ? Double(UInt16(b[0]) << 6 | UInt16(b[1]) >> 2) : nil
        case "sp78": return b.count >= 2 ? Double(Int16(bitPattern: UInt16(b[0]) << 8 | UInt16(b[1]))) / 256 : nil
        case "ui8 ": return b.first.map(Double.init)
        case "ui16": return b.count >= 2 ? Double(UInt16(b[0]) << 8 | UInt16(b[1])) : nil
        case "ui32": return b.count >= 4 ? Double(UInt32(b[0]) << 24 | UInt32(b[1]) << 16 | UInt32(b[2]) << 8 | UInt32(b[3])) : nil
        default: return nil
        }
    }
}

#if APPSTORE
// MARK: - App Store builds

// The App Sandbox can't open the SMC, and App Review rejects the private sensor-hub functions,
// so App Store builds have no temperature or fan sources: only macOS's thermal pressure state.
// These stand-ins keep ThermalSampler's logic in one place; the real readers aren't compiled in.
private final class HIDTemperatureSensors {
    init?() { return nil }
    func has(_ group: ThermalSampler.Group) -> Bool { false }
    func read(_ group: ThermalSampler.Group) -> [Double] { [] }
}

private final class SMC {
    init?() { return nil }
    func read(_ key: String) -> Double? { nil }
    func allKeys() -> [String] { [] }
}
#else
// MARK: - Apple silicon sensor hub

/// The IOHIDEventSystem temperature sensors on Apple silicon. These functions are exported by
/// IOKit but not declared in its public headers, so they're looked up at runtime: if any is
/// missing (Intel Macs, future changes), this source is simply skipped.
private final class HIDTemperatureSensors {
    private typealias CreateFn = @convention(c) (CFAllocator?) -> Unmanaged<CFTypeRef>?
    private typealias SetMatchingFn = @convention(c) (CFTypeRef, CFDictionary) -> Int32
    private typealias CopyServicesFn = @convention(c) (CFTypeRef) -> Unmanaged<CFArray>?
    private typealias CopyPropertyFn = @convention(c) (CFTypeRef, CFString) -> Unmanaged<CFTypeRef>?
    private typealias CopyEventFn = @convention(c) (CFTypeRef, Int64, Int32, Int64) -> Unmanaged<CFTypeRef>?
    private typealias GetFloatFn = @convention(c) (CFTypeRef, Int32) -> Double

    private static let temperatureEvent: Int64 = 15 // kIOHIDEventTypeTemperature
    private let client: CFTypeRef
    private let copyEvent: CopyEventFn
    private let getFloat: GetFloatFn
    private var sensors: [ThermalSampler.Group: [CFTypeRef]] = [:]

    init?() {
        guard let lib = dlopen("/System/Library/Frameworks/IOKit.framework/IOKit", RTLD_LAZY),
              let create = dlsym(lib, "IOHIDEventSystemClientCreate"),
              let setMatching = dlsym(lib, "IOHIDEventSystemClientSetMatching"),
              let copyServices = dlsym(lib, "IOHIDEventSystemClientCopyServices"),
              let copyProperty = dlsym(lib, "IOHIDServiceClientCopyProperty"),
              let copyEvent = dlsym(lib, "IOHIDServiceClientCopyEvent"),
              let getFloat = dlsym(lib, "IOHIDEventGetFloatValue"),
              let client = unsafeBitCast(create, to: CreateFn.self)(kCFAllocatorDefault)?.takeRetainedValue()
        else { return nil }
        self.client = client
        self.copyEvent = unsafeBitCast(copyEvent, to: CopyEventFn.self)
        self.getFloat = unsafeBitCast(getFloat, to: GetFloatFn.self)

        // Temperature sensors live on the vendor usage page 0xff00, usage 5.
        _ = unsafeBitCast(setMatching, to: SetMatchingFn.self)(client, ["PrimaryUsagePage": 0xff00, "PrimaryUsage": 5] as CFDictionary)
        let services = (unsafeBitCast(copyServices, to: CopyServicesFn.self)(client)?.takeRetainedValue() as? [CFTypeRef]) ?? []
        let copyName = unsafeBitCast(copyProperty, to: CopyPropertyFn.self)
        for service in services {
            guard let name = copyName(service, "Product" as CFString)?.takeRetainedValue() as? String,
                  let group = ThermalSampler.group(forSensor: name) else { continue }
            sensors[group, default: []].append(service)
        }
        // Prefer per-core sensors; newer chips only name their die sensors.
        if sensors[.cpu, default: []].isEmpty { sensors[.cpu] = sensors[.cpuFallback] }
        sensors[.cpuFallback] = nil
        // Drop sensors that don't report anything sensible right now (e.g. parked at -21.7 °C).
        for (group, list) in sensors { sensors[group] = list.filter { value($0).map(ThermalSampler.plausible) ?? false } }
    }

    func has(_ group: ThermalSampler.Group) -> Bool { !(sensors[group] ?? []).isEmpty }

    func read(_ group: ThermalSampler.Group) -> [Double] {
        (sensors[group] ?? []).compactMap(value).filter(ThermalSampler.plausible)
    }

    private func value(_ service: CFTypeRef) -> Double? {
        guard let event = copyEvent(service, Self.temperatureEvent, 0, 0)?.takeRetainedValue() else { return nil }
        return getFloat(event, Int32(Self.temperatureEvent << 16))
    }
}

// MARK: - System Management Controller

/// Minimal read-only SMC client (Intel and Apple silicon).
private final class SMC {
    private struct KeyData {
        struct Version { var major: UInt8 = 0, minor: UInt8 = 0, build: UInt8 = 0, reserved: UInt8 = 0; var release: UInt16 = 0 }
        struct PLimit { var version: UInt16 = 0, length: UInt16 = 0; var cpu: UInt32 = 0, gpu: UInt32 = 0, mem: UInt32 = 0 }
        struct KeyInfo { var dataSize: UInt32 = 0, dataType: UInt32 = 0; var attributes: UInt8 = 0 }
        var key: UInt32 = 0
        var version = Version()
        var pLimit = PLimit()
        var keyInfo = KeyInfo()
        var padding: UInt16 = 0
        var result: UInt8 = 0
        var status: UInt8 = 0
        var command: UInt8 = 0
        var data32: UInt32 = 0
        var bytes: (UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8,
                    UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8)
            = (0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0)
    }

    private enum Command: UInt8 { case read = 5, keyAtIndex = 8, keyInfo = 9 }
    private var connection: io_connect_t = 0
    private var infoCache: [UInt32: KeyData.KeyInfo] = [:]

    init?() {
        guard MemoryLayout<KeyData>.stride == 80 else { return nil } // must match the kernel's struct
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSMC"))
        guard service != 0 else { return nil }
        defer { IOObjectRelease(service) }
        guard IOServiceOpen(service, mach_task_self_, 0, &connection) == kIOReturnSuccess else { return nil }
    }

    deinit { IOServiceClose(connection) }

    private static func code(_ s: String) -> UInt32 { s.utf8.reduce(0) { $0 << 8 | UInt32($1) } }
    private static func string(_ c: UInt32) -> String {
        String(bytes: [UInt8(c >> 24 & 0xff), UInt8(c >> 16 & 0xff), UInt8(c >> 8 & 0xff), UInt8(c & 0xff)], encoding: .ascii) ?? ""
    }

    private func call(_ input: inout KeyData) -> KeyData? {
        var output = KeyData()
        var size = MemoryLayout<KeyData>.stride
        let kr = IOConnectCallStructMethod(connection, 2, &input, MemoryLayout<KeyData>.stride, &output, &size)
        return kr == kIOReturnSuccess && output.result == 0 ? output : nil
    }

    private func info(_ k: UInt32) -> KeyData.KeyInfo? {
        if let cached = infoCache[k] { return cached }
        var input = KeyData()
        input.key = k
        input.command = Command.keyInfo.rawValue
        guard let out = call(&input) else { return nil }
        infoCache[k] = out.keyInfo
        return out.keyInfo
    }

    /// Every key the SMC knows (a few hundred to a couple of thousand, depending on the Mac).
    func allKeys() -> [String] {
        guard let count = read("#KEY"), count > 0, count < 10_000 else { return [] }
        return (0..<Int(count)).compactMap { i in
            var input = KeyData()
            input.command = Command.keyAtIndex.rawValue
            input.data32 = UInt32(i)
            return call(&input).map { Self.string($0.key) }
        }
    }

    /// Reads a numeric key, or nil if the key doesn't exist on this Mac.
    func read(_ key: String) -> Double? {
        let k = Self.code(key)
        guard let info = info(k), info.dataSize > 0, info.dataSize <= 32 else { return nil }
        var input = KeyData()
        input.key = k
        input.keyInfo.dataSize = info.dataSize
        input.command = Command.read.rawValue
        guard let out = call(&input) else { return nil }
        let bytes = withUnsafeBytes(of: out.bytes) { Array($0.prefix(Int(info.dataSize))) }
        return ThermalSampler.decodeSMC(type: Self.string(info.dataType), bytes: bytes)
    }
}
#endif
