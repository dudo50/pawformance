import CoreGraphics
import Foundation

/// One frame of a runner as vector shapes.
public struct SpriteFrame {
    /// The near side of the animal, fully opaque.
    public var solid: [CGPath] = []
    /// Far-side legs and ears (and the hamster wheel), drawn semi-transparent for depth.
    public var faint: [CGPath] = []
    /// Cut-outs (eyes, spots).
    public var holes: [CGPath] = []
    /// Decorations: speed lines, sleepy z's.
    public var accents: [CGPath] = []
    /// Crisp, faint props that must not be smoothed (the hamster wheel's thin spokes).
    public var props: [CGPath] = []
    /// Fine opaque details drawn crisp over the smoothed body (fur tufts), so smoothing can't melt them.
    public var fur: [CGPath] = []
    /// Top of the head, used to place decorations.
    public var anchor: CGPoint = .zero
    /// The far side of a rigged runner (legs, ear, wheel spokes), drawn at `RunnerSprite.farAlpha`.
    public var far: [CGPath] = []
    /// Markings (spots, a saddle, a penguin's belly): cut out like holes, then refilled at
    /// `RunnerSprite.toneAlpha`.
    public var tone: [CGPath] = []
    /// Crisp opaque details drawn after the cut-outs (whiskers, a flipper set off by a gap).
    public var top: [CGPath] = []

    public var bounds: CGRect {
        (solid + faint + props + fur + far + top).reduce(CGRect.null) { $0.union($1.boundingBoxOfPath) }
    }

    /// Bounds including decorations (a howl's sound waves).
    public var extent: CGRect { accents.reduce(bounds) { $0.union($1.boundingBoxOfPath) } }

    public func transformed(_ t: CGAffineTransform) -> SpriteFrame {
        var t = t
        func map(_ ps: [CGPath]) -> [CGPath] { ps.compactMap { $0.copy(using: &t) } }
        return SpriteFrame(solid: map(solid), faint: map(faint), holes: map(holes), accents: map(accents),
                           props: map(props), fur: map(fur), anchor: anchor.applying(t),
                           far: map(far), tone: map(tone), top: map(top))
    }
}

/// Procedural animal animation.
///
/// Everything is a `Pose` (spine length and pitch, back arch, four legs, neck and head angles,
/// tail) turned into one silhouette by `build`, from the species' hand-designed `Look`. The run
/// cycle plants each foot and solves the legs from it (`Locomotion`); tricks and naps key-frame
/// poses directly.
public enum RunnerRenderer {
    static let tau = Geo.tau

    struct LegPose {
        var theta: CGFloat = 0 // swing of the whole leg from its standing pose, + is forward
        var flex: CGFloat = 0  // 0 = standing, 1 = fully folded (tucked in flight, or crouched)
        /// Explicit joint angles from a gait (upper, lower, foot, toes); overrides theta and flex.
        var joints: [CGFloat]? = nil
    }

    struct Pose {
        var length: CGFloat
        var neckDir: CGFloat
        var pitch: CGFloat = 0
        var arch: CGFloat = 0
        var frontFar = LegPose(), hindFar = LegPose(), frontNear = LegPose(), hindNear = LegPose()
        var headAngle: CGFloat = 0
        var tailT: CGFloat = 0
        var earT: CGFloat = 0
        var lift: CGFloat = 0
        var asleep = false
        var tongue = false
        /// Extra cheek fullness (a hamster stuffing its cheeks).
        var cheeksBoost: CGFloat = 0
        /// Horizontal squash about the body's centre (a mid-air twist).
        var squashX: CGFloat = 1
        var wheelAngle: CGFloat = 0
        /// Rotation of the animal around the wheel hub (hamster loop-the-loop).
        var spin: CGFloat = 0
        /// Howling intensity: sound waves rise from the muzzle.
        var howl: CGFloat = 0
        /// Where the ground is, relative to the hip, when the legs were solved against it.
        /// Without one, the lowest point is rested on the ground.
        var groundY: CGFloat? = nil
        /// How much the tail streams out behind (0 = at rest, 1 = full run).
        var tailRun: CGFloat = 0
        /// Explicit tail carriage and curl (naps), overriding the species' own.
        var tailDroop: CGFloat? = nil
        var tailCurl: CGFloat? = nil
        var tailTucked = false
        /// Ears laid back (radians).
        var earsBack: CGFloat = 0
    }

