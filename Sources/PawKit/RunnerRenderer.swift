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
    /// Top of the head, used to place decorations.
    public var anchor: CGPoint = .zero

    public var bounds: CGRect {
        (solid + faint).reduce(CGRect.null) { $0.union($1.boundingBoxOfPath) }
    }

    func transformed(_ t: CGAffineTransform) -> SpriteFrame {
        var t = t
        func map(_ ps: [CGPath]) -> [CGPath] { ps.compactMap { $0.copy(using: &t) } }
        return SpriteFrame(solid: map(solid), faint: map(faint), holes: map(holes), accents: map(accents),
                           anchor: anchor.applying(t))
    }
}

/// Procedural animal animation.
///
/// Everything is a `Pose` (spine length and pitch, back arch, four leg angles with fold amounts,
/// neck and head angles, lift off the ground) turned into shapes by `build`. The run cycle
/// computes poses from sinusoids; tricks (play bow, pounce, binky, rear, loop) key-frame them.
/// The body is a smooth spline through anatomical landmarks, legs grow out of the torso with
/// muscle at the top and shaped paws, and the lowest paw is pinned to the ground.
public enum RunnerRenderer {
    private static let tau = Geo.tau

    struct LegPose {
        var theta: CGFloat = 0 // swing angle from vertical, + is forward
        var flex: CGFloat = 0  // 0 = straight, 1 = fully folded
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
    }

    // MARK: Run cycle

    /// The animal at phase `t` ∈ [0, 1) of its stride, in local units, facing right.
    /// `fast` adds high-speed quirks (panting).
    public static func run(_ s: Species, t: CGFloat, fast: Bool = false) -> SpriteFrame {
        var p = runPose(s, t: t)
        p.tongue = fast && s.pantsWhenFast
        return build(s, p)
    }

    static func runPose(_ s: Species, t: CGFloat) -> Pose {
        let sn = sin(tau * t), cs = cos(tau * t)
        let ph = s.gait.phases
        func front(_ phi: CGFloat) -> LegPose {
            let u = tau * (t + phi)
            return LegPose(theta: s.frontSwing * sin(u), flex: max(0, cos(u)))
        }
        func hind(_ phi: CGFloat) -> LegPose {
            let u = tau * (t + phi)
            return LegPose(theta: -s.hindSwing * sin(u), flex: max(0, -cos(u)))
        }
        let pitch = s.pitchAmp * cs
        var p = Pose(length: s.bodyLength * (1 + s.spineFlex * sn), neckDir: s.neckAngle + pitch * 0.6 + 0.07 * sin(tau * t + 1))
        p.pitch = pitch
        p.arch = s.hipRadius * s.archAmount * max(0, -sn)
        p.frontFar = front(ph.0); p.hindFar = hind(ph.2); p.frontNear = front(ph.1); p.hindNear = hind(ph.3)
        p.headAngle = pitch * 0.4 + 0.05 * sin(tau * t + 0.5)
        p.tailT = t
        p.earT = t
        p.lift = s.suspension * pow(max(0, sn), 2)
        p.wheelAngle = -t * tau / 6 // one spoke per stride, so the loop is seamless
        return p
    }

    /// Standing still, all four feet down.
    static func stand(_ s: Species) -> Pose {
        Pose(length: s.bodyLength, neckDir: s.neckAngle)
    }

    // MARK: Building a frame from a pose

    private struct Leg {
        var root, knee, foot: CGPoint
        var upperAngle, lowerAngle: CGFloat
        var front: Bool
    }

