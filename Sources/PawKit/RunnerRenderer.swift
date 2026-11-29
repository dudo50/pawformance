import CoreGraphics
import Foundation

/// One frame of a runner as vector shapes.
public struct SpriteFrame {
    /// The near side of the animal, fully opaque.
    public var solid: [CGPath] = []
    /// Far-side legs, drawn semi-transparent for depth.
    public var faint: [CGPath] = []
    /// Cut-outs (eyes).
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

/// Procedural animal animation: legs swing on sinusoids, knees fold during the swing
/// phase, the spine stretches and gathers, and the lowest paw is pinned to the ground.
public enum RunnerRenderer {
    private static let tau = Geo.tau

    // MARK: Run cycle

    /// The animal at phase `t` ∈ [0, 1) of its stride, in local units, facing right.
    public static func run(_ s: Species, t: CGFloat) -> SpriteFrame {
        run(s, t: t, asleep: false)
    }

    static func run(_ s: Species, t: CGFloat, asleep: Bool) -> SpriteFrame {
        let sn = sin(tau * t), cs = cos(tau * t)
        let spine = s.bodyLength * (1 + s.spineFlex * sn)
        let pitch = s.pitchAmp * cs
        let hip = CGPoint.zero
        let shoulder = hip + Geo.polar(pitch, spine)

        struct Leg { var root, knee, foot: CGPoint; var front: Bool }

        func frontLeg(_ phi: CGFloat) -> Leg {
            let u = tau * (t + phi)
            let theta = s.frontSwing * sin(u)
            let flex = max(0, cos(u))
            let root = shoulder + CGPoint(x: 0.3, y: -s.legDrop).rotated(pitch)
            let knee = root + Geo.down(theta, s.frontUpper)
            let foot = knee + Geo.down(theta - flex * s.frontFold, s.frontLower)
            return Leg(root: root, knee: knee, foot: foot, front: true)
        }

        func hindLeg(_ phi: CGFloat) -> Leg {
            let u = tau * (t + phi)
            let theta = -s.hindSwing * sin(u)
            let flex = max(0, -cos(u))
            let root = hip + CGPoint(x: -0.2, y: -s.legDrop).rotated(pitch)
            let knee = root + Geo.down(theta - s.hock - flex * 0.35, s.hindUpper)
            let foot = knee + Geo.down(theta + s.hock * 0.8 + flex * s.hindFold, s.hindLower)
            return Leg(root: root, knee: knee, foot: foot, front: false)
        }

        let ph = s.gait.phases
        let far = [frontLeg(ph.0), hindLeg(ph.2)]
        let near = [frontLeg(ph.1), hindLeg(ph.3)]

        var f = SpriteFrame()
        let mid = (s.legTop + s.legBottom) / 2
        func legShapes(_ l: Leg) -> [CGPath] {
            let pawCenter = l.foot + CGPoint(x: l.front ? 0.15 : 0.25, y: 0)
            return [
                Geo.capsule(l.root, s.legTop, l.knee, mid),
                Geo.capsule(l.knee, mid, l.foot, s.legBottom),
                Geo.circle(pawCenter, s.paw),
            ]
        }
        far.forEach { f.faint += legShapes($0) }

        // Body: hips, a tucked waist that arches when the stride gathers, and a deep chest.
        let perp = pitch + .pi / 2
        let small = min(s.hipRadius, s.chestRadius)
        let waist = (hip + shoulder) * 0.5 + Geo.polar(perp, small * (0.14 + 0.32 * max(0, -sn)))
        let waistR = small * 0.86
        let chest = shoulder + Geo.polar(perp, -s.chestRadius * 0.1)
        f.solid.append(Geo.capsule(hip, s.hipRadius, waist, waistR))
        f.solid.append(Geo.capsule(waist, waistR, chest, s.chestRadius))
        near.forEach { f.solid += legShapes($0) }

        // Head
        let neckBase = shoulder + CGPoint(x: 0.2, y: s.chestRadius * 0.35).rotated(pitch)
        let neckDir = s.neckAngle + pitch * 0.6 + 0.07 * sin(tau * t + 1)
        let headC = neckBase + Geo.polar(neckDir, s.neckLength)
        let headAngle = pitch * 0.4 + 0.05 * sin(tau * t + 0.5) - (asleep ? 0.35 : 0)
        addHead(to: &f, s, headC: headC, headAngle: headAngle, neckBase: neckBase, neckDir: neckDir, t: t, asleep: asleep)
        f.anchor = headC + CGPoint(x: -s.headRadius * 0.3, y: s.headRadius)

        // Tail
        let tailBase = hip + CGPoint(x: -s.hipRadius * 0.7, y: s.hipRadius * 0.35).rotated(pitch)
        addTail(to: &f, s, base: tailBase, pitch: pitch, t: asleep ? t * 0.3 : t, asleep: false)

        // Pin the lowest paw to the ground, then add airtime at full stretch.
        let lowest = (far + near).map { $0.foot.y }.min()! - s.paw
        let lift = s.suspension * pow(max(0, sn), 2)
        return f.transformed(CGAffineTransform(translationX: 0, y: -lowest + lift))
    }