    // MARK: Run cycle

    /// The animal at phase `t` ∈ [0, 1) of its stride, in local units, facing right.
    /// `fast` adds high-speed quirks (panting).
    public static func run(_ s: Species, t: CGFloat, fast: Bool = false) -> SpriteFrame {
        if s.plan != .quadruped { return planRun(s, t: t) }
        var p = runPose(s, t: t)
        p.tongue = fast && s.pantsWhenFast
        return build(s, p)
    }

    static func runPose(_ s: Species, t: CGFloat) -> Pose {
        let g = s.locomotion, look = s.look
        let metrics = stanceMetrics(s)
        // Body motion: [rise, pitch, stretch, arch].
        let b = GaitCycle.sample(g.body, t)
        let pitch = look.pitchAmp * b[1]
        var p = Pose(length: look.length * (1 + look.spineFlex * 0.5 * b[2]), neckDir: look.neckAngle + pitch * 0.5 - 0.12)
        p.pitch = pitch
        p.arch = look.arch * b[3]
        // Running animals keep their eyes level: the head barely rocks with the body.
        p.headAngle = pitch * 0.15 + 0.025 * sin(tau * t + 0.5)
        p.tailT = t
        p.earT = t
        p.tailRun = 1
        p.wheelAngle = -t * tau / 6 // one spoke per stride, so the loop is seamless

        // Feet: where each one is in its own cycle.
        let bones = boneLengths(s)
        let shoulder = Geo.polar(pitch, p.length)
        let roots = (front: shoulder, hind: CGPoint.zero)
        let legs: [(cycle: Locomotion.LegCycle, phase: CGFloat, front: Bool)] = [
            (g.front, t - g.touchdown.0, true), (g.front, t - g.touchdown.1, true),
            (g.hind, t - g.touchdown.2, false), (g.hind, t - g.touchdown.3, false),
        ]
        let feet = legs.map { Locomotion.foot($0.cycle, phase: $0.phase) }

        // The ground: lower when the body rises. If a planted foot can't reach it, the body sinks
        // until it can (a real animal's legs never stretch beyond straight).
        var ground = -metrics.hipHeight * g.height - look.suspension * b[0]
        for (leg, foot) in zip(legs, feet) {
            let u = leg.phase - floor(leg.phase)
            guard u < leg.cycle.duty else { continue }
            let len = leg.front ? bones.front : bones.hind
            let root = leg.front ? roots.front : roots.hind
            let reachMax = (len[0] + len[1]) * 0.985
            let dx = root.x + foot.x * len.reduce(0, +) - sin(foot.a) * len[2] - root.x
            guard reachMax > abs(dx) else { continue }
            let clear = leg.front ? metrics.clearFront : metrics.clearHind
            ground = max(ground, root.y - (reachMax * reachMax - dx * dx).squareRoot() - clear - cos(foot.a) * len[2])
        }
        p.groundY = ground

        func solve(_ i: Int) -> LegPose {
            let (leg, foot) = (legs[i], feet[i])
            let len = leg.front ? bones.front : bones.hind
            let root = leg.front ? roots.front : roots.hind
            let total = len.reduce(0, +)
            let paw = CGPoint(x: root.x + foot.x * total, y: ground + (leg.front ? metrics.clearFront : metrics.clearHind) + foot.y * total)
            let joint = paw - Geo.down(foot.a, len[2])
            let (upper, lower) = Locomotion.reach(from: root, to: joint, len[0], len[1], kneeForward: !leg.front)
            return LegPose(joints: [upper, lower, foot.a, foot.toe])
        }
        p.frontFar = solve(0); p.frontNear = solve(1); p.hindFar = solve(2); p.hindNear = solve(3)
        return p
    }

