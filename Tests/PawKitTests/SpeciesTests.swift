import CoreGraphics
import Foundation
import Testing
@testable import PawKit

@Suite struct SpeciesTests {
    @Test func idsAreUnique() {
        #expect(Set(Species.all.map(\.id)).count == Species.all.count)
    }

    @Test func unknownIDFallsBackToCat() {
        #expect(Species.named("unicorn").id == "cat")
    }

    /// Every frame of every animal must be finite and stay inside the menu bar canvas.
    @Test(arguments: Species.all)
    func everyFrameFitsTheCanvas(species: Species) {
        let canvas = CGRect(origin: .zero, size: RunnerSprite.canvas).insetBy(dx: -0.01, dy: -0.01)
        let sprite = RunnerSprite(species: species)
        #expect(sprite.run.count == RunnerSprite.runFrameCount)
        #expect(sprite.nap.count == RunnerSprite.napFrameCount)
        for (i, frame) in (sprite.run + sprite.turbo).enumerated() {
            let b = frame.bounds
            #expect(!(b.isNull || b.isInfinite || b.minX.isNaN), "\(species.id) frame \(i) has bad bounds")
            #expect(canvas.contains(b), "\(species.id) frame \(i) \(b) leaves the canvas")
            #expect(!frame.holes.isEmpty, "\(species.id) should have an eye")
        }
        for (i, frame) in sprite.nap.enumerated() {
            #expect(canvas.contains(frame.bounds), "\(species.id) nap frame \(i) leaves the canvas")
        }
        for (kind, frames) in sprite.tricks {
            for (i, frame) in frames.enumerated() {
                let b = frame.bounds
                #expect(!(b.isNull || b.minX.isNaN), "\(species.id) \(kind) frame \(i) has bad bounds")
                #expect(canvas.contains(b), "\(species.id) \(kind) frame \(i) \(b) leaves the canvas")
            }
        }
    }

    @Test(arguments: Species.all)
    func everyAnimalHasItsQuirks(species: Species) {
        let sprite = RunnerSprite(species: species)
        #expect(!species.quirk.isEmpty)
        #expect(species.tricks.count >= 2, "\(species.id) should have several quirky moves")
        #expect(Set(species.tricks).count == species.tricks.count)
        func outline(_ f: SpriteFrame) -> CGRect { f.solid.reduce(CGRect.null) { $0.union($1.boundingBoxOfPath) } }
        for kind in species.tricks {
            #expect(RunnerRenderer.trickDuration(kind) > 0.5)
            if kind == .zoomies {
                #expect(sprite.tricks[kind] == nil, "zoomies are a speed burst, not frames")
            } else {
                let frames = sprite.tricks[kind] ?? []
                #expect(frames.count == RunnerSprite.trickFrameCount, "\(species.id) \(kind)")
                // The move actually moves: some frame's outline differs from the first.
                if let first = frames.first {
                    #expect(frames.contains { outline($0) != outline(first) }, "\(species.id) \(kind)")
                }
            }
        }
    }

    @Test func napStylesAreDistinct() {
        #expect(Set(Species.all.map(\.napStyle)).count >= 6)
        #expect(Species.horse.napStyle == .standing && Species.corgi.napStyle == .sploot && Species.hamster.wheelRadius > 0)
    }

    /// The lowest paw touches the ground somewhere in the stride.
    @Test(arguments: Species.all)
    func runnersTouchTheGround(species: Species) {
        let lowest = RunnerSprite(species: species).run.map { $0.bounds.minY }.min()!
        #expect(lowest < 0.5, "\(species.id) never lands")
    }

    /// Elbows point back and stifles point forward in every frame of every stride, and a
    /// planted paw stays where it was put: it only slides back with the ground, never up or down.
    @Test(arguments: Species.all.filter { $0.plan == .quadruped })
    func legsBendTheRightWay(species: Species) {
        let g = species.locomotion
        for i in 0..<48 {
            let t = CGFloat(i) / 48
            let p = RunnerRenderer.runPose(species, t: t)
            // How far the lower bone turns back (+) from the upper one, as an angle in (−π, π].
            func bend(_ a: [CGFloat]) -> CGFloat { atan2(sin(a[0] - a[1]), cos(a[0] - a[1])) }
            for (leg, front) in [(p.frontFar, true), (p.frontNear, true), (p.hindFar, false), (p.hindNear, false)] {
                let b = bend(leg.joints!)
                if front {
                    #expect(b <= 0.01, "\(species.id) elbow bends forward at t=\(t)")
                } else {
                    #expect(b >= -0.01, "\(species.id) stifle bends backward at t=\(t)")
                }
            }
            for (cycle, touchdown) in [(g.front, g.touchdown.0), (g.hind, g.touchdown.3)] {
                let u = (t - touchdown) - floor(t - touchdown)
                if u < cycle.duty { #expect(Locomotion.foot(cycle, phase: u).y == 0, "\(species.id) planted paw lifts") }
            }
        }
    }
}

@Suite struct AnimatorTests {
    @Test func strideRateGrowsWithLoad() {
        var last = 0.0
        for l in stride(from: 0.0, through: 1.0, by: 0.1) {
            let r = Animator.strideRate(load: l)
            #expect(r > last)
            last = r
        }
        #expect(Animator.strideRate(load: 0.5, pace: .zoomies) > Animator.strideRate(load: 0.5, pace: .chill))
    }

    @Test func strideRateClampsGarbage() {
        #expect(Animator.strideRate(load: -3) == Animator.strideRate(load: 0))
        #expect(Animator.strideRate(load: 9) == Animator.strideRate(load: 1))
        #expect(Animator.strideRate(load: .nan) == Animator.strideRate(load: 0))
    }