    // MARK: Nap

    /// A curled-up loaf with slow breathing and floating z's. Shown when the machine idles.
    public static func nap(_ s: Species, t: CGFloat) -> SpriteFrame {
        if s.napsStanding {
            // Horses doze on their feet: legs still, head low, slow breathing.
            var still = s
            still.frontSwing = 0; still.hindSwing = 0; still.suspension = 0
            still.spineFlex = 0.012; still.pitchAmp = 0
            still.neckAngle = s.neckAngle - 0.55
            return run(still, t: t, asleep: true)
        }
        var f = SpriteFrame()
        let breath = 1 + 0.045 * sin(tau * t)
        let hipR = s.hipRadius * breath, chestR = s.chestRadius * breath
        let hip = CGPoint(x: 0, y: hipR)
        let shoulder = CGPoint(x: s.bodyLength * 0.85, y: chestR)

        // Tucked legs: a haunch and paws resting forward on the ground.
        let pawR = max(s.paw, s.legBottom) * 1.05
        f.faint.append(Geo.capsule(shoulder + CGPoint(x: 0, y: -chestR * 0.5), pawR, CGPoint(x: shoulder.x + chestR + s.headRadius + 1.2, y: pawR), pawR))
        f.solid.append(Geo.capsule(hip, hipR, shoulder, chestR))
        f.solid.append(Geo.circle(hip + CGPoint(x: hipR * 0.35, y: -hipR * 0.15), hipR * 0.8))
        f.solid.append(Geo.capsule(shoulder + CGPoint(x: 0, y: -chestR * 0.55), pawR, CGPoint(x: shoulder.x + chestR + s.headRadius + 0.6, y: pawR), pawR))

        // Head resting low and forward.
        let neckBase = shoulder + CGPoint(x: 0.2, y: chestR * 0.2)
        let headC = CGPoint(x: shoulder.x + chestR * 0.8 + s.headRadius * 0.45, y: s.headRadius * 0.95 + pawR * 0.9)
        let neckDir = atan2(headC.y - neckBase.y, headC.x - neckBase.x)
        addHead(to: &f, s, headC: headC, headAngle: -0.12, neckBase: neckBase, neckDir: neckDir, t: t, asleep: true)

        // Tail resting on the ground behind.
        addTail(to: &f, s, base: hip + CGPoint(x: -hipR * 0.75, y: -hipR * 0.45), pitch: 0, t: t, asleep: true)

        f.anchor = CGPoint(x: headC.x - s.headRadius * 0.3, y: headC.y + s.headRadius)
        // Rest on the ground exactly, whatever the breathing does.
        return f.transformed(CGAffineTransform(translationX: 0, y: -f.bounds.minY))
    }

    // MARK: Parts