    /// Standing measurements: hip height above the ground, and how far the bottom of each paw
    /// (or hoof) sits below the end of the leg's last bone.
    struct StanceMetrics { let hipHeight: CGFloat; let clearFront: CGFloat; let clearHind: CGFloat }

    static func stanceMetrics(_ s: Species) -> StanceMetrics {
        let bones = boneLengths(s)
        func leg(front: Bool) -> (low: CGFloat, clear: CGFloat) {
            let a = jointAngles(LegPose(), front: front), len = front ? bones.front : bones.hind
            var pts = [CGPoint.zero]
            for i in 0..<3 { pts.append(pts[i] + Geo.down(a[i], len[i])) }
            let low = legSkin(Leg(p: pts, toe: a[3], front: front), front ? s.look.front : s.look.hind)
                .map { $0.boundingBoxOfPath.minY }.min() ?? pts[3].y
            return (low, pts[3].y - low)
        }
        let f = leg(front: true), h = leg(front: false)
        return StanceMetrics(hipHeight: -h.low, clearFront: f.clear, clearHind: h.clear)
    }

    /// The animal standing still, for reference sheets.
    public static func standing(_ s: Species) -> SpriteFrame { s.plan == .quadruped ? build(s, stand(s)) : planStanding(s) }

    /// Standing still, all four feet down.
    static func stand(_ s: Species) -> Pose {
        var p = Pose(length: s.look.length, neckDir: s.look.neckAngle)
        if s.crouch > 0 {
            // Haunches folded: tip the body up at the front until all four feet touch the ground.
            p.hindNear = LegPose(flex: s.crouch); p.hindFar = p.hindNear
            let bones = boneLengths(s)
            for _ in 0..<4 {
                func foot(_ front: Bool) -> CGPoint {
                    var q = front ? Geo.polar(p.pitch, p.length) : .zero
                    let a = jointAngles(front ? p.frontNear : p.hindNear, front: front)
                    for i in 0..<3 { q = q + Geo.down(a[i], (front ? bones.front : bones.hind)[i]) }
                    return q
                }
                p.pitch += (foot(false).y - foot(true).y) / p.length
            }
            p.neckDir = s.look.neckAngle + p.pitch * 0.3
        }
        return p
    }

    // MARK: Building a frame from a pose

    struct Leg {
        /// Root (shoulder or hip joint), middle joint (elbow or stifle), lower joint (wrist or
        /// hock), foot (where the paw or hoof starts).
        var p: [CGPoint]
        /// Toe direction (or pastern direction, for hooves), from straight down.
        var toe: CGFloat
        var front: Bool
        var root: CGPoint { p[0] }
        var knee: CGPoint { p[1] }
    }

    /// Bone lengths for (front, hind). The shoulder and hip joints sit at the same height, so the
    /// lower hind bones are scaled until, standing, all four feet reach the ground together.
    static func boneLengths(_ s: Species) -> (front: [CGFloat], hind: [CGFloat]) {
        let front = s.look.front.bones, hind = s.look.hind.bones
        let rf = GaitCycle.restFront, rh = GaitCycle.restHind
        let frontDrop = zip(front, rf).map { $0 * cos($1) }.reduce(0, +)
        let lower = hind[1] * cos(rh[1]) + hind[2] * cos(rh[2])
        let k = max(0.6, min(1.7, (frontDrop - hind[0] * cos(rh[0])) / lower))
        return (front, [hind[0], hind[1] * k, hind[2] * k])
    }

