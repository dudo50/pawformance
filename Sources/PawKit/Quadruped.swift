import CoreGraphics

/// Turns a four-legged `Pose` into one silhouette, from the species' `Look`.
extension RunnerRenderer {

    static func build(_ s: Species, _ p: Pose) -> SpriteFrame {
        let look = s.look
        let L0 = look.length, L = p.length

        // Torso: stretched between the joints and arched along the back, then pitched.
        let torso = look.torso.enumerated().map { i, q -> CGPoint in
            var x = q.x
            if q.x > L0 { x += L - L0 } else if q.x > 0 { x *= L / L0 }
            let u = max(0, min(1, q.x / L0))
            let top = i == 0 || i >= look.withersAt
            return CGPoint(x: x, y: q.y + p.arch * sin(.pi * u) * (top ? 1 : 0.55)).rotated(p.pitch)
        }
        let shoulder = Geo.polar(p.pitch, L)

        let bones = boneLengths(s)
        func leg(_ l: LegPose, front: Bool) -> Leg {
            let a = jointAngles(l, front: front), len = front ? bones.front : bones.hind
            var pts = [front ? shoulder : .zero]
            for i in 0..<3 { pts.append(pts[i] + Geo.down(a[i], len[i])) }
            return Leg(p: pts, toe: a[3], front: front)
        }
        let legs = (farFront: leg(p.frontFar, front: true), farHind: leg(p.hindFar, front: false),
                    nearFront: leg(p.frontNear, front: true), nearHind: leg(p.hindNear, front: false))

        // Legs hang from the body outline: the front of the forearm from the forechest and its
        // back from the girth; the thigh from the flank in front and the buttock behind (the
        // hamstrings), so chest and haunch flow into the legs as one line.
        let a = look.anchors
        let frontAnchors = (front: torso[a.chest], back: torso[a.girth])
        let hindAnchors = (front: torso[a.flank], back: torso[a.buttock])

        var f = SpriteFrame()
        f.faint += legSkin(legs.farFront, look.front, anchors: frontAnchors)
            + legSkin(legs.farHind, look.hind, anchors: hindAnchors)

        // Tail first, so the rump covers its root. Asleep, it lies along the ground.
        if let tail = look.tail, !p.tailTucked {
            let floor: CGFloat? = p.asleep
                ? ([legs.farFront, legs.farHind, legs.nearFront, legs.nearHind].flatMap { $0.p }.map(\.y) + torso.map(\.y)).min()
                : nil
            f.solid += tailShapes(tail, root: torso[0], pitch: p.pitch, phase: p.tailT,
                                  running: p.tailRun, droop: p.tailDroop, curl: p.tailCurl, floor: floor)
        }

        // Neck and head: the crest and throat lines run from the withers and the chest to the
        // poll and the throatlatch of the head, so body, neck and head are one outline.
        let throatBase = torso[look.throatAt], withers = torso[look.withersAt]
        let neckBase = (throatBase + withers) * 0.5
        let atlas = neckBase + Geo.polar(p.neckDir, look.neckLength)
        let headRot = look.headAngle + p.headAngle
        func H(_ q: CGPoint) -> CGPoint { atlas + q.rotated(headRot) }
        let head = look.head.map(H)
        var outline = Array(torso[0...look.throatAt])
        outline += bow(from: throatBase, to: head[0], by: look.throat)
        outline += head
        outline += bow(from: head[head.count - 1], to: withers, by: look.crest)
        outline += torso[look.withersAt...]
        f.solid.append(Geo.smoothClosed(outline))

        if look.mane > 0 {
            // A band of mane along the crest, lifting a little in the wind.
            let crest = [head[head.count - 1]] + bow(from: head[head.count - 1], to: withers, by: look.crest) + [withers]
            let wave = p.asleep ? 0 : 0.12 * sin(tau * p.tailT)
            let n = crest.count
            let band = crest.enumerated().map { i, q -> CGPoint in
                let a = crest[max(0, i - 1)], b = crest[min(n - 1, i + 1)]
                let d = Geo.unit(b - a)
                return q + CGPoint(x: d.y, y: -d.x) * (look.mane * (0.5 + wave * CGFloat(i) / CGFloat(n)))
            }
            f.solid += Geo.tube(band, band.indices.map { look.mane * (0.55 + 0.25 * sin(.pi * CGFloat($0) / CGFloat(n - 1))) })
        }

        f.solid += legSkin(legs.nearFront, look.front, anchors: frontAnchors)
            + legSkin(legs.nearHind, look.hind, anchors: hindAnchors)
        addFace(to: &f, look, p, H: H, headRot: headRot)
        f.anchor = H(CGPoint(x: 0, y: look.head.map(\.y).max() ?? 1))

        // Stand on the ground the legs were solved against, or rest the lowest point on it.
        let lowest = f.bounds.minY
        var out = f.transformed(CGAffineTransform(translationX: 0, y: p.groundY.map { -$0 } ?? (-lowest + p.lift)))
        if out.bounds.minY < 0 { out = out.transformed(CGAffineTransform(translationX: 0, y: -out.bounds.minY)) }
        if p.squashX != 1 {
            let cx = out.bounds.midX
            out = out.transformed(CGAffineTransform(translationX: cx, y: 0).scaledBy(x: p.squashX, y: 1).translatedBy(x: -cx, y: 0))
        }
        if s.wheelRadius > 0 { out = inWheel(out, s, angle: p.wheelAngle, spin: p.spin) }
        return out
    }