    static func build(_ s: Species, _ p: Pose) -> SpriteFrame {
        let hip = CGPoint.zero
        let shoulder = hip + Geo.polar(p.pitch, p.length)

        func frontLeg(_ l: LegPose) -> Leg {
            let root = shoulder + CGPoint(x: 0.3, y: -s.legDrop).rotated(p.pitch)
            let lower = l.theta - l.flex * s.frontFold
            let knee = root + Geo.down(l.theta, s.frontUpper)
            return Leg(root: root, knee: knee, foot: knee + Geo.down(lower, s.frontLower), upperAngle: l.theta, lowerAngle: lower, front: true)
        }
        func hindLeg(_ l: LegPose) -> Leg {
            let root = hip + CGPoint(x: -0.2, y: -s.legDrop).rotated(p.pitch)
            let upper = l.theta - s.hock - l.flex * 0.35
            let lower = l.theta + s.hock * 0.8 + l.flex * s.hindFold
            let knee = root + Geo.down(upper, s.hindUpper)
            return Leg(root: root, knee: knee, foot: knee + Geo.down(lower, s.hindLower), upperAngle: upper, lowerAngle: lower, front: false)
        }

        let farShapes = [frontLeg(p.frontFar), hindLeg(p.hindFar)].map { legShapes($0, s) }
        let nearShapes = [frontLeg(p.frontNear), hindLeg(p.hindNear)].map { legShapes($0, s) }

        var f = SpriteFrame()
        f.faint += farShapes.flatMap { $0 }

        // Tail goes behind the body.
        let tailBase = hip + CGPoint(x: -s.hipRadius * 0.82, y: s.hipRadius * 0.42).rotated(p.pitch)
        addTail(to: &f, s, base: tailBase, pitch: p.pitch, t: p.tailT, asleep: false)

        f.solid.append(bodyOutline(s, hip: hip, length: p.length, pitch: p.pitch, arch: p.arch))
        if s.spots { addSpots(to: &f, s, hip: hip, length: p.length, pitch: p.pitch, arch: p.arch) }
        f.solid += nearShapes.flatMap { $0 }

        // Head and neck.
        let neckBase = shoulder + CGPoint(x: s.chestRadius * 0.25, y: s.chestRadius * 0.3).rotated(p.pitch)
        let headC = neckBase + Geo.polar(p.neckDir, s.neckLength)
        addHead(to: &f, s, headC: headC, headAngle: p.headAngle, neckBase: neckBase, neckDir: p.neckDir,
                t: p.earT, asleep: p.asleep, tongue: p.tongue, cheeksBoost: p.cheeksBoost)
        f.anchor = headC + CGPoint(x: -s.headRadius * 0.3, y: s.headRadius)

        // Pin the lowest paw to the ground and add airtime; never dip below the ground.
        let lowest = (farShapes + nearShapes).flatMap { $0 }.map { $0.boundingBoxOfPath.minY }.min() ?? 0
        var out = f.transformed(CGAffineTransform(translationX: 0, y: -lowest + p.lift))
        if out.bounds.minY < 0 { out = out.transformed(CGAffineTransform(translationX: 0, y: -out.bounds.minY)) }
        if p.squashX != 1 {
            let cx = out.bounds.midX
            out = out.transformed(CGAffineTransform(translationX: cx, y: 0).scaledBy(x: p.squashX, y: 1).translatedBy(x: -cx, y: 0))
        }
        if s.wheelRadius > 0 { out = inWheel(out, s, angle: p.wheelAngle, spin: p.spin) }
        return out
    }

    /// A leg: muscle at the top (haunch or shoulder), two tapered segments, a shaped paw.
    private static func legShapes(_ l: Leg, _ s: Species) -> [CGPath] {
        let mid = (s.legTop + s.legBottom) / 2
        var shapes: [CGPath] = []
        // Muscle: a cone from deep inside the body that tapers into the leg, so legs grow out
        // of the torso instead of being stuck onto it.
        if l.front {
            let top = l.root + CGPoint(x: -0.15, y: s.legDrop + s.chestRadius * 0.15)
            shapes.append(Geo.capsule(top, s.chestRadius * 0.52, l.root + Geo.down(l.upperAngle, s.frontUpper * 0.42), s.legTop * 0.98))
        } else {
            let top = l.root + CGPoint(x: 0.1, y: s.legDrop + s.hipRadius * 0.1)
            shapes.append(Geo.capsule(top, s.hipRadius * 0.7, l.root + Geo.down(l.upperAngle, s.hindUpper * 0.45), s.legTop * 1.1))
        }
        shapes.append(Geo.capsule(l.root, s.legTop * (l.front ? 1 : 1.08), l.knee, mid))
        shapes.append(Geo.capsule(l.knee, mid * 0.92, l.foot, s.legBottom))
        // Paw: an oval along the ground when planted, curling when the leg folds. Big feet get
        // longer, not rounder.
        let big = l.front ? 1 : s.hindPaw
        let rx = s.paw * 1.25 * big, ry = s.paw * 0.78 * (1 + (big - 1) * 0.25)
        shapes.append(Geo.ellipse(l.foot + Geo.polar(l.lowerAngle, rx * 0.45), rx: rx, ry: ry, angle: l.lowerAngle))
        return shapes
    }