    /// Joint angles for a leg pose: the gait's own keys, or the standing pose swung by `theta`
    /// and folded by `flex`.
    static func jointAngles(_ l: LegPose, front: Bool) -> [CGFloat] {
        if let j = l.joints { return j }
        let th = l.theta, f = l.flex
        if front {
            let r = GaitCycle.restFront
            let a3 = r[2] + th * 0.8 - 2.2 * f
            // Toes stay flat on the ground unless the paw is tucked up.
            return [r[0] + th * 0.75 + 0.15 * f, r[1] + th - 0.55 * f, a3, r[3] + th * 0.12 + (a3 - 0.25 - r[3] - th * 0.12) * f]
        } else {
            let r = GaitCycle.restHind
            let a3 = r[2] + th + 1.25 * f
            return [r[0] + th + 0.75 * f, r[1] + th - 1.0 * f, a3, r[3] + th * 0.12 + (a3 + 0.1 - r[3] - th * 0.12) * min(1, f * 0.4)]
        }
    }

    // MARK: Hamster wheel

    static func wheelCenter(_ s: Species) -> CGPoint {
        CGPoint(x: s.look.length * 0.62, y: s.wheelRadius + wheelRim / 2)
    }

    static let wheelRim: CGFloat = 0.45

    /// Puts the animal on the inside of a wheel: rim, spokes, hub and an A-frame stand.
    static func inWheel(_ animal: SpriteFrame, _ s: Species, angle: CGFloat, spin: CGFloat) -> SpriteFrame {
        let c = wheelCenter(s), r = s.wheelRadius
        // Shrink the rider a little so it fits inside the rim even upside down, standing on the rim.
        let k: CGFloat = 0.84
        var f = animal.transformed(CGAffineTransform(translationX: c.x, y: wheelRim).scaledBy(x: k, y: k).translatedBy(x: -c.x, y: 0))
        if spin != 0 {
            f = f.transformed(CGAffineTransform(translationX: c.x, y: c.y).rotated(by: spin).translatedBy(x: -c.x, y: -c.y))
        }
        var wheel: [CGPath] = [
            Geo.circle(c, r).copy(strokingWithWidth: wheelRim, lineCap: .round, lineJoin: .round, miterLimit: 1),
            Geo.circle(c, 0.55),
            Geo.stroke([c, CGPoint(x: c.x - r * 0.62, y: 0.15)], width: 0.4),
            Geo.stroke([c, CGPoint(x: c.x + r * 0.62, y: 0.15)], width: 0.4),
        ]
        for k in 0..<6 {
            wheel.append(Geo.stroke([c, c + Geo.polar(angle + CGFloat(k) * tau / 6, r)], width: 0.2))
        }
        f.props = wheel + f.props
        return f
    }

    // MARK: Tricks

    /// One frame of `kind` at progress `t` ∈ [0, 1), or nil for tricks that are just a burst
    /// of speed (zoomies).
    public static func trick(_ s: Species, _ kind: Species.Trick, t: CGFloat) -> SpriteFrame? {
        if s.plan != .quadruped { return planTrick(s, kind, t: t) }
        switch kind {
        case .toboggan, .flap, .roar, .barrelRoll, .swoop: return nil
        case .zoomies: return nil
        case .playBow: return build(s, playBow(s, t))
        case .pounce: return build(s, pounce(s, t))
        case .binky: return build(s, binky(s, t))
        case .rear: return build(s, rear(s, t))
        case .stretch: return build(s, stretch(s, t))
        case .leap: return build(s, leap(s, t))
        case .spin: return build(s, spin(s, t))
        case .buck: return build(s, buck(s, t))
        case .periscope: return build(s, periscope(s, t))
        case .cheeks: return build(s, cheeks(s, t))
        case .howl: return build(s, howl(s, t))
        case .loop:
            var p = runPose(s, t: (t * 5).truncatingRemainder(dividingBy: 1))
            p.spin = -tau * ease(t)          // carried clockwise all the way around
            p.wheelAngle = -tau * t * 2.5    // the wheel spins wildly
            return build(s, p)
        }
    }

    /// The species' signature trick.
    public static func trick(_ s: Species, t: CGFloat) -> SpriteFrame? { trick(s, s.trick, t: t) }