    /// Points along a gentle curve from `a` to `b` (both excluded), bowing `by` units outwards
    /// (to the right of the direction of travel, which is outside for a counter-clockwise outline).
    static func bow(from a: CGPoint, to b: CGPoint, by amount: CGFloat) -> [CGPoint] {
        let d = b - a, n = Geo.unit(CGPoint(x: d.y, y: -d.x))
        let c = (a + b) * 0.5 + n * (amount * 2)
        // Spelled out step by step: older compilers time out type-checking it as one expression.
        return [CGFloat(0.25), 0.5, 0.75].map { (u: CGFloat) -> CGPoint in
            let wa: CGFloat = (1 - u) * (1 - u), wc: CGFloat = 2 * u * (1 - u), wb: CGFloat = u * u
            let pa: CGPoint = a * wa, pc: CGPoint = c * wc, pb: CGPoint = b * wb
            return pa + pc + pb
        }
    }

    // MARK: Face

    private static func addFace(to f: inout SpriteFrame, _ look: Look, _ p: Pose, H: (CGPoint) -> CGPoint, headRot: CGFloat) {
        if let ear = look.ear {
            // Ears go into the silhouette; the far one sits behind, turned a little further back.
            let swing = p.asleep ? 0.25 : ear.bounce * sin(tau * p.earT + 2)
            for isFar in [true, false] {
                let off = isFar ? ear.far : .zero
                let turn = swing + (isFar ? ear.farTurn : 0) + p.earsBack
                let base = (ear.back + ear.front) * 0.5 + off
                func E(_ q: CGPoint) -> CGPoint { H(base + (q + off - base).rotated(turn)) }
                let shape = Geo.leaf(E(ear.back), E(ear.tip), E(ear.front), bulge: ear.bulge, tip: ear.round)
                if isFar { f.faint.append(shape) } else { f.solid.append(shape) }
            }
        }
        if p.cheeksBoost > 0 {
            f.solid.append(Geo.circle(H(CGPoint(x: look.mouth.x * 0.45, y: look.mouth.y * 0.9)),
                                      look.eyeSize * (2.2 + 1.6 * p.cheeksBoost)))
        }
        if p.tongue {
            // Panting: the tongue lolls out of the side of the mouth and flaps.
            let mouth = H(look.mouth)
            let dir = headRot - 1.6 + 0.25 * sin(tau * p.tailT * 2)
            f.solid.append(Geo.capsule(mouth, look.eyeSize * 0.8, mouth + Geo.polar(dir, look.eyeSize * 1.7), look.eyeSize * 1.0))
        }
        if p.howl > 0 {
            // Sound waves rolling off the muzzle, one after another.
            let nose = H(look.nose)
            for i in 0..<2 {
                let phase = (p.tailT * 3 + CGFloat(i) * 0.5).truncatingRemainder(dividingBy: 1)
                let r = look.eyeSize * (3 + 7 * phase)
                let arc = (0...6).map { j in nose + Geo.polar(headRot - 0.55 + 1.1 * CGFloat(j) / 6, r) }
                f.accents.append(Geo.stroke(arc, width: look.eyeSize * 1.5 * p.howl * (1 - 0.5 * phase)))
            }
        }
        // Eye: an almond cut-out, or a sleepy slit.
        let eye = H(look.eye), r = look.eyeSize
        if p.asleep {
            let a = Geo.polar(headRot, r * 1.1), b = Geo.polar(headRot - .pi / 2, r * 0.35)
            f.holes.append(Geo.stroke([eye - a, eye + b * 0.6, eye + a], width: r * 0.55))
        } else {
            f.holes.append(Geo.ellipse(eye, rx: r, ry: r * look.eyeAspect, angle: headRot + look.eyeSlant))
        }
    }

