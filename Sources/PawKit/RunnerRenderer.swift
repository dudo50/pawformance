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

    public var bounds: CGRect {
        (solid + faint + props + fur).reduce(CGRect.null) { $0.union($1.boundingBoxOfPath) }
    }

    /// Bounds including decorations (a howl's sound waves).
    public var extent: CGRect { accents.reduce(bounds) { $0.union($1.boundingBoxOfPath) } }

    public func transformed(_ t: CGAffineTransform) -> SpriteFrame {
        var t = t
        func map(_ ps: [CGPath]) -> [CGPath] { ps.compactMap { $0.copy(using: &t) } }
        return SpriteFrame(solid: map(solid), faint: map(faint), holes: map(holes), accents: map(accents),
                           props: map(props), fur: map(fur), anchor: anchor.applying(t))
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
        let g = s.hooves && s.gait == .gallop ? GaitCycle.horseGallop : s.gait.cycle
        func leg(_ keys: [GaitCycle.Key], _ touchdown: CGFloat, rest: [CGFloat], swing: CGFloat) -> LegPose {
            let a = GaitCycle.sample(keys, t - touchdown)
            return LegPose(joints: zip(a, rest).map { k, r in r + (k - r) * swing })
        }
        let td = g.touchdown
        // Spine: stretched when the legs reach fore and aft, gathered (and arched) when they bunch up.
        let ext = cos(tau * (t - g.extended))
        let pitch = s.stanceTilt + s.pitchAmp * sin(tau * (t - g.extended - 0.12))
        var p = Pose(length: s.bodyLength * (1 + s.spineFlex * 0.55 * ext), neckDir: s.neckAngle + (pitch - s.stanceTilt) * 0.5)
        p.pitch = pitch
        p.arch = s.hipRadius * s.archAmount * max(0, -ext)
        p.frontFar = leg(g.front, td.0, rest: GaitCycle.restFront, swing: s.frontSwing / 0.9)
        p.frontNear = leg(g.front, td.1, rest: GaitCycle.restFront, swing: s.frontSwing / 0.9)
        p.hindFar = leg(g.hind, td.2, rest: GaitCycle.restHind, swing: s.hindSwing / 0.9)
        p.hindNear = leg(g.hind, td.3, rest: GaitCycle.restHind, swing: s.hindSwing / 0.9)
        p.headAngle = -(pitch - s.stanceTilt) * 0.5 + 0.04 * sin(tau * t + 0.5)
        p.tailT = t
        p.earT = t
        // Airtime: a smooth arc while no foot is down.
        let (start, span) = g.flight
        if span > 0 {
            let u = (t - start + 1).truncatingRemainder(dividingBy: 1) / span
            if u < 1 { p.lift = s.suspension * sin(.pi * u) }
        }
        p.wheelAngle = -t * tau / 6 // one spoke per stride, so the loop is seamless
        return p
    }

    /// The animal standing still, for reference sheets.
    public static func standing(_ s: Species) -> SpriteFrame { s.plan == .quadruped ? build(s, stand(s)) : planStanding(s) }

    /// Standing still, all four feet down.
    static func stand(_ s: Species) -> Pose {
        var p = Pose(length: s.bodyLength, neckDir: s.neckAngle)
        p.pitch = s.stanceTilt
        if s.crouch > 0 {
            // Haunches folded: tip the body up at the front until all four feet touch the ground.
            p.hindNear = LegPose(flex: s.crouch); p.hindFar = p.hindNear
            let bones = boneLengths(s)
            for _ in 0..<4 {
                func foot(_ front: Bool) -> CGPoint {
                    var q = (front ? Geo.polar(p.pitch, p.length) : .zero) + legRoot(s, front: front).rotated(p.pitch)
                    let a = jointAngles(front ? p.frontNear : p.hindNear, front: front)
                    for i in 0..<3 { q = q + Geo.down(a[i], (front ? bones.front : bones.hind)[i]) }
                    return q
                }
                p.pitch += (foot(false).y - foot(true).y) / p.length
            }
            p.neckDir = s.neckAngle + (p.pitch - s.stanceTilt) * 0.3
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

    /// Bone lengths for (front, hind). The lower hind bones are scaled so that, standing, all four
    /// feet reach the ground at the same time.
    static func boneLengths(_ s: Species) -> (front: [CGFloat], hind: [CGFloat]) {
        let front = [s.frontUpper, s.frontLower, s.frontFoot]
        let rf = GaitCycle.restFront, rh = GaitCycle.restHind
        let frontDrop = legRoot(s, front: true).y * -1 + zip(front, rf).map { $0 * cos($1) }.reduce(0, +)
        let tiltRise = s.bodyLength * sin(s.stanceTilt)
        let hindTarget = frontDrop + tiltRise - legRoot(s, front: false).y * -1
        let lower = s.hindLower * cos(rh[1]) + s.hindFoot * cos(rh[2])
        let k = max(0.6, min(1.7, (hindTarget - s.hindUpper * cos(rh[0])) / lower))
        return (front, [s.hindUpper, s.hindLower * k, s.hindFoot * k])
    }

    /// Where a leg attaches, relative to the shoulder (front) or hip (hind) on an unpitched body.
    static func legRoot(_ s: Species, front: Bool) -> CGPoint {
        front ? CGPoint(x: s.chestRadius * 0.3, y: -s.chestRadius * 0.22) : CGPoint(x: -s.hipRadius * 0.08, y: 0)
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

    static func build(_ s: Species, _ p: Pose) -> SpriteFrame {
        let hip = CGPoint.zero
        let shoulder = hip + Geo.polar(p.pitch, p.length)

        let bones = boneLengths(s)
        func makeLeg(_ l: LegPose, front: Bool) -> Leg {
            let root = (front ? shoulder : hip) + legRoot(s, front: front).rotated(p.pitch)
            let a = jointAngles(l, front: front), len = front ? bones.front : bones.hind
            var pts = [root]
            for i in 0..<3 { pts.append(pts[i] + Geo.down(a[i], len[i])) }
            return Leg(p: pts, toe: a[3], front: front)
        }
        func frontLeg(_ l: LegPose) -> Leg { makeLeg(l, front: true) }
        func hindLeg(_ l: LegPose) -> Leg { makeLeg(l, front: false) }

        let farShapes = [frontLeg(p.frontFar), hindLeg(p.hindFar)].map { legShapes($0, s) }
        let nearHind = hindLeg(p.hindNear)
        let nearShapes = [frontLeg(p.frontNear), nearHind].map { legShapes($0, s) }

        var f = SpriteFrame()
        f.faint += farShapes.flatMap { $0 }

        // Tail goes behind the body.
        let tailBase = hip + CGPoint(x: -s.hipRadius * 0.82, y: s.hipRadius * 0.42).rotated(p.pitch)
        addTail(to: &f, s, base: tailBase, pitch: p.pitch, t: p.tailT, asleep: false)

        // Body, neck and head as ONE continuous outline, the way an illustrator draws it: rump,
        // belly, chest, up the throat, round the chin and nose, over the poll and down the crest.
        let neckBase = shoulder + CGPoint(x: s.chestRadius * 0.25, y: s.chestRadius * 0.3).rotated(p.pitch)
        let headC = neckBase + Geo.polar(p.neckDir, s.neckLength)
        var outline = bodyPoints(s, hip: hip, length: p.length, pitch: p.pitch, arch: p.arch)
        outline.replaceSubrange(6...6, with: neckHeadChain(s, neckBase: neckBase, headC: headC, headAngle: p.headAngle))
        f.solid.append(Geo.smoothClosed(outline))
        if s.spots { addSpots(to: &f, s, hip: hip, length: p.length, pitch: p.pitch, arch: p.arch) }
        f.solid += nearShapes.flatMap { $0 }
        addHead(to: &f, s, headC: headC, headAngle: p.headAngle, neckBase: neckBase, neckDir: p.neckDir,
                t: p.earT, asleep: p.asleep, tongue: p.tongue, cheeksBoost: p.cheeksBoost, inSilhouette: true,
                howl: p.howl)
        if s.furTufts > 0 || s.ruff > 0 {
            addCoat(to: &f, s, hip: hip, length: p.length, pitch: p.pitch, neckBase: neckBase, headC: headC, thigh: nearHind)
        }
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

    /// Fur detail for long-coated animals: a fluffy chest, a ruff down the throat and along the
    /// crest, and "britches" on the back of the near thigh. Drawn crisp over the smoothed body.
    private static func addCoat(to f: inout SpriteFrame, _ s: Species, hip: CGPoint, length L: CGFloat, pitch: CGFloat,
                                neckBase: CGPoint, headC: CGPoint, thigh: Leg) {
        let rc = s.chestRadius, k = s.furTufts
        let fwd = Geo.polar(pitch), up = Geo.polar(pitch + .pi / 2)
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { hip + fwd * x + up * y }
        let middle = p(L * 0.5, 0)
        if k > 0 {
            // Chest: fur falling off the breastbone, combed down and back.
            let chest = [p(L + rc * 0.86, -rc * 0.3), p(L + rc * 0.5, -rc * 0.84), p(L + rc * 0.0, -rc * 1.02),
                         p(L - rc * 0.5, -rc * 0.96)]
            f.fur.append(Geo.fringe(chest, away: middle, inset: rc * 0.3) { Geo.jitter($0 + 3, 0.3, 0.42) * rc * k })
            // Britches: long hair on the back of the thigh.
            let d = Geo.unit(thigh.knee - thigh.root), back = CGPoint(x: d.y, y: -d.x)
            let thighEdge = [CGFloat(0.0), 0.3, 0.6].enumerated().map { i, u in
                thigh.root + (thigh.knee - thigh.root) * u + back * (s.legTop * [1.65, 1.3, 0.75][i])
            }
            f.fur.append(Geo.fringe(thighEdge, away: thigh.root + (thigh.knee - thigh.root) * 0.3, inset: s.legTop * 0.4) {
                Geo.jitter($0 + 1, 0.55, 0.8) * s.legTop * k
            })
        }
        if s.ruff > 0 {
            // A ruff of longer hair: down the throat towards the chest, and back along the crest.
            let toHead = headC - neckBase, nl = max(0.001, toHead.length)
            let dir = toHead * (1 / nl), perp = CGPoint(x: -dir.y, y: dir.x)
            let rootW = max(s.neckWidth * 1.1, rc * 0.72), topW = s.neckWidth * 0.85
            func w(_ u: CGFloat) -> CGFloat { rootW + (topW - rootW) * u }
            let axis = neckBase + dir * (nl * 0.5)
            let throat = [CGFloat(0.9), 0.6, 0.3, 0.02].map { u in neckBase + dir * (nl * u) - perp * (w(u) * 0.92) }
            f.fur.append(Geo.fringe(throat, away: axis, inset: rootW * 0.3) { Geo.jitter($0, 0.3, 0.5) * rootW * s.ruff })
            let crest = [CGFloat(0.8), 0.45, 0.1].map { u in
                neckBase + dir * (nl * u) + perp * (w(u) * (1 + s.crest * 4 * u * (1 - u)) * 0.95)
            }
            f.fur.append(Geo.fringe(crest, away: axis, inset: rootW * 0.25) { Geo.jitter($0 + 5, 0.14, 0.24) * rootW * s.ruff })
        }
    }

    /// A leg drawn from its bones: the muscle masses of the upper arm or thigh, a forearm or
    /// gaskin tapering to a slim pastern or metatarsus, the bony points of elbow and hock, and a
    /// paw (or hoof).
    static func legShapes(_ l: Leg, _ s: Species) -> [CGPath] {
        let W = s.legTop, B = s.legBottom
        let p = l.p
        func lerp(_ a: CGPoint, _ b: CGPoint, _ u: CGFloat) -> CGPoint { a + (b - a) * u }
        // Centre line with (front, back) half-widths at each point.
        var spine: [(CGPoint, CGFloat, CGFloat)]
        let buried = p[0] + Geo.unit(p[0] - p[1]) * (W * 0.9)
        if l.front {
            spine = [
                (buried, 1.05 * W, 1.05 * W),
                (p[0], 1.05 * W, 1.1 * W),
                (lerp(p[0], p[1], 0.6), 0.85 * W, 0.95 * W),
                (p[1], 0.7 * W, 0.95 * W),                 // elbow: the point sticks out behind
                (lerp(p[1], p[2], 0.3), 0.62 * W, 0.56 * W), // forearm muscle
                (lerp(p[1], p[2], 0.78), 0.46 * W, 0.42 * W),
                (p[2], 0.95 * B, 1.05 * B),                // wrist
                (lerp(p[2], p[3], 0.55), 0.78 * B, 0.78 * B),
                (p[3], 0.82 * B, 0.82 * B),
            ]
        } else {
            spine = [
                (buried, 1.3 * W, 1.3 * W),
                (p[0], 1.25 * W, 1.45 * W),
                (lerp(p[0], p[1], 0.5), 1.12 * W, 1.42 * W), // thigh: front of the flank, big hamstrings
                (p[1], 0.76 * W, 1.0 * W),                 // stifle
                (lerp(p[1], p[2], 0.35), 0.5 * W, 0.74 * W), // gaskin
                (lerp(p[1], p[2], 0.8), 0.36 * W, 0.4 * W),
                (p[2], 0.9 * B, 1.0 * B + 0.5 * B),        // hock, with its point
                (lerp(p[2], p[3], 0.5), 0.78 * B, 0.78 * B),
                (p[3], 0.82 * B, 0.82 * B),
            ]
        }
        var front: [CGPoint] = [], back: [CGPoint] = []
        for i in spine.indices {
            let a = spine[max(0, i - 1)].0, b = spine[min(spine.count - 1, i + 1)].0
            let d = Geo.unit(b - a)
            let n = CGPoint(x: -d.y, y: d.x) // forward side for a leg pointing down
            front.append(spine[i].0 + n * spine[i].1)
            back.append(spine[i].0 - n * spine[i].2)
        }
        var shapes = [Geo.smoothClosed(front + back.reversed(), tension: 0.8)]

        let toeDir = Geo.down(l.toe, 1), up = CGPoint(x: -toeDir.y, y: toeDir.x)
        if s.hooves {
            // Fetlock, a sloping pastern, then the hoof: its front wall parallel to the pastern,
            // flaring to a flat sole. Standing, the pastern slopes ~0.55 rad forward.
            let k = s.paw
            let pastern = l.toe - (.pi / 2 - 0.55)
            let coronet = p[3] + Geo.down(pastern, k * 0.95)
            shapes.append(Geo.circle(p[3], B * 1.05)) // fetlock joint
            shapes.append(Geo.capsule(p[3], B * 0.9, coronet, B * 0.72))
            let rot = pastern - 0.55
            func hoof(_ x: CGFloat, _ y: CGFloat) -> CGPoint { coronet + CGPoint(x: x * k, y: y * k).rotated(rot) }
            shapes.append(Geo.smoothClosed([hoof(-0.42, 0.08), hoof(0.32, 0.02), hoof(0.82, -0.9), hoof(-0.48, -0.86)], tension: 0.3))
        } else {
            // Paw: a compact oval of toes ahead of the heel pad. Big feet get longer, not rounder.
            let big = l.front ? 1 : s.hindPaw
            let rx = s.paw * 1.12 * big, ry = s.paw * 0.6 * (1 + (big - 1) * 0.2)
            shapes.append(Geo.ellipse(p[3] + toeDir * (rx * 0.5) + up * (ry * 0.15), rx: rx, ry: ry, angle: l.toe - .pi / 2))
        }
        return shapes
    }

    /// The torso as one smooth outline through anatomical landmarks.
    static func bodyOutline(_ s: Species, hip: CGPoint, length L: CGFloat, pitch: CGFloat, arch: CGFloat,
                            breath: CGFloat = 1) -> CGPath {
        Geo.smoothClosed(bodyPoints(s, hip: hip, length: L, pitch: pitch, arch: arch, breath: breath))
    }

    /// Torso landmarks, counter-clockwise from the rump. Index 6 is the base of the neck.
    static func bodyPoints(_ s: Species, hip: CGPoint, length L: CGFloat, pitch: CGFloat, arch: CGFloat,
                           breath: CGFloat = 1) -> [CGPoint] {
        let rh = s.hipRadius * breath, rc = s.chestRadius * breath
        let small = min(rh, rc)
        let fwd = Geo.polar(pitch), up = Geo.polar(pitch + .pi / 2)
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { hip + fwd * x + up * y }
        return [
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
        ]
    }

    /// The neck and head part of the outline: up the throat, round the species' head profile from
    /// chin to nose to poll, then down the (arched) crest.
    static func neckHeadChain(_ s: Species, neckBase: CGPoint, headC: CGPoint, headAngle: CGFloat) -> [CGPoint] {
        let R = s.headRadius
        let toHead = headC - neckBase, L = max(0.001, toHead.length)
        let dir = toHead * (1 / L), perp = CGPoint(x: -dir.y, y: dir.x)
        let rootW = max(s.neckWidth * 1.1, s.chestRadius * 0.72), topW = s.neckWidth * 0.85
        func width(_ u: CGFloat) -> CGFloat { rootW + (topW - rootW) * u }
        let tilt = headAngle + s.headTilt
        func local(_ p: CGPoint) -> CGPoint { headC + (p * R).rotated(tilt) }

        var chain = [CGFloat(0.3), 0.7].map { u in neckBase + dir * (L * u) - perp * (width(u) * 0.95) }
        // The profile is drawn clockwise from the back of the skull; walk it the other way and
        // skip the part hidden inside the neck.
        let rev = Array(s.headShape.reversed())
        let visible: (CGPoint) -> Bool = { $0.x > -0.7 }
        if let end = rev.indices.first(where: { !visible(rev[$0]) && visible(rev[($0 + 1) % rev.count]) }) {
            var i = (end + 1) % rev.count
            repeat {
                chain.append(local(rev[i]))
                i = (i + 1) % rev.count
            } while visible(rev[i]) && i != (end + 1) % rev.count
        }
        chain += [CGFloat(0.7), 0.3].map { u in
            neckBase + dir * (L * u) + perp * (width(u) + s.crest * rootW * 4 * u * (1 - u))
        }
        return chain
    }

    private static func addSpots(to f: inout SpriteFrame, _ s: Species, hip: CGPoint, length L: CGFloat,
                                 pitch: CGFloat, arch: CGFloat) {
        let small = min(s.hipRadius, s.chestRadius)
        let fwd = Geo.polar(pitch), up = Geo.polar(pitch + .pi / 2)
        // Hand-scattered so it reads as a coat, not a grid. (x along spine, y up, size)
        let layout: [(CGFloat, CGFloat, CGFloat)] = [
            (0.0, 0.5, 0.3), (0.12, 0.2, 0.32), (0.2, 0.62, 0.3), (0.3, 0.32, 0.34), (0.4, 0.66, 0.3),
            (0.46, 0.06, 0.3), (0.52, 0.4, 0.34), (0.62, 0.7, 0.3), (0.68, 0.18, 0.32), (0.78, 0.5, 0.32),
            (0.88, 0.8, 0.28), (0.9, 0.22, 0.3), (1.0, 0.55, 0.3), (0.08, -0.12, 0.26), (0.34, -0.06, 0.26),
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

    /// Sits back on its haunches, points its muzzle at the sky and howls.
    static func howl(_ s: Species, _ t: CGFloat) -> Pose {
        var p = stand(s)
        let r = ease(seg(t, 0, 0.2)) * (1 - ease(seg(t, 0.84, 1)))
        let song = ease(seg(t, 0.24, 0.36)) * (1 - ease(seg(t, 0.74, 0.84)))
        p.pitch = s.stanceTilt + 0.62 * r
        p.hindNear = LegPose(theta: 0.55 * r, flex: 0.95 * r); p.hindFar = LegPose(theta: 0.5 * r, flex: r)
        p.frontNear = LegPose(theta: -0.06 * r); p.frontFar = LegPose(theta: 0.04 * r)
        p.neckDir = s.neckAngle + 0.45 * r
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
        if s.plan != .quadruped { return planNap(s, t: t) }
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
                                cheeksBoost: CGFloat = 0, inSilhouette: Bool = false, howl: CGFloat = 0) {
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
                if s.innerEars && !isFar {
                    // The inner ear: a fine fold line up the front of the ear.
                    let from = head(Geo.polar(base + width * 0.12, R * 1.05))
                    let to = head(Geo.polar(base + tilt + twitch + width * 0.04, R + size * 0.62))
                    f.holes.append(Geo.stroke([from, from + (to - from) * 0.55 + Geo.polar(headAngle + base + 1.2, width * 0.12), to], width: width * 0.16))
                }
            }
        case let .floppy(length, width):
            let root = head(Geo.polar(2.35, R * 0.5))
            let flap = asleep ? 0 : 0.32 * sin(tau * t + 0.5)
            let angle = asleep ? CGFloat.pi + 1.3 : CGFloat.pi + 0.8 + flap + headAngle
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

        // Neck: thick where it meets the chest, tapering to the head, arched along the crest.
        let toHead = headC - neckBase, neckLen = max(0.001, toHead.length)
        let dir = toHead * (1 / neckLen), perp = CGPoint(x: -dir.y, y: dir.x)
        let rootW = max(s.neckWidth * 1.1, s.chestRadius * 0.72), topW = s.neckWidth * 0.85
        let mid = neckBase + dir * (neckLen * 0.5)
        if !inSilhouette { f.solid.append(Geo.smoothClosed([
            neckBase + perp * rootW - dir * (rootW * 0.4),
            mid + perp * ((rootW + topW) * 0.5 + s.crest * rootW),
            headC + perp * (R * 0.68) - dir * (R * 0.35),
            headC - perp * (R * 0.7) - dir * (R * 0.1),
            mid - perp * ((rootW + topW) * 0.45),
            neckBase - perp * (rootW * 1.05) + dir * (rootW * 0.15),
        ])) }

        // The head: one traced profile per species.
        let tilt = headAngle + s.headTilt
        func local(_ p: CGPoint) -> CGPoint { headC + (p * R).rotated(tilt) }
        if !inSilhouette { f.solid.append(Geo.smoothClosed(s.headShape.map(local))) }
        if cheeksBoost > 0 {
            f.solid.append(Geo.circle(local(CGPoint(x: 0.42, y: -0.42 - 0.12 * cheeksBoost)), R * (0.55 + 0.3 * cheeksBoost)))
        }
        if tongue {
            // Panting: the tongue lolls out of the side of the mouth and flaps.
            let mouth = local(s.mouthAt)
            let dir = tilt - 1.6 + 0.25 * sin(tau * t * 2)
            f.solid.append(Geo.capsule(mouth, R * 0.17, mouth + Geo.polar(dir, R * 0.62), R * 0.22))
        }

        if s.mane {
            // A smooth band of mane along the crest, lifting a little in the wind.
            let wave = asleep ? 0 : 0.12 * sin(tau * t)
            let steps = 8
            let pts = (0...steps).map { i -> CGPoint in
                let u = CGFloat(i) / CGFloat(steps)
                let along = neckBase + (headC - neckBase) * (0.05 + 0.85 * u)
                let width = (rootW + (topW - rootW) * u) * (1 + s.crest * 4 * u * (1 - u))
                return along + perp * (width * 0.92 + 0.15 + wave * u) - dir * (0.35 * u)
            }
            f.solid += Geo.tube(pts, (0...steps).map { 0.42 + 0.18 * sin(.pi * CGFloat($0) / CGFloat(steps)) })
        }

        if s.ruff > 0 {
            // Cheek ruff: fur flaring back from the jaw towards the neck.
            let cheek = [CGPoint(x: 0.15, y: -0.92), CGPoint(x: -0.3, y: -0.88), CGPoint(x: -0.68, y: -0.66)].map(local)
            f.fur.append(Geo.fringe(cheek, away: headC, inset: R * 0.25) { Geo.jitter($0 + 2, 0.24, 0.36) * R * s.ruff })
        }
        if !s.mouthLine.isEmpty {
            f.holes.append(Geo.stroke(s.mouthLine.map(local), width: R * 0.085))
        }
        if howl > 0 {
            // Sound waves rolling off the muzzle, one after another.
            let nose = local(s.headShape.max { $0.x < $1.x } ?? CGPoint(x: 1, y: 0))
            for i in 0..<2 {
                let phase = (t * 3 + CGFloat(i) * 0.5).truncatingRemainder(dividingBy: 1)
                let r = R * (0.45 + 1.1 * phase)
                let arc = (0...6).map { j in nose + Geo.polar(tilt - 0.55 + 1.1 * CGFloat(j) / 6, r) }
                f.accents.append(Geo.stroke(arc, width: 0.42 * howl * (1 - 0.5 * phase)))
            }
        }

        // Eye: an almond cut-out, or a sleepy slit.
        let eye = local(s.eyeAt)
        if asleep {
            f.holes.append(Geo.stroke([eye + CGPoint(x: -0.5, y: 0.08), eye + CGPoint(x: 0, y: -0.12), eye + CGPoint(x: 0.5, y: 0.08)], width: 0.26))
        } else {
            let rx = s.eyeRadius * 1.15
            f.holes.append(Geo.ellipse(eye, rx: rx, ry: rx * s.eyeAspect, angle: tilt + s.eyeSlant))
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
                if asleep {
                    let thump = s.napStyle == .chinDown ? 0.7 * u * pow(max(0, sin(tau * t * 2)), 6) : 0
                    return .pi + (s.napStyle == .chinDown ? 0.15 + 0.15 * u : 0.1 - 0.9 * pow(u, 2)) - thump
                }
                return .pi - lift + 0.35 * u + pitch + 0.18 * sin(tau * t - u * 2.5)
            }
            let r = radii { width * (0.4 + 0.95 * pow(sin(.pi * min(1, $0 * 1.05)), 0.7)) + 0.12 }
            f.solid += Geo.tube(pts, r)
            if s.furTufts > 0 {
                // Guard hairs along both edges, combed towards the tip, ending in a pointed brush.
                let k = s.furTufts
                for (side, index) in [(CGFloat(1), [4, 6, 8, 10, 12]), (-1, [3, 5, 7, 9, 11, 12])] {
                    let edge = index.map { i -> CGPoint in
                        let d = Geo.unit(pts[min(steps, i + 1)] - pts[i - 1])
                        return pts[i] + CGPoint(x: -d.y, y: d.x) * (side * r[i] * 0.9)
                    }
                    let sharp: CGFloat = side > 0 ? 0.45 : 1
                    f.fur.append(Geo.fringe(edge, away: pts[steps / 2] - (pts[steps] - pts[0]) * 4, inset: width * 0.4) { i in
                        (Geo.jitter(i + (side > 0 ? 0 : 4), 0.32, 0.5) * r[index[i + 1]] * k + 0.08) * sharp
                    })
                }
                let d = Geo.unit(pts[steps] - pts[steps - 2]), n = CGPoint(x: -d.y, y: d.x), e = r[steps]
                let tip = pts[steps] + d * (e * 2.1 * k)
                let brush = CGMutablePath()
                brush.move(to: pts[steps] - d * e + n * e)
                brush.addQuadCurve(to: tip, control: pts[steps] + d * e + n * (e * 0.9))
                brush.addQuadCurve(to: pts[steps] - d * e - n * e, control: pts[steps] + d * e - n * (e * 0.7))
                brush.closeSubpath()
                f.fur.append(brush)
            }
                case let .pom(radius):
            // Bounces twice per stride: the corgi butt wiggle.
            let wiggle = asleep ? 0 : 0.35 * sin(tau * t * 2)
            let c = base + CGPoint(x: -radius * 0.2, y: radius * 0.35 + wiggle)
            f.solid.append(Geo.circle(c, radius))
            f.solid.append(Geo.circle(c + CGPoint(x: -radius * 0.35, y: radius * 0.3), radius * 0.62))
        case let .flowing(length, width):
            // One flowing mass of hair from a short dock, with two finer wisps trailing off the end.
            let main = Geo.walk(from: base, length: length, steps: steps) { u in
                if asleep { return .pi + 1.2 - 0.15 * u }
                return .pi - 0.25 + 0.8 * u + pitch + 0.2 * sin(tau * t - u * 3)
            }
            f.solid += Geo.tube(main, radii { width * (0.62 + 0.6 * sin(.pi * min(1, $0 * 1.1))) * (1 - 0.62 * $0) + 0.04 })
        case let .saber(length, width):
            let pts = Geo.walk(from: base, length: length, steps: steps) { u in
                if asleep {
                    let thump = s.napStyle == .chinDown ? 0.7 * u * pow(max(0, sin(tau * t * 2)), 6) : 0
                    return .pi + 0.15 + 0.15 * u - thump
                }
                return .pi + 0.38 - 0.8 * u + pitch + 0.16 * sin(tau * t - u * 2.5)
            }
            f.solid += Geo.tube(pts, radii { width * (0.6 + 0.62 * pow(sin(.pi * min(1, $0 * 1.08)), 0.8)) * (1 - 0.3 * $0) + 0.08 })
        case .none:
            break
        }
    }
}