    /// Seconds a trick takes.
    public static func trickDuration(_ trick: Species.Trick) -> Double {
        switch trick {
        case .zoomies: return 2.4
        case .playBow: return 1.9
        case .pounce: return 1.5
        case .binky: return 1.2
        case .rear: return 2.0
        case .loop: return 1.6
        case .stretch: return 2.3
        case .leap: return 1.3
        case .spin: return 1.5
        case .buck: return 1.6
        case .periscope: return 2.2
        case .cheeks: return 2.0
        case .howl: return 2.6
        case .toboggan: return 2.6
        case .flap: return 1.8
        case .roar: return 2.4
        case .barrelRoll: return 1.6
        case .swoop: return 2.0
        }
    }

    /// A long front stretch (rump up, a yawn), then one hind leg stretched out behind.
    static func stretch(_ s: Species, _ t: CGFloat) -> Pose {
        var p = stand(s)
        let front = ease(seg(t, 0, 0.18)) * (1 - ease(seg(t, 0.42, 0.55)))
        let back = ease(seg(t, 0.5, 0.65)) * (1 - ease(seg(t, 0.85, 1)))
        p.pitch = -0.38 * front + 0.08 * back
        p.length = s.look.length * (1 + 0.08 * front + 0.1 * back)
        p.arch = -s.look.arch * 0.6 * front
        p.frontNear = LegPose(theta: 1.3 * front - 0.25 * back)
        p.frontFar = LegPose(theta: 1.15 * front - 0.2 * back)
        p.hindNear = LegPose(theta: 0.1 * front - 1.0 * back)
        p.hindFar = LegPose(theta: 0.05 * front - 0.15 * back)
        p.neckDir = s.look.neckAngle + 0.15 * front - 0.1 * back
        p.headAngle = 0.35 * front
        p.tailT = t * 0.5
        p.earT = t
        return p
    }

    /// Crouch, then a big flying leap with legs reaching fore and aft.
    static func leap(_ s: Species, _ t: CGFloat) -> Pose {
        var p = stand(s)
        let crouch = ease(seg(t, 0, 0.15)) * (1 - seg(t, 0.15, 0.22))
        p.frontNear = LegPose(flex: 0.55 * crouch); p.frontFar = p.frontNear
        p.hindNear = LegPose(flex: 0.55 * crouch); p.hindFar = p.hindNear
        if t >= 0.15 && t < 0.78 {
            let u = seg(t, 0.15, 0.78), a = sin(.pi * u)
            p.lift = 5.5 * a
            p.pitch = 0.32 - 0.64 * u
            p.length = s.look.length * (1 + 0.12 * a)
            p.frontNear = LegPose(theta: 1.05 * a + 0.2 * u); p.frontFar = LegPose(theta: 0.95 * a + 0.2 * u)
            p.hindNear = LegPose(theta: -1.05 * a); p.hindFar = LegPose(theta: -0.95 * a, flex: 0.1)
        } else if t >= 0.78 {
            let r = 1 - ease(seg(t, 0.78, 1))
            p.pitch = -0.32 * r
            p.frontNear = LegPose(theta: 0.4 * r); p.frontFar = p.frontNear
            p.hindNear = LegPose(theta: -0.35 * r, flex: 0.3 * r); p.hindFar = p.hindNear
        }
        p.neckDir = s.look.neckAngle + p.pitch * 0.6
        p.headAngle = p.pitch * 0.4
        p.tailT = t * 1.5
        p.earT = t
        return p
    }

    /// Turning around in circles, chasing its own tail.
    static func spin(_ s: Species, _ t: CGFloat) -> Pose {
        var p = runPose(s, t: (t * 4).truncatingRemainder(dividingBy: 1))
        p.squashX = cos(tau * 2 * ease(seg(t, 0.05, 0.95)))
        p.lift *= 0.4
        p.tailT = t * 3
        return p
    }