    @Test func frameIntervalRespectsEnergyBudget() {
        #expect(abs(Animator.frameInterval(strideRate: 10, frames: 12, maxFPS: 24) - 1.0 / 24) < 1e-9)
        #expect(abs(Animator.frameInterval(strideRate: 0.01, frames: 12, maxFPS: 24) - 0.5) < 1e-9)
    }
}

@Suite struct MetricsTests {
    @Test func cpuUsageMath() {
        // 2 cores × [user, system, idle, nice]
        let prev: [UInt32] = [100, 50, 850, 0, 0, 0, 0, 0]
        let curr: [UInt32] = [150, 75, 875, 0, 10, 0, 90, 0]
        let u = CPUSampler.usage(current: curr, previous: prev, cores: 2)
        #expect(abs(u.perCore[0] - 0.75) < 1e-9)
        #expect(abs(u.perCore[1] - 0.10) < 1e-9)
        #expect(abs(u.total - 85.0 / 200.0) < 1e-9)
    }

    @Test func cpuCountersWrapAround() {
        let prev: [UInt32] = [UInt32.max - 9, 0, 0, 0]
        let curr: [UInt32] = [10, 0, 20, 0]
        let u = CPUSampler.usage(current: curr, previous: prev, cores: 1)
        #expect(abs(u.total - 0.5) < 1e-9)
    }

    @Test func liveSamplersReturnSaneValues() throws {
        let cpu = CPUSampler()
        usleep(150_000)
        if let c = cpu.sample() {
            #expect((0...1).contains(c.total))
            #expect(!c.perCore.isEmpty)
        }
        let m = try #require(MemorySampler().sample())
        #expect((0...1).contains(m.fraction))
        #expect(m.total > 0)
    }

    @Test func networkLoadScale() {
        var s = SystemSnapshot()
        #expect(s.networkLoad == 0)
        s.netDown = 100 * 1024 * 1024
        #expect(abs(s.networkLoad - 1) < 0.01)
        s.netDown = 100 * 1024
        #expect((0.35...0.45).contains(s.networkLoad))
    }

    @Test func storageSamplerReadsTheStartupDisk() throws {
        let v = try #require(StorageSampler().sample())
        #expect(v.total > 0)
        #expect(v.used <= v.total)
        #expect((0...1).contains(v.fraction))
        #expect(v.free + v.used == v.total)
    }

    @Test func diskIOCountersAreMonotonic() {
        guard let a = DiskIOSampler.totals() else { return } // some VMs expose no block storage stats
        let b = DiskIOSampler.totals()!
        #expect(b.read >= a.read && b.write >= a.write)
        let io = DiskIOSampler()
        usleep(120_000)
        if let rate = io.sample() { #expect(rate.read >= 0 && rate.write >= 0) }
    }

    @Test func storageAndDiskLoad() {
        var s = SystemSnapshot()
        #expect(s.storage == 0 && s.diskLoad == 0)
        s.storageUsed = 600_000_000_000
        s.storageTotal = 1_000_000_000_000
        #expect(abs(s.storage - 0.6) < 1e-9)
        #expect(s.storageFree == 400_000_000_000)
        s.diskRead = 1024 * 1024 * 1024
        #expect(abs(s.diskLoad - 1) < 0.01)
        s.diskRead = 1024 * 1024
        #expect((0.45...0.55).contains(s.diskLoad))
        #expect(s.label(.disk) == "1.0M")
    }

    @Test func batteryReadingsAreSane() {
        let sampler = BatterySampler()
        guard sampler.hasBattery else { return } // desktops and CI runners have none
        sampler.refreshHealth()
        guard let b = sampler.sample() else { Issue.record("battery present but unreadable"); return }
        #expect((0...1).contains(b.charge))
        #expect((0.1...1.2).contains(b.health))
        #expect(b.cycleCount >= 0 && b.designCapacity > 0)
    }

    @Test func parsesAppleBatteryHealth() throws {
        let json = #"{"SPPowerDataType":[{"sppower_battery_health_info":{"sppower_battery_cycle_count":287,"#
            + #""sppower_battery_health":"Good","sppower_battery_health_maximum_capacity":"84 %"}}]}"#
        let parsed = try #require(BatterySampler.parseAppleHealth(Data(json.utf8)))
        #expect(abs((parsed.capacity ?? 0) - 0.84) < 1e-9)
        #expect(parsed.condition == "Normal")
        let service = json.replacingOccurrences(of: "\"Good\"", with: "\"Service Recommended\"")
        #expect(BatterySampler.parseAppleHealth(Data(service.utf8))?.condition == "Service Recommended")
        #expect(BatterySampler.parseAppleHealth(Data("{}".utf8)) == nil)
    }

    @Test func formatting() {
        #expect(Format.percent(0.234) == "23%")
        #expect(Format.percent(1.7) == "100%")
        #expect(Format.rate(0) == "0 B/s")
        #expect(Format.rate(1536) == "1.5 KB/s")
        #expect(Format.rate(5 * 1024 * 1024, compact: true) == "5.0M")
        #expect(Format.uptime(3 * 86400 + 4 * 3600) == "3d 4h")
        #expect(Format.storage(994_660_000_000) == "995 GB")
        #expect(Format.storage(2_000_400_000_000) == "2.00 TB")
        #expect(Format.storage(45_300_000_000) == "45.3 GB")
        #expect(Format.storage(250_000_000) == "250 MB")
        #expect(Format.duration(minutes: 329) == "5:29")
        #expect(Format.gigabytes(26_285_000_000) == "24.48")
        #expect(Format.gigabytes(5_368_709_120 + 10_737_418) == "5.01")
        #expect(Format.bytes(34_359_738_368) == "32 GB")
        #expect(Format.duration(minutes: 45) == "0:45")
    }
}
