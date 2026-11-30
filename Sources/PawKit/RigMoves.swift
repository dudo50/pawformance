import CoreGraphics
import Foundation

/// Tricks and naps on the rig.
///
/// The four-legged tricks keep their choreography: the pose renderer's key-framed `Pose`s (body
/// pitch about the hip, lift, arch, each leg's swing and fold, neck and head) are drawn with the
/// rig's bodies instead. The penguin, T. rex and swallow have their own moves.
extension Rig {
    typealias R = RunnerRenderer

    // MARK: Tricks

    /// Frames of each of the species' frame-based tricks (zoomies are a speed burst, no frames),
    /// all at one scale: the run's, shrunk just enough for the biggest trick to fit the canvas.
    public static func tricks(_ s: Species, count: Int) -> [Species.Trick: [SpriteFrame]] {
        guard let sp = specs[s.id], count > 0 else { return [:] }
        var built: [Species.Trick: [Built]] = [:]
        for kind in s.tricks {
            let frames = (0..<count).compactMap { trickBuilt(s, sp, kind, CGFloat($0) / CGFloat(count)) }
            if frames.count == count { built[kind] = frames }
        }
        guard !built.isEmpty else { return [:] }
        let run = Fit(sp)
        var lo = CGPoint(x: CGFloat.infinity, y: CGFloat.infinity), hi = CGPoint(x: -CGFloat.infinity, y: -CGFloat.infinity)
        for o in built.values.joined() {
            o.scene.forEachPoint { x, y in
                lo = CGPoint(x: min(lo.x, x), y: min(lo.y, y + o.dy)); hi = CGPoint(x: max(hi.x, x), y: max(hi.y, y + o.dy))
            }
        }
        let canvas = RunnerSprite.canvas, ground: CGFloat = 0.35, margin: CGFloat = 0.3
        let below = max(0, hi.y)
        let k = min(1, (canvas.width - 2 * margin) / ((hi.x - lo.x) * run.s), (canvas.height - ground - margin) / ((below - lo.y) * run.s))
        let sc = run.s * k
        // Stay where the runner was (the body's centre doesn't move), sliding only to stay inside.
        let tx = min(max(run.tx, margin - lo.x * sc), canvas.width - margin - hi.x * sc)
        let fit = Fit(s: sc, tx: tx, ty: ground + below * sc, height: (below - lo.y) * sc)
        return built.mapValues { frames in
            frames.enumerated().map { fit.frame($0.element, ph: CGFloat($0.offset) / CGFloat(count), lines: false) }
        }
    }

    static func trickBuilt(_ s: Species, _ sp: Spec, _ kind: Species.Trick, _ t: CGFloat) -> Built? {
        let r = R.ease(R.seg(t, 0, 0.18)) * (1 - R.ease(R.seg(t, 0.82, 1)))
        switch kind {
        case .zoomies:
            return nil

        case .spin:
            // Turning round in circles: running on the spot while the body turns edge-on and back.
            let b = build(sp, (t * 4).truncatingRemainder(dividingBy: 1), 0.75)
            let k = cos(tau * 2 * R.ease(R.seg(t, 0.05, 0.95))), cx = b.scene.midX
            b.scene.mapPoints { V(cx + ($0.x - cx) * k, $0.y, $0.c) }
            return b

        case .loop:
            // Running so hard the hamster is carried all the way round the wheel.
            guard let w = sp.wheel else { return nil }
            var bare = sp
            bare.wheel = nil
            let b = quad(bare, (t * 5).truncatingRemainder(dividingBy: 1), 0.8)
            let floor = -b.dy, c = V(w.x, floor - w.r), a = tau * R.ease(t)
            b.scene.mapPoints { ($0 - c).rot(a) + c }
            wheel(b.scene, w, t * 2.5 * CGFloat(w.spokes), floor)
            return b

        case .toboggan:
            // Flops onto its belly and slides, paddling with the flippers, spraying snow, then pops up.
            var x = PX()
            x.belly = r
            // Lying down, the flippers paddle back along the sides.
            x.flipper = 0.3 + r * (-0.45 + 0.35 * sin(tau * t * 5))
            let b = penguin((t * 5).truncatingRemainder(dividingBy: 1), 0.8 * r, x)
            if r > 0.6 {
                var lo = CGFloat.infinity
                b.scene.forEachPoint { px, _ in lo = min(lo, px) }
                let ground = b.scene.lowest
                for (i, h) in [CGFloat(1.5), 4.5, 7.5].enumerated() {
                    let len = 4 + CGFloat((Int(t * 20) + i) % 3) * 1.5
                    b.scene.stroke([V(lo - 1.5 - len, ground - h), V(lo - 1.5, ground - h)], 1.2)
                }
            }
            return b

        case .flap:
            // Stands tall, beak up, flapping its flippers with little hops.
            var x = PX()
            x.flipper = 0.3 + r * (1.05 + 0.95 * sin(tau * t * 7))
            x.hop = 2.5 * r * abs(sin(tau * t * 3.5))
            x.beakDown = -0.35 * r
            return penguin(0, 0, x)

        case .roar:
            // Rears back, throws its head up, jaws wide, and roars.
            var x = BX()
            x.still = true
            x.pitchUp = 0.14 * r; x.neckUp = 0.42 * r
            x.headUp = 0.38 * r + 0.05 * sin(tau * t * 8) * r
            x.jaw = 0.05 + 0.5 * r; x.arms = 0.35 * r; x.waveT = t
            x.roar = R.ease(R.seg(t, 0.22, 0.32)) * (1 - R.ease(R.seg(t, 0.7, 0.8)))
            return biped(sp, t, 0.6, x)

        case .barrelRoll:
            var x = BrX()
            x.roll = -tau * R.ease(R.seg(t, 0.05, 0.95))
            return bird((t * 3).truncatingRemainder(dividingBy: 1), 1, x)

        case .swoop:
            // Climb, fold the wings and dive, then pull out flapping hard.
            var x = BrX(), ph = (t * 4).truncatingRemainder(dividingBy: 1)
            if t < 0.15 {
                let e = R.ease(t / 0.15)
                x.pitch = -0.3 * e; x.y = -4 * e
            } else if t < 0.5 {
                let u = R.seg(t, 0.15, 0.5)
                x.folded = true
                x.pitch = -0.3 + 1.05 * R.ease(min(1, u * 1.5)); x.y = -4 + 16 * R.ease(u)
            } else {
                let u = R.seg(t, 0.5, 1)
                ph = (t * 7).truncatingRemainder(dividingBy: 1)
                x.pitch = 0.75 * (1 - R.ease(min(1, u * 2))) - 0.45 * sin(.pi * u)
                x.y = 12 * (1 - R.ease(u))
            }
            return bird(ph, 1, x)

        default:
            guard sp.plan == .quad else { return nil }
            let p: R.Pose
            switch kind {
            case .playBow: p = R.playBow(s, t)
            case .pounce: p = R.pounce(s, t)
            case .binky: p = R.binky(s, t)
            case .rear: p = R.rear(s, t)
            case .stretch: p = R.stretch(s, t)
            case .leap: p = R.leap(s, t)
            case .buck: p = R.buck(s, t)
            case .periscope: p = R.periscope(s, t)
            case .howl: p = R.howl(s, t)
            case .cheeks: p = R.cheeks(s, t)
            default: return nil
            }
            return posed(s, sp, p)
        }
    }