    /// Weight onto the front, hind hooves kicked up high.
    static func buck(_ s: Species, _ t: CGFloat) -> Pose {
        var p = stand(s)
        let lean = ease(seg(t, 0, 0.15)) * (1 - ease(seg(t, 0.85, 1)))
        let k = ease(seg(t, 0.12, 0.35)) * (1 - ease(seg(t, 0.62, 0.9)))
        p.pitch = -0.12 * lean - 0.28 * k
        p.frontNear = LegPose(theta: -0.15 * lean + 0.2 * k)
        p.frontFar = LegPose(theta: -0.1 * lean + 0.15 * k)
        p.hindNear = LegPose(theta: -1.45 * k, flex: 0.1 * k)
        p.hindFar = LegPose(theta: -1.3 * k, flex: 0.2 * k)
        p.neckDir = s.look.neckAngle + p.pitch * 0.6 - 0.12 * k
        p.headAngle = p.pitch * 0.3 - 0.1 * k
        p.tailT = t * 2
        p.earT = t
        return p
    }

    /// Up on the haunches, standing tall to look around.
    static func periscope(_ s: Species, _ t: CGFloat) -> Pose {
        var p = stand(s)
        let r = ease(seg(t, 0, 0.22)) * (1 - ease(seg(t, 0.8, 1)))
        p.pitch = 1.05 * r
        p.hindNear = LegPose(theta: 0.5 * r, flex: 0.55 * r)
        p.hindFar = LegPose(theta: 0.4 * r, flex: 0.6 * r)
        p.frontNear = LegPose(theta: 0.55 * r, flex: r)
        p.frontFar = LegPose(theta: 0.45 * r, flex: r)
        p.neckDir = s.look.neckAngle + p.pitch * 0.55 + 0.25 * r
        p.headAngle = 0.1 * r + 0.18 * sin(tau * t * 1.5) * r
        p.earT = t * 2
        p.tailT = t
        return p
    }

    /// Sits back on its haunches, points its muzzle at the sky and howls.
    static func howl(_ s: Species, _ t: CGFloat) -> Pose {
        var p = stand(s)
        let r = ease(seg(t, 0, 0.2)) * (1 - ease(seg(t, 0.84, 1)))
        let song = ease(seg(t, 0.24, 0.36)) * (1 - ease(seg(t, 0.74, 0.84)))
        p.pitch = 0.62 * r
        p.hindNear = LegPose(theta: 0.55 * r, flex: 0.95 * r); p.hindFar = LegPose(theta: 0.5 * r, flex: r)
        p.frontNear = LegPose(theta: -0.06 * r); p.frontFar = LegPose(theta: 0.04 * r)
        p.neckDir = s.look.neckAngle + 0.45 * r
        p.headAngle = 0.25 * r + 0.55 * song + 0.04 * sin(tau * t * 7) * song
        p.howl = song
        p.tailT = t * 0.4
        p.earT = t
        return p
    }

    /// Sitting up, paws at the mouth, cheeks filling up.
    static func cheeks(_ s: Species, _ t: CGFloat) -> Pose {
        var p = stand(s)
        let r = ease(seg(t, 0, 0.18)) * (1 - ease(seg(t, 0.82, 1)))
        let chew = 0.5 + 0.5 * sin(tau * t * 5)
        p.pitch = 0.6 * r
        p.hindNear = LegPose(theta: 0.35 * r, flex: 0.5 * r); p.hindFar = p.hindNear
        p.frontNear = LegPose(theta: 1.1 * r, flex: (0.8 + 0.2 * chew) * r)
        p.frontFar = LegPose(theta: 1.0 * r, flex: r)
        p.neckDir = s.look.neckAngle + p.pitch * 0.5
        p.headAngle = 0.15 * r
        p.cheeksBoost = r * (0.3 + 0.9 * ease(seg(t, 0.25, 0.7)))
        p.tailT = t
        p.earT = t
        return p
    }

    static func ease(_ x: CGFloat) -> CGFloat { let c = max(0, min(1, x)); return c * c * (3 - 2 * c) }
    static func seg(_ t: CGFloat, _ a: CGFloat, _ b: CGFloat) -> CGFloat { max(0, min(1, (t - a) / (b - a))) }

