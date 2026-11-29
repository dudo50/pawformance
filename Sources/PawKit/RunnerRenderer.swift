import CoreGraphics
import Foundation

/// One frame of a runner as vector shapes.
public struct SpriteFrame {
    /// The near side of the animal, fully opaque.
    public var solid: [CGPath] = []
    /// Far-side legs and ears, drawn semi-transparent for depth.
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
/// The body is a smooth spline through anatomical landmarks (rump, croup, back, withers,
/// breastbone, chest, belly) that stretches, gathers and arches with the stride. Legs swing on
/// phase-offset sinusoids, fold only during the swing phase, carry muscle masses at the top
/// (haunch, shoulder) and end in shaped paws. The lowest paw is pinned to the ground.
public enum RunnerRenderer {
    private static let tau = Geo.tau

    // MARK: Run cycle

    /// The animal at phase `t` ∈ [0, 1) of its stride, in local units, facing right.
    public static func run(_ s: Species, t: CGFloat) -> SpriteFrame {
        run(s, t: t, asleep: false)
    }

    private struct Leg {
        var root, knee, foot: CGPoint
        var upperAngle, lowerAngle: CGFloat
        var front: Bool
    }

    static func run(_ s: Species, t: CGFloat, asleep: Bool) -> SpriteFrame {
        let sn = sin(tau * t), cs = cos(tau * t)
        let length = s.bodyLength * (1 + s.spineFlex * sn)
        let pitch = s.pitchAmp * cs
        let hip = CGPoint.zero
        let shoulder = hip + Geo.polar(pitch, length)
        let arch = s.hipRadius * s.archAmount * max(0, -sn)

        func frontLeg(_ phi: CGFloat) -> Leg {
            let u = tau * (t + phi)
            let theta = s.frontSwing * sin(u)
            let flex = max(0, cos(u))
            let root = shoulder + CGPoint(x: 0.3, y: -s.legDrop).rotated(pitch)
            let lowerAngle = theta - flex * s.frontFold
            let knee = root + Geo.down(theta, s.frontUpper)
            let foot = knee + Geo.down(lowerAngle, s.frontLower)
            return Leg(root: root, knee: knee, foot: foot, upperAngle: theta, lowerAngle: lowerAngle, front: true)
        }

        func hindLeg(_ phi: CGFloat) -> Leg {
            let u = tau * (t + phi)
            let theta = -s.hindSwing * sin(u)
            let flex = max(0, -cos(u))
            let root = hip + CGPoint(x: -0.2, y: -s.legDrop).rotated(pitch)
            let upperAngle = theta - s.hock - flex * 0.35
            let lowerAngle = theta + s.hock * 0.8 + flex * s.hindFold
            let knee = root + Geo.down(upperAngle, s.hindUpper)
            let foot = knee + Geo.down(lowerAngle, s.hindLower)
            return Leg(root: root, knee: knee, foot: foot, upperAngle: upperAngle, lowerAngle: lowerAngle, front: false)
        }

        let ph = s.gait.phases
        let far = [frontLeg(ph.0), hindLeg(ph.2)]
        let near = [frontLeg(ph.1), hindLeg(ph.3)]
        let farShapes = far.map { legShapes($0, s, theta: $0.front ? s.frontSwing * sin(tau * (t + ph.0)) : -s.hindSwing * sin(tau * (t + ph.2))) }
        let nearShapes = near.map { legShapes($0, s, theta: $0.front ? s.frontSwing * sin(tau * (t + ph.1)) : -s.hindSwing * sin(tau * (t + ph.3))) }

        var f = SpriteFrame()
        f.faint += farShapes.flatMap { $0 }

        // Tail goes behind the body.
        let tailBase = hip + CGPoint(x: -s.hipRadius * 0.82, y: s.hipRadius * 0.42).rotated(pitch)
        addTail(to: &f, s, base: tailBase, pitch: pitch, t: asleep ? t * 0.3 : t, asleep: false)

        f.solid.append(bodyOutline(s, hip: hip, length: length, pitch: pitch, arch: arch))
        if s.spots { addSpots(to: &f, s, hip: hip, length: length, pitch: pitch, arch: arch) }
        f.solid += nearShapes.flatMap { $0 }

        // Head and neck.
        let neckBase = shoulder + CGPoint(x: s.chestRadius * 0.25, y: s.chestRadius * 0.3).rotated(pitch)
        let neckDir = s.neckAngle + pitch * 0.6 + 0.07 * sin(tau * t + 1)
        let headC = neckBase + Geo.polar(neckDir, s.neckLength)
        let headAngle = pitch * 0.4 + 0.05 * sin(tau * t + 0.5) - (asleep ? 0.35 : 0)
        addHead(to: &f, s, headC: headC, headAngle: headAngle, neckBase: neckBase, neckDir: neckDir, t: t, asleep: asleep)
        f.anchor = headC + CGPoint(x: -s.headRadius * 0.3, y: s.headRadius)

        // Pin the lowest paw to the ground, then add airtime at full stretch.
        let lowest = (farShapes + nearShapes).flatMap { $0 }.map { $0.boundingBoxOfPath.minY }.min() ?? 0
        let lift = s.suspension * pow(max(0, sn), 2)
        return f.transformed(CGAffineTransform(translationX: 0, y: -lowest + lift))
    }