    // MARK: Poses from the pose renderer

    /// Draws one of the pose renderer's key-framed poses with the rig's body for `s`.
    static func posed(_ s: Species, _ sp: Spec, _ p: R.Pose) -> Built {
        let sc = Scene()
        // The pose renderer's units, and its body length, relative to the rig's.
        let unit = (sp.S.x - sp.H.x) / max(0.1, s.look.length)
        let stretch = p.length / max(0.1, s.look.length)
        let flex = p.arch * unit / sp.span, pitch = -p.pitch, span = sp.span
        let bend: (V) -> V = { q in V(q.x * stretch, q.y, q.c).rot(flex * clamp(q.x / span, -1, 1)) }
        let hip = bend(sp.H)
        // The body pitches about the hip, as in the pose renderer.
        let T: (V) -> V = { q in (bend(q) - hip).rot(pitch) + hip }

        var paws: [CGFloat] = []
        func leg(_ base: V, _ l: R.LegPose, front: Bool, _ layer: Layer, _ k: CGFloat) {
            var ang = R.jointAngles(l, front: front)
            if sp.hoof { ang[3] = ang[2] + 0.45 }
            let lens = front ? sp.fl : sp.hl, rad = front ? sp.fr : sp.hr
            var pts = [base], q = base
            for i in 0..<4 { q = V(q.x + sin(ang[i]) * lens[i], q.y + cos(ang[i]) * lens[i]); pts.append(q) }
            for i in 0..<4 { sc.cap(pts[i], pts[i + 1], rad[i] * k, rad[i + 1] * k, layer) }
            paws.append(max(pts[3].y + rad[3] * k, pts[4].y + rad[4] * k))
        }
        leg(T(sp.S + sp.farOff), p.frontFar, front: true, .far, 0.9)
        leg(T(sp.H + sp.farOff), p.hindFar, front: false, .far, 0.9)
        leg(T(sp.S), p.frontNear, front: true, .near, 1)
        leg(T(sp.H), p.hindNear, front: false, .near, 1)
        sc.spline(sp.torso.map(T))
        if let tl = sp.tail {
            sc.spline(tailPts(tl, p.tailT, 0.6).map(T))
            for st in tl.strands { sc.spline(tailPts(st, p.tailT, 0.6).map(T)) }
        }

        // Neck direction and head angle are absolute in the pose renderer: swing the head round
        // the base of the neck by the change in neck direction.
        let neckBase = mid(sp.neck.a, sp.neck.b)
        let at = T(neckBase) + (sp.head.at - neckBase).rot(-(p.neckDir - s.look.neckAngle))
        let hAng = sp.head.ang - p.headAngle
        let nh = neckHead(sc, sp, T, hAng, p.earT, 0.6, 1, at: at, asleep: p.asleep)
        if let w = sp.mane { mane(sc, w, nh, p.tailT, 0.5) }
        sp.deco?(sc, T, nh.HW)
        if p.tongue, let m = sp.head.mouth {
            // Panting: the tongue lolls out of the side of the mouth and flaps.
            let a = nh.HW(m), dir = hAng + 1.3 + 0.25 * sin(tau * p.tailT * 2)
            sc.cap(a, a + V(cos(dir), sin(dir)) * 4.5, 1.3, 1.7)
        }
        if p.cheeksBoost > 0, let c = sp.head.cheek {
            sc.spline(circlePts(nh.HW(c), 3.2 * (1 + 0.55 * p.cheeksBoost), 14))
        }
        if p.howl > 0, let nose = sp.head.pts.max(by: { $0.x < $1.x }) {
            waves(sc, from: nh.HW(nose), dir: hAng, t: p.tailT, strength: p.howl, size: 7)
        }

        if p.squashX != 1 {
            let cx = sc.midX
            sc.mapPoints { V(cx + ($0.x - cx) * p.squashX, $0.y, $0.c) }
        }
        if let w = sp.wheel {
            let floor = paws.max() ?? 0
            wheel(sc, w, -p.wheelAngle * CGFloat(w.spokes) / tau, floor)
            return Built(scene: sc, dy: -floor - p.lift * unit)
        }
        // Rest the lowest point on the ground, then lift (a leap, a pounce).
        return Built(scene: sc, dy: -sc.lowest - p.lift * unit)
    }