    private static func addHead(to f: inout SpriteFrame, _ s: Species, headC: CGPoint, headAngle: CGFloat,
                                neckBase: CGPoint, neckDir: CGFloat, t: CGFloat, asleep: Bool) {
        let R = s.headRadius
        func head(_ p: CGPoint) -> CGPoint { headC + p.rotated(headAngle) }

        // Ears go behind the head so they read as attached.
        switch s.ears {
        case let .pointed(size, width, tilt):
            for (offset, isFar) in [(CGFloat(-0.42), true), (CGFloat(0), false)] {
                let base = 1.85 + offset
                let a = base - width / 2, b = base + width / 2
                let apex = head(Geo.polar(base + tilt, R + size))
                let ear = Geo.polygon([head(Geo.polar(a, R * 0.8)), apex, head(Geo.polar(b, R * 0.8))])
                if isFar { f.faint.append(ear) } else { f.solid.append(ear) }
            }
        case let .floppy(length, width):
            let root = head(Geo.polar(1.95, R * 0.72))
            let flap = asleep ? 0 : 0.45 * sin(tau * t + 0.5)
            let angle = asleep ? CGFloat.pi + 1.3 : CGFloat.pi - 0.15 + flap + headAngle
            f.solid.append(Geo.capsule(root, width * 0.6, root + Geo.polar(angle, length), width * 1.1))
        case let .long(length, width):
            for (offset, isFar) in [(CGFloat(-0.3), true), (CGFloat(0), false)] {
                let root = head(Geo.polar(1.95 + offset, R * 0.7))
                let bounce = asleep ? 0.9 : 0.25 * sin(tau * t - 0.6 + offset)
                let angle = headAngle + 1.95 + offset * 0.5 + bounce
                let ear = Geo.capsule(root, width * 0.65, root + Geo.polar(angle, length), width)
                if isFar { f.faint.append(ear) } else { f.solid.append(ear) }
            }
        case let .round(radius):
            f.faint.append(Geo.circle(head(Geo.polar(1.45, R * 0.95)), radius * 0.9))
            f.solid.append(Geo.circle(head(Geo.polar(1.95, R * 0.95)), radius))
        case .none:
            break
        }

        f.solid.append(Geo.capsule(neckBase, s.neckWidth, headC, s.neckWidth * 0.85))
        f.solid.append(Geo.circle(headC, R))
        let snoutDir = headAngle + s.snoutAngle
        let snoutEnd = headC + Geo.polar(snoutDir, R * 0.55 + s.snoutLength)
        f.solid.append(Geo.capsule(headC + Geo.polar(snoutDir, R * 0.3), R * 0.7, snoutEnd, s.snoutRadius))

        if s.mane {
            let perp = neckDir + .pi / 2
            let a = neckBase + Geo.polar(perp, s.neckWidth * 0.75) + Geo.polar(neckDir, -0.6)
            let b = headC + Geo.polar(perp, R * 0.6) + Geo.polar(neckDir, -0.6)
            let wave = asleep ? 0 : 0.25 * sin(tau * t)
            f.solid += Geo.tube([a, (a + b) * 0.5 + Geo.polar(perp + 0.6 + wave, 0.5), b], [0.7, 0.75, 0.55])
        }

        // Eye: a round cut-out, or a sleepy slit.
        let eye = head(CGPoint(x: R * 0.38, y: R * 0.22))
        if asleep {
            f.holes.append(Geo.stroke([eye + CGPoint(x: -0.5, y: 0.08), eye + CGPoint(x: 0, y: -0.12), eye + CGPoint(x: 0.5, y: 0.08)], width: 0.26))
        } else {
            f.holes.append(Geo.circle(eye, s.eyeRadius))
        }
    }

    private static func addTail(to f: inout SpriteFrame, _ s: Species, base: CGPoint, pitch: CGFloat, t: CGFloat, asleep: Bool) {
        let steps = 10
        func radii(_ profile: (CGFloat) -> CGFloat) -> [CGFloat] {
            (0...steps).map { profile(CGFloat($0) / CGFloat(steps)) }
        }
        switch s.tail {
        case let .whip(length, width, lift, curl):
            let pts = Geo.walk(from: base, length: length, steps: steps) { u in
                if asleep { return .pi + 0.15 - curl * 1.2 * pow(u, 2) }
                return .pi - lift - curl * u + pitch + 0.35 * sin(tau * t - u * 3)
            }
            f.solid += Geo.tube(pts, radii { width * (1 - 0.4 * $0) })
        case let .wag(length, width, angle):
            let pts = Geo.walk(from: base, length: length, steps: steps) { u in
                if asleep { return .pi + 0.2 + 0.2 * u }
                return angle + 0.3 * u + pitch + 0.4 * sin(tau * t * 2 - u)
            }
            f.solid += Geo.tube(pts, radii { width * (1 - 0.45 * $0) })
        case let .bushy(length, width, lift):
            let pts = Geo.walk(from: base, length: length, steps: steps) { u in
                if asleep { return .pi + 0.1 - 0.9 * pow(u, 2) }
                return .pi - lift + 0.35 * u + pitch + 0.18 * sin(tau * t - u * 2.5)
            }
            f.solid += Geo.tube(pts, radii { width * (0.45 + 0.85 * sin(.pi * min(1, $0 * 1.08))) + 0.15 })
        case let .pom(radius):
            f.solid.append(Geo.circle(base + CGPoint(x: -radius * 0.2, y: radius * 0.35), radius))
        case let .flowing(length, width):
            let pts = Geo.walk(from: base, length: length, steps: steps) { u in
                if asleep { return .pi + 0.05 - 0.25 * u }
                return .pi - 0.15 + 0.85 * u + pitch + 0.2 * sin(tau * t - u * 3)
            }
            f.solid += Geo.tube(pts, radii { width * (0.7 + 0.5 * sin(.pi * $0)) * (1 - 0.5 * $0) })
        case .none:
            break
        }
    }
}