    // MARK: Legs

    /// A leg as one clean tapering shape along its bones, plus a paw or hoof. With `anchors`, the
    /// front and back edges start from those points on the body outline instead of at the joint.
    static func legSkin(_ l: Leg, _ limb: Look.Limb, anchors: (front: CGPoint, back: CGPoint)? = nil) -> [CGPath] {
        let p = l.p, w = limb.widths
        func mid(_ a: CGPoint, _ b: CGPoint) -> CGPoint { (a + b) * 0.5 }
        let buried = p[0] + Geo.unit(p[0] - p[1]) * (w[0].0 * 0.9)
        let spine: [(CGPoint, (CGFloat, CGFloat))] = [
            (buried, w[0]), (p[0], w[0]), (mid(p[0], p[1]), w[1]), (p[1], w[2]),
            (mid(p[1], p[2]), w[3]), (p[2], w[4]), (mid(p[2], p[3]), w[5]), (p[3], w[6]),
        ]
        var front: [CGPoint] = [], back: [CGPoint] = []
        var shapes: [CGPath] = []
        for i in spine.indices {
            let d = Geo.unit(spine[min(spine.count - 1, i + 1)].0 - spine[max(0, i - 1)].0)
            let n = CGPoint(x: -d.y, y: d.x) // forward, for a leg pointing down
            front.append(spine[i].0 + n * spine[i].1.0)
            back.append(spine[i].0 - n * spine[i].1.1)
        }
        if let anchors {
            // Replace the buried top with the body's own points; keep the root inside the body.
            front = [anchors.front] + front.dropFirst(2)
            back = [anchors.back] + back.dropFirst(2)
            var shape = [spine[1].0] + front + back.reversed()
            shape.append(spine[1].0)
            shapes = []
            shapes.append(Geo.smoothClosed(Array(shape.dropLast()), tension: 0.9))
        } else {
            shapes = [Geo.smoothClosed(front + back.reversed(), tension: 0.9)]
        }

        let toe = Geo.down(l.toe, 1), up = CGPoint(x: -toe.y, y: toe.x)
        switch limb.foot {
        case let .paw(length, height):
            shapes.append(Geo.ellipse(p[3] + toe * (length * 0.55) + up * (height * 0.1), rx: length, ry: height, angle: l.toe - .pi / 2))
        case let .hoof(k):
            // Fetlock, a sloping pastern, then the hoof: its front wall parallel to the pastern,
            // flaring to a flat sole. Standing, the pastern slopes ~0.55 rad forward.
            let B = w[6].0
            let pastern = l.toe - (.pi / 2 - 0.55)
            let coronet = p[3] + Geo.down(pastern, k * 0.8)
            shapes.append(Geo.circle(p[3], B * 1.08))
            shapes.append(Geo.capsule(p[3], B * 0.92, coronet, B * 0.78))
            let rot = pastern - 0.55
            func hoof(_ x: CGFloat, _ y: CGFloat) -> CGPoint { coronet + CGPoint(x: x * k, y: y * k).rotated(rot) }
            shapes.append(Geo.smoothClosed([hoof(-0.36, 0.1), hoof(0.3, 0.06), hoof(0.62, -0.62), hoof(0.58, -0.72), hoof(-0.4, -0.66)], tension: 0.35))
        }
        return shapes
    }

