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
    }

    /// The lowest paw touches the ground somewhere in the stride.
    @Test(arguments: Species.all)
    func runnersTouchTheGround(species: Species) {
        let lowest = RunnerSprite(species: species).run.map { $0.bounds.minY }.min()!
        #expect(lowest < 0.5, "\(species.id) never lands")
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

    @Test func formatting() {
        #expect(Format.percent(0.234) == "23%")
        #expect(Format.percent(1.7) == "100%")
        #expect(Format.rate(0) == "0 B/s")
        #expect(Format.rate(1536) == "1.5 KB/s")
        #expect(Format.rate(5 * 1024 * 1024, compact: true) == "5.0M")
        #expect(Format.uptime(3 * 86400 + 4 * 3600) == "3d 4h")
    }
}