    /// Front down, rump up, tail going like crazy.
    static func playBow(_ s: Species, _ t: CGFloat) -> Pose {
        var p = stand(s)
        let k = ease(seg(t, 0, 0.2)) * (1 - ease(seg(t, 0.82, 1)))
        p.pitch = -0.42 * k
        p.frontNear = LegPose(theta: 1.25 * k)
        p.frontFar = LegPose(theta: 1.1 * k)
        p.hindNear = LegPose(theta: 0.12 * k)
        p.hindFar = LegPose(theta: 0.05 * k)
        p.neckDir = s.look.neckAngle - 0.05 * k + 0.06 * sin(tau * t * 3)
        p.headAngle = 0.3 * k
        p.tailT = t * 4
        p.earT = t * 3
        p.tongue = s.pantsWhenFast && k > 0.3
        return p
    }

    /// Crouch, leap in a high arc, dive nose-first into the snow.
    static func pounce(_ s: Species, _ t: CGFloat) -> Pose {
        var p = stand(s)
        let crouch = ease(seg(t, 0, 0.22)) * (1 - seg(t, 0.22, 0.3))
        let bend = 0.65 * crouch
        p.frontNear = LegPose(theta: 0.2 * crouch, flex: bend); p.frontFar = p.frontNear
        p.hindNear = LegPose(theta: -0.1 * crouch, flex: bend); p.hindFar = p.hindNear
        p.pitch = -0.08 * crouch
        if t >= 0.22 && t < 0.8 {
            let u = seg(t, 0.22, 0.8)
            p.lift = 6.5 * sin(.pi * u)
            p.pitch = 0.65 - 1.85 * u
            p.arch = s.look.arch * sin(.pi * u)
            p.frontNear = LegPose(theta: 0.35 + 0.75 * u, flex: 0.95 * (1 - u))
            p.frontFar = LegPose(theta: 0.3 + 0.7 * u, flex: 0.9 * (1 - u))
            p.hindNear = LegPose(theta: -0.95 + 0.4 * u, flex: 0.15)
            p.hindFar = LegPose(theta: -0.85 + 0.4 * u, flex: 0.2)
        } else if t >= 0.8 {
            let r = 1 - ease(seg(t, 0.8, 1))
            p.pitch = -1.2 * r
            p.frontNear = LegPose(theta: 1.1 * r); p.frontFar = LegPose(theta: 1.0 * r)
            p.hindNear = LegPose(theta: -0.55 * r, flex: 0.2 * r); p.hindFar = LegPose(theta: -0.45 * r, flex: 0.2 * r)
        }
        p.neckDir = s.look.neckAngle + p.pitch * 0.6
        p.headAngle = p.pitch * 0.75
        p.tailT = t * 2
        p.earT = t
        return p
    }

    /// A happy jump with a mid-air twist and a kick of the hind feet.
    static func binky(_ s: Species, _ t: CGFloat) -> Pose {
        var p = stand(s)
        let crouch = ease(seg(t, 0, 0.15)) * (1 - seg(t, 0.15, 0.22))
        p.frontNear = LegPose(flex: 0.5 * crouch); p.frontFar = p.frontNear
        p.hindNear = LegPose(flex: 0.5 * crouch); p.hindFar = p.hindNear
        if t >= 0.15 && t < 0.72 {
            let a = sin(.pi * seg(t, 0.15, 0.72))
            p.lift = 6 * a
            p.pitch = 0.3 * cos(.pi * seg(t, 0.15, 0.72))
            p.hindNear = LegPose(theta: -1.35 * a)
            p.hindFar = LegPose(theta: -1.2 * a, flex: 0.1)
            p.frontNear = LegPose(theta: 0.35, flex: 0.8); p.frontFar = p.frontNear
            p.squashX = 1 - 0.38 * a * a
        } else if t >= 0.72 {
            let r = 1 - seg(t, 0.72, 1)
            p.frontNear = LegPose(theta: 0.4 * r); p.frontFar = p.frontNear
        }
        p.neckDir = s.look.neckAngle + p.pitch * 0.6
        p.headAngle = p.pitch * 0.4
        p.earT = t * 3
        p.tailT = t
        return p
    }