    // MARK: Tail

    static func tailShapes(_ t: Look.Tail, root: CGPoint, pitch: CGFloat, phase: CGFloat, running: CGFloat,
                           droop: CGFloat? = nil, curl: CGFloat? = nil, floor: CGFloat? = nil) -> [CGPath] {
        let steps = 16
        let d = droop ?? (t.droop - t.lift * running), c = curl ?? t.curl
        let pts = Geo.walk(from: root, length: t.length, steps: steps) { u in
            pitch + .pi + d - c * u + t.wave * running * sin(tau * phase - u * 2.8) * (0.3 + u)
        }
        let w = t.widths
        let radii = (0...steps).map { i -> CGFloat in
            let x = CGFloat(i) / CGFloat(steps) * CGFloat(w.count - 1)
            let k = min(w.count - 2, Int(x)), f = x - CGFloat(k)
            return w[k] + (w[k + 1] - w[k]) * f
        }
        guard let floor else { return Geo.tube(pts, radii) }
        // Resting on the ground: no part of the tail goes below it.
        return Geo.tube(zip(pts, radii).map { CGPoint(x: $0.x, y: max($0.y, floor + $1)) }, radii)
    }

    // MARK: Naps

    /// Lying down: front legs stretched out on the ground, hind legs folded under, breathing slowly.
    static func lying(_ s: Species, _ t: CGFloat) -> Pose {
        let look = s.look
        var p = Pose(length: look.length, neckDir: look.neckAngle - 0.3)
        let breath = sin(tau * t)
        p.asleep = true
        p.arch = look.arch * (0.25 + 0.04 * breath)
        p.length = look.length * (0.97 + 0.008 * breath)
        p.frontNear = LegPose(joints: [-1.05, 1.48, 1.57, 1.57])
        p.frontFar = LegPose(joints: [-0.95, 1.5, 1.57, 1.57])
        p.hindNear = LegPose(joints: [1.3, -1.45, 1.57, 1.57])
        p.hindFar = LegPose(joints: [1.2, -1.4, 1.57, 1.57])
        p.headAngle = -0.12
        p.tailT = t
        p.tailDroop = 1.35
        p.tailCurl = 0.2
        switch s.napStyle {
        case .loaf:
            // Front paws tucked under the chest, head up.
            p.frontNear = LegPose(joints: [-1.2, 1.9, 1.7, 1.57]); p.frontFar = p.frontNear
            p.neckDir = look.neckAngle - 0.1
        case .tailWrap:
            p.frontNear = LegPose(joints: [-1.2, 1.9, 1.7, 1.57]); p.frontFar = p.frontNear
            p.neckDir = look.neckAngle - 0.15
            // Down off the rump and forward along the ground beside the paws, the tip curling up.
            p.tailDroop = 1.45; p.tailCurl = -1.85 - 0.25 * pow(max(0, sin(tau * t)), 3)
        case .chinDown:
            p.neckDir = look.neckAngle - 0.85
            p.headAngle = 0.05
            p.tailDroop = 1.2; p.tailCurl = 0.9
        case .sploot:
            p.hindNear = LegPose(joints: [-1.35, -1.55, -1.57, -1.57])
            p.hindFar = LegPose(joints: [-1.25, -1.5, -1.57, -1.57])
            p.neckDir = look.neckAngle - 0.7
            p.headAngle = 0.05
        case .curl:
            // Curled up: back rounded, head down by the front paws, the tail swept round over them.
            p.arch = look.arch * 1.6
            p.length = look.length * 0.85
            p.neckDir = look.neckAngle - 1.1
            p.headAngle = -0.25
            p.tailDroop = 1.5; p.tailCurl = -2.3
        case .standing, .ball:
            break
        }
        return p
    }
}