    /// A leg: muscle mass at the top (haunch or shoulder), two tapered segments, a shaped paw.
    private static func legShapes(_ l: Leg, _ s: Species, theta: CGFloat) -> [CGPath] {
        let mid = (s.legTop + s.legBottom) / 2
        var shapes: [CGPath] = []
        // Muscle: a cone from deep inside the body that tapers into the leg (thigh or shoulder),
        // so legs grow out of the torso instead of being stuck onto it.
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

    // MARK: Nap

    /// A curled-up loaf with slow breathing and floating z's. Shown when the machine idles.
    public static func nap(_ s: Species, t: CGFloat) -> SpriteFrame {
        if s.napsStanding {
            // Horses doze on their feet: legs still, head low, slow breathing.
            var still = s
            still.frontSwing = 0; still.hindSwing = 0; still.suspension = 0
            still.spineFlex = 0.012; still.pitchAmp = 0; still.archAmount = 0
            still.neckAngle = s.neckAngle - 0.55
            return run(still, t: t, asleep: true)
        }
        var f = SpriteFrame()
        let breath = 1 + 0.045 * sin(tau * t)
        let rh = s.hipRadius * breath, rc = s.chestRadius * breath
        let length = s.bodyLength * 0.85
        let hip = CGPoint(x: 0, y: rh * 0.9)
        let shoulder = CGPoint(x: length, y: rh * 0.9)

        // Tail resting on the ground behind.
        addTail(to: &f, s, base: hip + CGPoint(x: -rh * 0.75, y: -rh * 0.45), pitch: 0, t: t, asleep: true)

        // Paws tucked forward; far paw peeks out ahead.
        let pr = max(s.paw, s.legBottom) * 1.05
        let pawTip = shoulder.x + rc + s.headRadius * 0.8
        f.faint.append(Geo.capsule(CGPoint(x: shoulder.x, y: pr), pr, CGPoint(x: pawTip + 0.6, y: pr * 0.95), pr * 0.95))
        f.solid.append(bodyOutline(s, hip: hip, length: length, pitch: 0, arch: 0, breath: breath))
        if s.spots { addSpots(to: &f, s, hip: hip, length: length, pitch: 0, arch: 0) }
        // Haunch, folded hind paw and front paw.
        f.solid.append(Geo.ellipse(hip + CGPoint(x: rh * 0.3, y: -rh * 0.1), rx: rh * 0.85, ry: rh * 0.7, angle: 0.25))
        f.solid.append(Geo.ellipse(CGPoint(x: hip.x + rh * 0.9, y: pr * 0.8), rx: pr * 1.4 * s.hindPaw, ry: pr * 0.8, angle: 0))
        f.solid.append(Geo.capsule(CGPoint(x: shoulder.x - rc * 0.2, y: pr * 1.2), pr, CGPoint(x: pawTip, y: pr * 0.9), pr * 0.95))

        // Head resting on the paws.
        let neckBase = shoulder + CGPoint(x: rc * 0.3, y: rc * 0.35)
        let headC = CGPoint(x: shoulder.x + rc * 0.8 + s.headRadius * 0.45, y: s.headRadius * 0.95 + pr * 0.9)
        let neckDir = atan2(headC.y - neckBase.y, headC.x - neckBase.x)
        addHead(to: &f, s, headC: headC, headAngle: -0.12, neckBase: neckBase, neckDir: neckDir, t: t, asleep: true)

        f.anchor = CGPoint(x: headC.x - s.headRadius * 0.3, y: headC.y + s.headRadius)
        // Rest on the ground exactly, whatever the breathing does.
        return f.transformed(CGAffineTransform(translationX: 0, y: -f.bounds.minY))
    }

    // MARK: Head

    private static func addHead(to f: inout SpriteFrame, _ s: Species, headC: CGPoint, headAngle: CGFloat,
                                neckBase: CGPoint, neckDir: CGFloat, t: CGFloat, asleep: Bool) {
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
                let bounce = asleep ? 0.9 : 0.25 * sin(tau * t - 0.6 + offset)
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
        if s.cheeks > 0 {
            f.solid.append(Geo.circle(head(Geo.polar(-0.85, R * 0.42)), R * (0.6 + 0.22 * s.cheeks)))
        }
        let snoutDir = headAngle + s.snoutAngle
        let snoutEnd = headC + Geo.polar(snoutDir, R * 0.55 + s.snoutLength)
        f.solid.append(Geo.capsule(headC + Geo.polar(snoutDir, R * 0.3), R * 0.62, snoutEnd, s.snoutRadius))
        if s.jaw > 0 {
            let down = snoutDir - .pi / 2
            let chin = snoutEnd + Geo.polar(down, s.snoutRadius * 0.5) + Geo.polar(snoutDir, -s.snoutRadius * 0.9)
            f.solid.append(Geo.capsule(headC + Geo.polar(down, R * 0.3), R * 0.58, chin, s.snoutRadius * 0.55 * s.jaw))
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
                if asleep { return .pi + 0.15 - curl * 1.2 * pow(u, 2) }
                return .pi - lift - curl * u + pitch + 0.35 * sin(tau * t - u * 3)
            }
            f.solid += Geo.tube(pts, radii { width * (1.15 - 0.5 * $0) })
        case let .wag(length, width, angle):
            let pts = Geo.walk(from: base, length: length, steps: steps) { u in
                if asleep { return .pi + 0.2 + 0.2 * u }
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
            let c = base + CGPoint(x: -radius * 0.2, y: radius * 0.35)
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