    /// The torso as one smooth outline through anatomical landmarks.
    static func bodyOutline(_ s: Species, hip: CGPoint, length L: CGFloat, pitch: CGFloat, arch: CGFloat,
                            breath: CGFloat = 1) -> CGPath {
        let rh = s.hipRadius * breath, rc = s.chestRadius * breath
        let small = min(rh, rc)
        let fwd = Geo.polar(pitch), up = Geo.polar(pitch + .pi / 2)
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { hip + fwd * x + up * y }
        return Geo.smoothClosed([
            p(-rh * 1.0, rh * 0.05),                                  // rump, rear
            p(-rh * 0.62, -rh * 0.74),                                // seat
            p(rh * 0.5, -rh * 0.86),                                  // groin
            p(L * 0.52, -small * (0.98 - s.bellyTuck) + arch * 0.6),  // belly
            p(L - rc * 0.1, -rc * 1.06),                              // deep chest
            p(L + rc * 0.92, -rc * 0.2),                              // breastbone
            p(L + rc * 0.68, rc * 0.62),                              // base of the neck
            p(L - rc * 0.15, rc * 0.98),                              // withers
            p(L * 0.5, small * s.backLine + arch),                    // back
            p(rh * 0.15, rh * 0.98),                                  // croup
            p(-rh * 0.72, rh * 0.7),                                  // top of the rump
        ])
    }

    private static func addSpots(to f: inout SpriteFrame, _ s: Species, hip: CGPoint, length L: CGFloat,
                                 pitch: CGFloat, arch: CGFloat) {
        let small = min(s.hipRadius, s.chestRadius)
        let fwd = Geo.polar(pitch), up = Geo.polar(pitch + .pi / 2)
        // Hand-scattered so it reads as a coat, not a grid. (x along spine, y up, size)
        let layout: [(CGFloat, CGFloat, CGFloat)] = [
            (0.06, 0.42, 0.46), (0.27, 0.66, 0.4), (0.36, 0.2, 0.48), (0.55, 0.56, 0.44),
            (0.74, 0.16, 0.42), (0.86, 0.6, 0.4), (0.16, -0.12, 0.36),
        ]
        for (x, y, r) in layout {
            let lift = arch * (1 - abs(x - 0.5) * 2) * 0.8
            f.holes.append(Geo.circle(hip + fwd * (L * x) + up * (small * y + lift), r * small * 0.42))
        }
    }

    // MARK: Hamster wheel

    static func wheelCenter(_ s: Species) -> CGPoint {
        CGPoint(x: s.bodyLength * 0.5 + s.headRadius * 0.35, y: s.wheelRadius + wheelRim / 2)
    }

    private static let wheelRim: CGFloat = 0.45

    /// Puts the animal on the inside of a wheel: rim, spokes, hub and an A-frame stand.
    private static func inWheel(_ animal: SpriteFrame, _ s: Species, angle: CGFloat, spin: CGFloat) -> SpriteFrame {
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
        f.faint = wheel + f.faint
        return f
    }

    // MARK: Tricks

    /// One frame of `kind` at progress `t` ∈ [0, 1), or nil for tricks that are just a burst
    /// of speed (zoomies).
    public static func trick(_ s: Species, _ kind: Species.Trick, t: CGFloat) -> SpriteFrame? {
        switch kind {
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
        }
    }