    /// Up on the hind legs, front hooves pawing, head tossing.
    static func rear(_ s: Species, _ t: CGFloat) -> Pose {
        var p = stand(s)
        let r = ease(seg(t, 0, 0.25)) * (1 - ease(seg(t, 0.75, 1)))
        let paw = sin(tau * t * 3)
        p.pitch = 0.85 * r
        p.hindNear = LegPose(theta: 0.28 * r, flex: 0.15 * r)
        p.hindFar = LegPose(theta: 0.2 * r, flex: 0.2 * r)
        p.frontNear = LegPose(theta: r * (0.85 + 0.35 * paw), flex: r * (0.7 + 0.25 * sin(tau * t * 3 + 1)))
        p.frontFar = LegPose(theta: r * (0.85 - 0.35 * paw), flex: r * (0.7 + 0.25 * sin(tau * t * 3 + 2.5)))
        p.neckDir = s.look.neckAngle + p.pitch * 0.6 + 0.25 * r
        p.headAngle = p.pitch * 0.4 + 0.25 * r + 0.08 * paw * r
        p.tailT = t * 1.5
        p.earT = t
        return p
    }

    // MARK: Naps

    /// The species' sleeping pose, breathing slowly. Shown when the machine idles.
    public static func nap(_ s: Species, t: CGFloat) -> SpriteFrame {
        if s.plan != .quadruped { return planNap(s, t: t) }
        switch s.napStyle {
        case .standing:
            // Horses doze on their feet: legs still, head low, tail swishing slowly.
            var p = stand(s)
            p.length = s.look.length * (1 + 0.012 * sin(tau * t))
            p.neckDir = s.look.neckAngle - 0.75
            p.headAngle = -0.3
            p.asleep = true
            p.tailT = t
            return build(s, p)
        case .ball:
            return ballNap(s, t)
        default:
            return build(s, lying(s, t))
        }
    }

    /// Curled into a ball (inside the wheel, for a hamster).
    private static func ballNap(_ s: Species, _ t: CGFloat) -> SpriteFrame {
        var f = SpriteFrame()
        let breath = 1 + 0.05 * sin(tau * t)
        let r = s.look.length * 0.55 * breath
        let c = CGPoint(x: s.wheelRadius > 0 ? wheelCenter(s).x : s.look.length * 0.5, y: r)
        let R = s.look.eyeSize * 4.4
        let headC = c + CGPoint(x: r * 0.72, y: -r * 0.12)
        f.faint.append(Geo.circle(headC + CGPoint(x: R * 0.25, y: R * 0.75), 0.7))
        f.solid.append(Geo.ellipse(c, rx: r * 1.12, ry: r, angle: 0))
        f.solid.append(Geo.circle(headC, R * 0.78))
        f.solid.append(Geo.circle(headC + CGPoint(x: -R * 0.25, y: R * 0.72), 0.78))
        f.solid.append(Geo.ellipse(CGPoint(x: headC.x + 0.5, y: 0.45), rx: 0.75, ry: 0.42, angle: 0))
        let eye = headC + CGPoint(x: R * 0.3, y: R * 0.12)
        f.holes.append(Geo.stroke([eye + CGPoint(x: -0.45, y: 0.06), eye + CGPoint(x: 0, y: -0.1), eye + CGPoint(x: 0.45, y: 0.06)], width: 0.24))
        f.anchor = headC + CGPoint(x: -R * 0.4, y: R)
        f = f.transformed(CGAffineTransform(translationX: 0, y: -f.bounds.minY))
        return s.wheelRadius > 0 ? inWheel(f, s, angle: 0, spin: 0) : f
    }
}