    // MARK: Naps

    /// One breath of the species' nap.
    static func napBuilt(_ s: Species, _ sp: Spec, _ ph: CGFloat) -> Built {
        if let pose = napPoses[s.id] { return nap(sp, pose, ph) }
        let breath = sin(tau * ph)
        switch sp.plan {
        case .penguin:
            // Asleep on its feet, beak tucked down onto the chest.
            var x = PX()
            x.flipper = 0.22; x.beakDown = 0.55; x.asleep = true; x.breath = breath
            return penguin(0, 0, x)
        case .bird:
            // Settled on the ground: fluffed up, wings folded, tail raised off the ground.
            var x = BrX()
            x.pitch = -0.08; x.folded = true; x.asleep = true; x.puff = 1.12 + 0.03 * breath; x.tailLift = 0.42
            let b = bird(0, 1, x)
            return Built(scene: b.scene, dy: -b.scene.lowest)
        case .biped:
            return dinoNap(sp, ph)
        case .quad:
            // Dozing on its feet (a horse): head low, a hind hoof cocked, tail swishing slowly.
            var p = R.stand(s)
            p.length = s.look.length * (1 + 0.012 * breath)
            p.neckDir = s.look.neckAngle - 0.75
            p.headAngle = -0.3
            p.hindFar = R.LegPose(theta: 0.12, flex: 0.35)
            p.asleep = true
            p.tailT = ph * 0.5
            p.earT = ph
            return posed(s, sp, p)
        }
    }

    /// The T. rex lying down: legs folded under, tail along the ground, chin resting in front.
    static func dinoNap(_ sp: Spec, _ ph: CGFloat) -> Built {
        let sc = Scene(), breath = sin(tau * ph)
        let G = sp.torso.map(\.y).max() ?? 0
        let T: (V) -> V = { p in V(p.x, G + (p.y - G) * (1 + 0.03 * breath), p.c) }
        func leg(_ base: V, _ l: Layer, _ k: CGFloat) {
            let len = sp.ll, r = sp.lr.map { $0 * k }
            let a1 = acos(clamp((G - r[1] - base.y) / len[0], -1, 1))
            let kn = V(base.x + sin(a1) * len[0], min(G - r[1], base.y + len[0]))
            let hk = V(kn.x - len[1] * 0.9, G - r[2]), p = V(hk.x + len[2], G - r[3]), t = V(p.x + len[3], G - r[4])
            sc.cap(base, kn, r[0], r[1], l); sc.cap(kn, hk, r[1], r[2], l); sc.cap(hk, p, r[2], r[3], l); sc.cap(p, t, r[3], r[4], l)
        }
        leg(T(sp.H + sp.farOff), .far, 0.9)
        leg(T(sp.H), .near, 1)
        sc.spline(sp.torso.map(T))
        if var tl = sp.tail {
            tl.amp = 0.05; tl.at = T(tl.at); tl.ang = -0.3; tl.curl = 0.35
            sc.spline(tailPts(tl, ph, 1, floorY: G))
        }
        let hAng = sp.head.ang + 0.12
        let jawBottom = sp.jaw.map { $0.rot(hAng).y }.max() ?? 0
        let nh = neckHead(sc, sp, T, hAng, ph, 0.2, 1, at: V(sp.head.at.x - 3, G - jawBottom), asleep: true)
        sc.spline(sp.jaw.map(nh.HW))
        // Tiny arms folded against the chest.
        let arm = T(sp.arm)
        sc.cap(arm, arm + V(3.5, 2.5), 2.4, 1.6)
        sc.cap(arm + V(3.5, 2.5), arm + V(6.5, 1.5), 1.6, 1.1)
        return Built(scene: sc, dy: -G)
    }
}