    /// A long front stretch (rump up, a yawn), then one hind leg stretched out behind.
    static func stretch(_ s: Species, _ t: CGFloat) -> Pose {
        var p = stand(s)
        let front = ease(seg(t, 0, 0.18)) * (1 - ease(seg(t, 0.42, 0.55)))
        let back = ease(seg(t, 0.5, 0.65)) * (1 - ease(seg(t, 0.85, 1)))
        p.pitch = -0.38 * front + 0.08 * back
        p.length = s.bodyLength * (1 + 0.08 * front + 0.1 * back)
        p.arch = -s.hipRadius * 0.25 * front
        p.frontNear = LegPose(theta: 1.3 * front - 0.25 * back)
        p.frontFar = LegPose(theta: 1.15 * front - 0.2 * back)
        p.hindNear = LegPose(theta: 0.1 * front - 1.0 * back)
        p.hindFar = LegPose(theta: 0.05 * front - 0.15 * back)
        p.neckDir = s.neckAngle + 0.15 * front - 0.1 * back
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
            p.length = s.bodyLength * (1 + 0.12 * a)
            p.frontNear = LegPose(theta: 1.05 * a + 0.2 * u); p.frontFar = LegPose(theta: 0.95 * a + 0.2 * u)
            p.hindNear = LegPose(theta: -1.05 * a); p.hindFar = LegPose(theta: -0.95 * a, flex: 0.1)
        } else if t >= 0.78 {
            let r = 1 - ease(seg(t, 0.78, 1))
            p.pitch = -0.32 * r
            p.frontNear = LegPose(theta: 0.4 * r); p.frontFar = p.frontNear
            p.hindNear = LegPose(theta: -0.35 * r, flex: 0.3 * r); p.hindFar = p.hindNear
        }
        p.neckDir = s.neckAngle + p.pitch * 0.6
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
        p.neckDir = s.neckAngle + p.pitch * 0.6 - 0.35 * k
        p.headAngle = p.pitch * 0.4 - 0.25 * k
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
        p.neckDir = s.neckAngle + p.pitch * 0.55 + 0.25 * r
        p.headAngle = 0.1 * r + 0.18 * sin(tau * t * 1.5) * r
        p.earT = t * 2
        p.tailT = t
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
        p.neckDir = s.neckAngle + p.pitch * 0.5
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
        p.neckDir = s.neckAngle - 0.05 * k + 0.06 * sin(tau * t * 3)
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
            p.arch = s.hipRadius * 0.45 * sin(.pi * u)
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
        p.neckDir = s.neckAngle + p.pitch * 0.6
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
        p.neckDir = s.neckAngle + p.pitch * 0.6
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
        p.neckDir = s.neckAngle + p.pitch * 0.6 + 0.25 * r
        p.headAngle = p.pitch * 0.4 + 0.25 * r + 0.08 * paw * r
        p.tailT = t * 1.5
        p.earT = t
        return p
    }

    // MARK: Naps

    /// The species' sleeping pose, breathing slowly. Shown when the machine idles.
    public static func nap(_ s: Species, t: CGFloat) -> SpriteFrame {
        switch s.napStyle {
        case .standing:
            // Horses doze on their feet: legs still, head low, tail swishing slowly.
            var p = stand(s)
            p.length = s.bodyLength * (1 + 0.012 * sin(tau * t))
            p.neckDir = s.neckAngle - 0.55
            p.headAngle = -0.35
            p.asleep = true
            p.tailT = t
            return build(s, p)
        case .ball:
            return ballNap(s, t)
        default:
            return lyingNap(s, t)
        }
    }

    private static func lyingNap(_ s: Species, _ t: CGFloat) -> SpriteFrame {
        let style = s.napStyle
        var f = SpriteFrame()
        let breath = 1 + 0.045 * sin(tau * t)
        let rh = s.hipRadius * breath, rc = s.chestRadius * breath
        let length = s.bodyLength * (style == .curl ? 0.55 : 0.85)
        let hip = CGPoint(x: 0, y: rh * (style == .sploot ? 0.78 : 0.9))
        let shoulder = CGPoint(x: length, y: hip.y)
        let pr = max(s.paw, s.legBottom) * 1.05
        let pawTip = shoulder.x + rc + s.headRadius * 0.8

        // Head position depends on the style.
        var headC = CGPoint(x: shoulder.x + rc * 0.8 + s.headRadius * 0.45, y: s.headRadius * 0.95 + pr * 0.9)
        var headAngle: CGFloat = -0.12
        switch style {
        case .chinDown:
            headC = CGPoint(x: shoulder.x + rc * 0.85 + s.headRadius * 0.6, y: s.headRadius * 0.8 + pr * 0.55)
            headAngle = -0.04
        case .curl:
            headC = CGPoint(x: shoulder.x + rc * 0.35, y: s.headRadius * 0.85)
            headAngle = -0.3
        default:
            break
        }

        // Tail first, so the body sits on top of it.
        switch style {
        case .tailWrap:
            break // wrapped along the near side, drawn over the body below
        case .curl:
            break // drawn on top of the head below
        default:
            addTail(to: &f, s, base: hip + CGPoint(x: -rh * 0.75, y: -rh * 0.45), pitch: 0, t: t, asleep: true)
        }

        if style != .curl {
            f.faint.append(Geo.capsule(CGPoint(x: shoulder.x, y: pr), pr, CGPoint(x: pawTip + 0.6, y: pr * 0.95), pr * 0.95))
        }
        f.solid.append(bodyOutline(s, hip: hip, length: length, pitch: 0, arch: 0, breath: breath))
        if s.spots { addSpots(to: &f, s, hip: hip, length: length, pitch: 0, arch: 0) }

        switch style {
        case .sploot:
            // Hind legs stretched straight out behind, soles up: the corgi sploot.
            for (dy, isFar) in [(CGFloat(0.35), true), (CGFloat(0), false)] {
                let a = hip + CGPoint(x: -rh * 0.15, y: -rh * 0.4 + dy)
                let b = CGPoint(x: -rh - s.hindUpper - s.hindLower * 0.7, y: pr * 0.95 + dy)
                let shapes = [
                    Geo.capsule(a, s.legTop * 1.15, b, s.legBottom),
                    Geo.ellipse(b + CGPoint(x: -pr * 0.35, y: pr * 0.15), rx: pr * 0.75, ry: pr * 1.15, angle: 0.15),
                ]
                if isFar { f.faint += shapes } else { f.solid += shapes }
            }
        case .curl:
            f.solid.append(Geo.ellipse(hip + CGPoint(x: rh * 0.2, y: -rh * 0.2), rx: rh * 0.9, ry: rh * 0.7, angle: 0.2))
        default:
            // Haunch and folded hind paw.
            f.solid.append(Geo.ellipse(hip + CGPoint(x: rh * 0.3, y: -rh * 0.1), rx: rh * 0.85, ry: rh * 0.7, angle: 0.25))
            f.solid.append(Geo.ellipse(CGPoint(x: hip.x + rh * 0.9, y: pr * 0.8), rx: pr * 1.4 * s.hindPaw, ry: pr * 0.8, angle: 0))
        }
        if style != .curl {
            f.solid.append(Geo.capsule(CGPoint(x: shoulder.x - rc * 0.2, y: pr * 1.2), pr, CGPoint(x: pawTip, y: pr * 0.9), pr * 0.95))
        }
        if style == .tailWrap {
            // Down off the rump and forward along the near side, tip curling up by the front paws.
            // A thin cut line above it separates tail from body in the silhouette.
            let width: CGFloat
            if case let .whip(_, w, _, _) = s.tail { width = w * 1.05 } else { width = 0.55 }
            let start = hip + CGPoint(x: -rh * 0.9, y: rh * 0.15)
            let flick = 0.4 * pow(max(0, sin(tau * t)), 3)
            let steps = 18
            let angle: (CGFloat) -> CGFloat = { u in
                if u < 0.22 { return -1.1 + 1.1 * u / 0.22 }
                if u < 0.86 { return 0.02 }
                return (u - 0.86) / 0.14 * (1.9 + flick)
            }
            let pts = Geo.walk(from: start, length: shoulder.x + rc * 0.9 - start.x, steps: steps, angle: angle)
            let radii = (0...steps).map { width * (1.05 - 0.3 * CGFloat($0) / CGFloat(steps)) }
            f.solid += Geo.tube(pts, radii)
            let gap = (3..<(steps - 2)).map { k -> CGPoint in
                let u = (CGFloat(k) - 0.5) / CGFloat(steps)
                return pts[k] + Geo.polar(angle(u) + .pi / 2, radii[k] + 0.32)
            }
            f.holes.append(Geo.stroke(gap, width: 0.36))
        }

        // Head resting on the paws (or tucked in, for a curled fox).
        let neckBase = shoulder + CGPoint(x: rc * 0.3, y: rc * 0.35)
        let neckDir = atan2(headC.y - neckBase.y, headC.x - neckBase.x)
        addHead(to: &f, s, headC: headC, headAngle: headAngle, neckBase: neckBase, neckDir: neckDir, t: t, asleep: true, tongue: false)

        if style == .curl {
            // Bushy tail wrapped around the front, tip over the nose.
            let start = CGPoint(x: -rh * 0.75, y: rh * 0.4)
            let width: CGFloat
            if case let .bushy(_, w, _) = s.tail { width = w } else { width = 1 }
            let reach = headC.x + s.headRadius * 1.5 - start.x
            let pts = Geo.walk(from: start, length: reach, steps: 16) { u in
                -0.6 * pow(1 - u, 2) + (u > 0.72 ? (u - 0.72) / 0.28 * 1.5 : 0) + 0.05 * sin(tau * t)
            }
            f.solid += Geo.tube(pts, (0...16).map { k in
                let u = CGFloat(k) / 16
                return width * (0.45 + 0.85 * pow(sin(.pi * min(1, u * 1.05)), 0.7)) + 0.12
            })
        }

        f.anchor = CGPoint(x: headC.x - s.headRadius * 0.3, y: headC.y + s.headRadius)
        // Rest on the ground exactly, whatever the breathing does.
        return f.transformed(CGAffineTransform(translationX: 0, y: -f.bounds.minY))
    }

    /// Curled into a ball (inside the wheel, for a hamster).
    private static func ballNap(_ s: Species, _ t: CGFloat) -> SpriteFrame {
        var f = SpriteFrame()
        let breath = 1 + 0.05 * sin(tau * t)
        let r = s.hipRadius * 1.15 * breath
        let c = CGPoint(x: s.wheelRadius > 0 ? wheelCenter(s).x : s.bodyLength * 0.5, y: r)
        let R = s.headRadius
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

    // MARK: Head

    private static func addHead(to f: inout SpriteFrame, _ s: Species, headC: CGPoint, headAngle: CGFloat,
                                neckBase: CGPoint, neckDir: CGFloat, t: CGFloat, asleep: Bool, tongue: Bool,
                                cheeksBoost: CGFloat = 0) {
        let R = s.headRadius
        func head(_ p: CGPoint) -> CGPoint { headC + p.rotated(headAngle) }

        // Ears go behind the head so they read as attached.
        switch s.ears {
        case let .pointed(size, width, tilt):
            let twitch = asleep ? 0 : 0.06 * sin(tau * t + 2)
            for (offset, isFar) in [(CGFloat(-0.42), true), (CGFloat(0), false)] {
                let base = 1.85 + offset
                let a = base - width / 2, b = base + width / 2
                let apex = head(Geo.polar(base + tilt + twitch, R + size))
                let ear = Geo.leaf(head(Geo.polar(a, R * 0.78)), apex, head(Geo.polar(b, R * 0.78)), bulge: 0.12, tip: 0.12)
                if isFar { f.faint.append(ear) } else { f.solid.append(ear) }
            }
        case let .floppy(length, width):
            let root = head(Geo.polar(1.95, R * 0.72))
            let flap = asleep ? 0 : 0.45 * sin(tau * t + 0.5)
            let angle = asleep ? CGFloat.pi + 1.3 : CGFloat.pi - 0.15 + flap + headAngle
            let tip = root + Geo.polar(angle, length)
            let side = Geo.polar(angle + .pi / 2, width * 0.9)
            f.solid.append(Geo.leaf(root + side * 0.6, tip, root - side * 0.6, bulge: 0.35, tip: 0.3))
            f.solid.append(Geo.capsule(root, width * 0.55, tip - Geo.polar(angle, width * 0.6), width * 0.95))
        case let .long(length, width):
            for (offset, isFar) in [(CGFloat(-0.3), true), (CGFloat(0), false)] {
                let root = head(Geo.polar(1.95 + offset, R * 0.7))
                // Asleep: ears lie back, and now and then the near one flicks.
                let flick = isFar ? 0 : -0.5 * pow(max(0, sin(tau * t * 2 + 0.4)), 10)
                let bounce = asleep ? 0.9 + flick : 0.25 * sin(tau * t - 0.6 + offset)
                let angle = headAngle + 1.95 + offset * 0.5 + bounce
                let tip = root + Geo.polar(angle, length)
                let side = Geo.polar(angle + .pi / 2, width)
                let ear = Geo.leaf(root + side * 0.6, tip, root - side * 0.6, bulge: 0.2, tip: 0.18)
                if isFar { f.faint.append(ear) } else { f.solid.append(ear) }
            }
        case let .round(radius):
            f.faint.append(Geo.circle(head(Geo.polar(1.45, R * 0.95)), radius * 0.9))
            f.solid.append(Geo.circle(head(Geo.polar(1.95, R * 0.95)), radius))
        case .none:
            break
        }

        // Neck: thick where it meets the chest, slimmer at the head.
        let neckRoot = max(s.neckWidth, s.chestRadius * 0.6)
        f.solid.append(Geo.capsule(neckBase, neckRoot, headC + Geo.polar(neckDir, -R * 0.25), s.neckWidth * 0.9))

        // Cranium, cheeks, muzzle and jaw.
        f.solid.append(Geo.circle(headC, R))
        let cheek = s.cheeks + cheeksBoost
        if cheek > 0 {
            f.solid.append(Geo.circle(head(Geo.polar(-0.85, R * (0.42 + 0.12 * cheeksBoost))), R * (0.6 + 0.22 * cheek)))
        }
        let snoutDir = headAngle + s.snoutAngle
        let snoutEnd = headC + Geo.polar(snoutDir, R * 0.55 + s.snoutLength)
        f.solid.append(Geo.capsule(headC + Geo.polar(snoutDir, R * 0.3), R * 0.62, snoutEnd, s.snoutRadius))
        let down = snoutDir - .pi / 2
        if s.jaw > 0 {
            let chin = snoutEnd + Geo.polar(down, s.snoutRadius * 0.5) + Geo.polar(snoutDir, -s.snoutRadius * 0.9)
            f.solid.append(Geo.capsule(headC + Geo.polar(down, R * 0.3), R * 0.58, chin, s.snoutRadius * 0.55 * s.jaw))
        }
        if tongue {
            // Panting: the tongue lolls out of the side of the mouth and flaps.
            let mouth = snoutEnd + Geo.polar(down, s.snoutRadius * 0.55) + Geo.polar(snoutDir, -s.snoutRadius * 0.7)
            let dir = snoutDir - 1.75 + 0.25 * sin(tau * t * 2)
            f.solid.append(Geo.capsule(mouth, s.snoutRadius * 0.38, mouth + Geo.polar(dir, s.snoutRadius * 1.5), s.snoutRadius * 0.5))
        }

        if s.mane {
            // Tufts streaming back along the neck, plus a forelock.
            let perp = neckDir + .pi / 2
            for i in 0..<5 {
                let u = 0.12 + CGFloat(i) * 0.19
                let wave = asleep ? 0 : 0.22 * sin(tau * t - CGFloat(i) * 0.9)
                let p = neckBase + Geo.polar(neckDir, s.neckLength * u) + Geo.polar(perp, s.neckWidth * (0.95 - u * 0.25))
                let apex = p + Geo.polar(neckDir + 2.45 + wave, 2.1 - u * 0.6)
                f.solid.append(Geo.leaf(p + Geo.polar(neckDir, 0.7), apex, p - Geo.polar(neckDir, 0.7), bulge: 0.2, tip: 0.2))
            }
            let crown = head(Geo.polar(1.7, R * 0.95))
            f.solid.append(Geo.leaf(crown + Geo.polar(headAngle + 2.6, 0.4), crown + Geo.polar(headAngle + 0.4, 1.3),
                                    crown + Geo.polar(headAngle - 0.6, 0.4), bulge: 0.15, tip: 0.2))
        }

        // Eye: an almond cut-out, or a sleepy slit.
        let eye = head(CGPoint(x: R * 0.38, y: R * 0.22))
        if asleep {
            f.holes.append(Geo.stroke([eye + CGPoint(x: -0.5, y: 0.08), eye + CGPoint(x: 0, y: -0.12), eye + CGPoint(x: 0.5, y: 0.08)], width: 0.26))
        } else {
            f.holes.append(Geo.ellipse(eye, rx: s.eyeRadius * 1.1, ry: s.eyeRadius * 0.95, angle: headAngle + 0.3))
        }
    }

    // MARK: Tail

    private static func addTail(to f: inout SpriteFrame, _ s: Species, base: CGPoint, pitch: CGFloat, t: CGFloat, asleep: Bool) {
        let steps = 12
        func radii(_ profile: (CGFloat) -> CGFloat) -> [CGFloat] {
            (0...steps).map { profile(CGFloat($0) / CGFloat(steps)) }
        }
        switch s.tail {
        case let .whip(length, width, lift, curl):
            let pts = Geo.walk(from: base, length: length, steps: steps) { u in
                // Asleep: resting on the ground, the tip flicking now and then.
                if asleep { return .pi + 0.15 - curl * 1.2 * pow(u, 2) - 0.9 * pow(u, 3) * pow(max(0, sin(tau * t * 2)), 4) }
                return .pi - lift - curl * u + pitch + 0.35 * sin(tau * t - u * 3)
            }
            f.solid += Geo.tube(pts, radii { width * (1.15 - 0.5 * $0) })
        case let .wag(length, width, angle):
            let pts = Geo.walk(from: base, length: length, steps: steps) { u in
                // Asleep: lying flat, thumping twice per breath.
                if asleep { return .pi + 0.2 + 0.2 * u - 0.8 * u * pow(max(0, sin(tau * t * 2)), 6) }
                return angle + 0.3 * u + pitch + 0.4 * sin(tau * t * 2 - u)
            }
            f.solid += Geo.tube(pts, radii { width * (1.2 - 0.6 * $0) })
        case let .bushy(length, width, lift):
            let pts = Geo.walk(from: base, length: length, steps: steps) { u in
                if asleep { return .pi + 0.1 - 0.9 * pow(u, 2) }
                return .pi - lift + 0.35 * u + pitch + 0.18 * sin(tau * t - u * 2.5)
            }
            f.solid += Geo.tube(pts, radii { width * (0.4 + 0.95 * pow(sin(.pi * min(1, $0 * 1.05)), 0.7)) + 0.12 })
        case let .pom(radius):
            // Bounces twice per stride: the corgi butt wiggle.
            let wiggle = asleep ? 0 : 0.35 * sin(tau * t * 2)
            let c = base + CGPoint(x: -radius * 0.2, y: radius * 0.35 + wiggle)
            f.solid.append(Geo.circle(c, radius))
            f.solid.append(Geo.circle(c + CGPoint(x: -radius * 0.35, y: radius * 0.3), radius * 0.62))
        case let .flowing(length, width):
            let pts = Geo.walk(from: base, length: length, steps: steps) { u in
                if asleep { return .pi + 0.05 - 0.25 * u }
                return .pi - 0.15 + 0.85 * u + pitch + 0.2 * sin(tau * t - u * 3)
            }
            f.solid += Geo.tube(pts, radii { width * (0.75 + 0.55 * sin(.pi * $0)) * (1 - 0.45 * $0) })
        case .none:
            break
        }
    }
}
