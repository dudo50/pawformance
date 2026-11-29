import Foundation
import Testing
@testable import PawKit

/// Sensor naming differs across Mac generations; these names come from real machines.
@Suite struct ThermalCompatibilityTests {
    @Test func appleSiliconHIDSensorNames() {
        typealias G = ThermalSampler.Group
        let cases: [(String, G?)] = [
            ("pACC MTR Temp Sensor2", .cpu), ("eACC MTR Temp Sensor0", .cpu),      // M1 / M2 per-core
            ("PMU tdie1", .cpuFallback), ("PMU2 tdie8", .cpuFallback),             // M3 / M4 and later die sensors
            ("GPU MTR Temp Sensor1", .gpu), ("NAND CH0 temp", .ssd), ("gas gauge battery", .battery),
            ("PMU tdev1", nil), ("PMU tcal", nil), ("SOC MTR Temp Sensor0", nil),  // not CPU cores
            ("ANE MTR Temp Sensor1", nil), ("ISP MTR Temp Sensor5", nil),
        ]
        for (name, expected) in cases {
            #expect(ThermalSampler.group(forSensor: name) == expected, "\(name)")
        }
    }

    @Test func smcKeysOnAppleSilicon() {
        typealias G = ThermalSampler.Group
        let cases: [(String, G?)] = [
            ("Tp2a", .cpu), ("Tp09", .cpu), ("Te0a", .cpu), ("Tf04", .cpu),        // M1, M2, M3+ CPU families
            ("Tg05", .gpu), ("TH0x", .ssd), ("TB0T", .battery),
            ("Ts0P", nil), ("Tc0a", nil), ("TaMP", nil), ("TCHP", nil), ("FNum", nil),
        ]
        for (key, expected) in cases {
            #expect(ThermalSampler.group(forSMCKey: key, appleSilicon: true) == expected, "\(key)")
        }
    }

    @Test func smcKeysOnIntel() {
        typealias G = ThermalSampler.Group
        let cases: [(String, G?)] = [
            ("TC0P", .cpu), ("TC0D", .cpu), ("TC1C", .cpu), ("TG0P", .gpu), ("TG0D", .gpu),
            ("TH0a", .ssd), ("TB1T", .battery),
            ("Tp0P", nil),   // Intel: power supply, not a CPU core
            ("TCXC", nil), ("TA0P", nil), ("Tm0P", nil),
        ]
        for (key, expected) in cases {
            #expect(ThermalSampler.group(forSMCKey: key, appleSilicon: false) == expected, "\(key)")
        }
    }

    @Test func prefersLiveReadingsOverPeaks() {
        let keys = ["Tp2a", "Tp2b", "Tp2x", "Tp2z", "Tp09", "Tp0T", "Te0a", "Te0b", "Te0x", "Te0z"]
        #expect(ThermalSampler.preferLiveReadings(keys) == ["Tp2a", "Tp09", "Tp0T", "Te0a"])
        #expect(ThermalSampler.preferLiveReadings(["TC0P", "TC0D"]) == ["TC0P", "TC0D"])
    }

    @Test func decodesSMCDataTypes() {
        #expect(ThermalSampler.decodeSMC(type: "flt ", bytes: Array(withUnsafeBytes(of: Float(45.5).bitPattern.littleEndian, Array.init))) == 45.5)
        #expect(ThermalSampler.decodeSMC(type: "fpe2", bytes: [0x1C, 0xE8]) == 1850)  // Intel fan rpm
        #expect(ThermalSampler.decodeSMC(type: "sp78", bytes: [0x2D, 0x80]) == 45.5)  // Intel temperature
        #expect(ThermalSampler.decodeSMC(type: "ui8 ", bytes: [2]) == 2)
        #expect(ThermalSampler.decodeSMC(type: "ui16", bytes: [0x1C, 0x20]) == 7200)
        #expect(ThermalSampler.decodeSMC(type: "ch8*", bytes: [1, 2]) == nil)
        #expect(ThermalSampler.decodeSMC(type: "flt ", bytes: [1]) == nil)
    }

    @Test func liveReadingsAreSane() {
        let sampler = ThermalSampler()
        guard sampler.isAvailable else { return } // VMs (like CI runners) have no sensors
        let r = sampler.sample()
        for t in [r.cpu, r.cpuMax, r.gpu, r.ssd, r.battery].compactMap({ $0 }) {
            #expect((1...130).contains(t))
        }
        if let avg = r.cpu, let hottest = r.cpuMax { #expect(hottest >= avg) }
        #expect(r.fans.allSatisfy { $0 >= 0 && $0 < 20_000 })
    }

    @Test func batteryConditionWithoutCapacity() throws {
        // Older macOS / Intel: only a condition string.
        let json = #"{"SPPowerDataType":[{"sppower_battery_health_info":{"sppower_battery_cycle_count":912,"sppower_battery_health":"Fair"}}]}"#
        let parsed = try #require(BatterySampler.parseAppleHealth(Data(json.utf8)))
        #expect(parsed.capacity == nil)
        #expect(parsed.condition == "Fair")
    }
}
