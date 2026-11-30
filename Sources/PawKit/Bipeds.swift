import CoreGraphics

/// Animals that don't run on four legs: a T. rex striding on two, a waddling penguin, and a
/// swallow in flight. Same output as the quadruped rig (vector shapes per frame), different
/// skeletons.
extension RunnerRenderer {
    private static func lerp(_ a: CGFloat, _ b: CGFloat, _ u: CGFloat) -> CGFloat { a + (b - a) * u }

    // MARK: Two legs

    /// A T. rex's striding walk (after trackways: long steps, always a foot down). The feet are
    /// planted and the legs solved from them, like the four-legged runners.
    static let dinoStep = Locomotion.LegCycle(
        duty: 0.56, land: 0.36, lift: -0.36, stance: (0.3, 0.12, -0.5), toeOff: 0.7,
        swing: [
            .init(0.0, 0.0, 0.0, -0.5, 0.7),
            .init(0.3, 0.12, 0.13, -1.05, -0.1),  // heel up, toes trailing
            .init(0.62, 0.8, 0.17, -0.25, 0.7),   // knee forward, foot swinging under the body
            .init(0.86, 1.06, 0.06, 0.3, 1.3),    // reaching
            .init(1.0, 1.0, 0.0, 0.3, .pi / 2),
        ])

    static let dinoRest: [CGFloat] = [0.4, -0.42, 0.2, .pi / 2]

    struct BipedPose {
        var near = LegPose(), far = LegPose()
        var pitch: CGFloat = 0
        var bob: CGFloat = 0
        var neck: CGFloat = 0, head: CGFloat = 0, jaw: CGFloat = 0
        var tailT: CGFloat = 0
        var tailSway: CGFloat = 0
        var arms: CGFloat = 0
        var asleep = false
        var roar: CGFloat = 0
        /// Where the ground is, relative to the hip, when the legs were solved against it.
        var groundY: CGFloat? = nil
        /// Penguin extras.
        var flipper: CGFloat = 0, belly: CGFloat = 0, stepNear: CGFloat = 0, stepFar: CGFloat = 0
        var liftNear: CGFloat = 0, liftFar: CGFloat = 0
    }

    static func bipedRunPose(_ s: Species, t: CGFloat) -> BipedPose {
        var q = BipedPose()
        if s.gait == .waddle {
            // Short quick steps: each foot lifts and swings ahead while the body rocks onto the
            // other; the body bobs once per step and tips forward as it does, flippers out.
            let a = tau * t
            q.stepNear = sin(a); q.stepFar = sin(a + .pi)
            q.liftNear = max(0, cos(a)) * 0.7; q.liftFar = max(0, -cos(a)) * 0.7
            q.pitch = 0.09 * sin(2 * a + 0.4)
            q.bob = 0.4 * abs(sin(a))
            q.flipper = 0.75 + 0.22 * sin(2 * a)
            q.head = -0.05 * sin(2 * a + 1)
            q.tailT = t
            return q
        }
        // Dinosaur: plant the feet, solve the legs, bob twice per stride, and let the tail and
        // head swing against the steps to keep balance.
        let bones = s.look.hind.bones
        let metrics = dinoMetrics(s)
        let rise = 0.3 * cos(2 * tau * (t - 0.28))
        q.pitch = 0.025 * sin(2 * tau * t + 0.8)
        var ground = -metrics.hip * 0.95 - rise
        let feet = [Locomotion.foot(dinoStep, phase: t), Locomotion.foot(dinoStep, phase: t - 0.5)]
        let total = bones.reduce(0, +)
        for (i, foot) in feet.enumerated() {
            let u = (t - CGFloat(i) * 0.5) - floor(t - CGFloat(i) * 0.5)
            guard u < dinoStep.duty else { continue }
            let reachMax = (bones[0] + bones[1]) * 0.985
            let dx = foot.x * total - sin(foot.a) * bones[2]
            guard reachMax > abs(dx) else { continue }
            ground = max(ground, -(reachMax * reachMax - dx * dx).squareRoot() - metrics.clear - cos(foot.a) * bones[2])
        }
        func solve(_ foot: (x: CGFloat, y: CGFloat, a: CGFloat, toe: CGFloat)) -> LegPose {
            let paw = CGPoint(x: foot.x * total, y: ground + metrics.clear + foot.y * total)
            let joint = paw - Geo.down(foot.a, bones[2])
            let (upper, lower) = Locomotion.reach(from: .zero, to: joint, bones[0], bones[1], kneeForward: true)
            return LegPose(joints: [upper, lower, foot.a, foot.toe])
        }
        q.near = solve(feet[0]); q.far = solve(feet[1])
        q.groundY = ground
        q.neck = 0.04 * sin(2 * tau * t + 2.2)
        q.head = -0.05 * sin(2 * tau * t + 0.6)
        q.tailT = t
        q.tailSway = 1
        q.arms = 0.15 * sin(2 * tau * t)
        return q
    }

    /// Standing hip height and how far the sole sits below the end of the leg's last bone.
    static func dinoMetrics(_ s: Species) -> (hip: CGFloat, clear: CGFloat) {
        let bones = s.look.hind.bones
        var pts = [CGPoint.zero]
        for i in 0..<3 { pts.append(pts[i] + Geo.down(dinoRest[i], bones[i])) }
        let low = legSkin(Leg(p: pts, toe: dinoRest[3], front: false), s.look.hind).map { $0.boundingBoxOfPath.minY }.min() ?? pts[3].y
        return (-low, pts[3].y - low)
    }

    static func bipedStand(_ s: Species) -> BipedPose {
        var q = BipedPose()
        q.near = LegPose(joints: dinoRest.enumerated().map { $0.offset == 0 ? $0.element + 0.14 : $0.element })
        q.far = LegPose(joints: dinoRest)
        if s.gait == .waddle { q.flipper = 0.15 }
        return q
    }

    static func biped(_ s: Species, _ q: BipedPose, t: CGFloat) -> SpriteFrame {
        s.gait == .waddle ? penguin(s, q, t: t) : dino(s, q, t: t)
    }

    /// T. rex, drawn from skeletal reconstructions: a deep body balanced over the hips by a long
    /// tail, a short thick S-shaped neck, a massive head with a hinged jaw, tiny two-fingered arms,
    /// and powerful legs on long, bird-like feet. Hip, tail, back and neck are one outline.
    private static func dino(_ s: Species, _ q: BipedPose, t: CGFloat) -> SpriteFrame {
        var f = SpriteFrame()
        func L(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y).rotated(q.pitch) }
        // The tail sways in a travelling wave, more towards the tip; asleep, it rests on the ground.
        func tail(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            let u = max(0, (-x - 2) / 10)
            let sway = q.asleep ? -0.9 * u * u : q.tailSway * 0.45 * u * sin(tau * q.tailT - u * 2.4)
            return L(x, y + sway)
        }
        let body = [
            tail(-12.4, 0.75), tail(-10.0, 0.42), tail(-7.0, -0.02), tail(-4.0, -0.55), L(-1.9, -1.05), L(-0.4, -1.75),
            L(1.4, -2.3), L(3.0, -2.55), L(4.4, -2.15), L(5.35, -1.15),
        ]
        let back = [L(5.0, 2.15), L(3.0, 2.6), L(0.5, 2.95), tail(-2.0, 2.65), tail(-4.5, 2.05), tail(-7.5, 1.45), tail(-10.0, 1.05)]

        // Head on a short, thick neck.
        let neckBase = (body[body.count - 1] + back[0]) * 0.5
        let atlas = neckBase + Geo.polar(q.pitch + 0.42 + q.neck, 2.5)
        let ha = q.pitch + q.head - 0.1
        func H(_ x: CGFloat, _ y: CGFloat) -> CGPoint { atlas + CGPoint(x: x, y: y).rotated(ha) }
        let hinge = H(0.2, -0.5)
        func J(_ x: CGFloat, _ y: CGFloat) -> CGPoint { hinge + (H(x, y) - hinge).rotated(-q.jaw) }

        let bones = s.look.hind.bones
        func leg(_ l: LegPose) -> Leg {
            let a = jointAngles(l, front: false)
            var pts = [CGPoint.zero]
            for i in 0..<3 { pts.append(pts[i] + Geo.down(a[i], bones[i])) }
            return Leg(p: pts, toe: a[3], front: false)
        }
        let anchors = (front: body[6], back: body[4])
        f.faint += legSkin(leg(q.far), s.look.hind, anchors: anchors)
        // Far arm, tucked behind.
        let shoulder = L(4.3, -1.3)
        func arm(_ off: CGPoint, _ swing: CGFloat) -> [CGPath] {
            let sh = shoulder + off
            let elbow = sh + Geo.down(0.55 + swing, 1.05)
            let wrist = elbow + Geo.down(1.35 + swing, 0.85)
            return [Geo.capsule(sh, 0.42, elbow, 0.28), Geo.capsule(elbow, 0.28, wrist, 0.2),
                    Geo.stroke([wrist, wrist + Geo.down(2.2 + swing, 0.38)], width: 0.16)]
        }
        f.faint += arm(CGPoint(x: 0.35, y: 0.12), -q.arms)

        // Body: tail tip, along the underside, up the throat to the jaw, the head, back down the
        // nape to the shoulders and along the back to the tail.
        var outline = body
        outline += bow(from: body[body.count - 1], to: J(-0.2, -1.35), by: -0.2)
        outline += [J(-0.2, -1.35), H(-0.5, 0.85)]
        outline += bow(from: H(-0.5, 0.85), to: back[0], by: 0.25)
        outline += back
        f.solid.append(Geo.smoothClosed(outline, tension: 0.95))

        // Skull with the upper jaw, then the lower jaw on its hinge.
        let skull: [(CGFloat, CGFloat)] = [(-0.6, -0.2), (-0.55, 0.75), (0.4, 1.28), (1.45, 1.18), (2.4, 0.88), (3.4, 0.62),
                                           (4.1, 0.42), (4.5, 0.12), (4.45, -0.35), (3.4, -0.55), (2.0, -0.6), (0.6, -0.55)]
        f.solid.append(Geo.smoothClosed(skull.map { H($0.0, $0.1) }, tension: 0.9))
        let jaw: [(CGFloat, CGFloat)] = [(-0.35, -0.4), (0.6, -0.62), (2.2, -0.66), (3.5, -0.62), (4.2, -0.6), (4.15, -0.86),
                                         (3.4, -1.06), (2.0, -1.26), (0.8, -1.5), (-0.15, -1.3)]
        f.solid.append(Geo.smoothClosed(jaw.map { J($0.0, $0.1) }, tension: 0.9))
        if q.jaw > 0.12 {
            // Teeth along the open jaws.
            for k in 0..<6 {
                let x = 0.9 + CGFloat(k) * 0.55
                let top = H(x, -0.58)
                f.solid.append(Geo.leaf(top + Geo.polar(ha, 0.15), top + Geo.polar(ha - .pi / 2, 0.42), top - Geo.polar(ha, 0.15), bulge: 0, tip: 0.1))
            }
        }
        let eye = H(1.15, 0.62)
        if q.asleep {
            f.holes.append(Geo.stroke([eye + Geo.polar(ha, -0.35), eye + Geo.polar(ha - .pi / 2, 0.08), eye + Geo.polar(ha, 0.35)], width: 0.2))
        } else {
            f.holes.append(Geo.ellipse(eye, rx: 0.3, ry: 0.21, angle: ha + 0.2))
            f.holes.append(Geo.stroke([H(1.75, 0.92), H(1.0, 1.0)], width: 0.13)) // brow ridge
        }
        if q.jaw <= 0.12 { f.holes.append(Geo.stroke([H(0.4, -0.6), H(2.0, -0.64), H(3.8, -0.6)], width: 0.11)) }
        if q.roar > 0 {
            // Sound waves out of the open jaws.
            let mouth = H(4.6, -0.6)
            for i in 0..<3 {
                let phase = (t * 3 + CGFloat(i) / 3).truncatingRemainder(dividingBy: 1)
                let r = 0.8 + 2.2 * phase
                f.accents.append(Geo.stroke((0...6).map { j in mouth + Geo.polar(ha - 0.65 + CGFloat(j) / 6, r) },
                                            width: 0.4 * q.roar * (1 - 0.5 * phase)))
            }
        }
        f.solid += arm(.zero, q.arms)
        f.solid += legSkin(leg(q.near), s.look.hind, anchors: anchors)
        f.anchor = H(0.3, 1.3)
        let lowest = f.bounds.minY
        var out = f.transformed(CGAffineTransform(translationX: 0, y: q.groundY.map { -$0 + q.bob } ?? -lowest + q.bob))
        if out.bounds.minY < 0 { out = out.transformed(CGAffineTransform(translationX: 0, y: -out.bounds.minY)) }
        return out
    }

    /// An emperor penguin, upright: a tall torpedo of a body widest at the belly, a small head
    /// with a long, slightly down-curved bill, a white front, flippers held out, a short stiff
    /// tail and flat feet.
    private static func penguin(_ s: Species, _ q: BipedPose, t: CGFloat) -> SpriteFrame {
        var f = SpriteFrame()
        // Lean: 0 = upright, belly = lying on the belly (tobogganing).
        let lean = 0.08 + q.pitch + q.belly * (.pi / 2 - 0.08)
        let base = CGPoint(x: 0, y: q.bob * (1 - q.belly))
        func B(_ x: CGFloat, _ y: CGFloat) -> CGPoint { base + CGPoint(x: x, y: y).rotated(-lean) }
        let breath: CGFloat = q.asleep ? 1 + 0.025 * sin(tau * t) : 1
        func Bb(_ x: CGFloat, _ y: CGFloat) -> CGPoint { B(x * breath, y) }

        func foot(_ step: CGFloat, _ lift: CGFloat, far: Bool) -> CGPath {
            let up = lift * (1 - q.belly)
            let heel = B(0.55 + step * 0.6 - q.belly * 1.4, 0.3 + up) + (far ? CGPoint(x: 0.4, y: 0.1) : .zero)
            let toeDir = Geo.polar(-lean * (1 - q.belly) + q.belly * 0.15 - up * 0.35 + (far ? 0.05 : 0))
            return Geo.leaf(heel + Geo.polar(-lean + .pi / 2, 0.45), heel + toeDir * 2.2, heel - Geo.polar(-lean + .pi / 2, 0.32), bulge: 0.22, tip: 0.25)
        }
        f.faint.append(foot(q.stepFar, q.liftFar, far: true))
        let shoulder = B(-1.0, 7.05)
        func flipper(_ angle: CGFloat, length: CGFloat) -> [CGPath] {
            // `angle` swings it out from hanging along the side (0) to straight out behind (π/2).
            // A stiff paddle: broad at the shoulder, tapering to a rounded tip.
            let dir = Geo.polar(-lean - .pi / 2 - angle)
            return [Geo.capsule(shoulder, 0.62, shoulder + dir * (length * 0.55), 0.48),
                    Geo.capsule(shoulder + dir * (length * 0.55), 0.48, shoulder + dir * (length - 0.25), 0.25)]
        }

        let body = [Bb(-2.9, 0.35), Bb(-1.5, 0.3), Bb(0.3, 0.25), Bb(1.55, 0.65), Bb(2.4, 2.0), Bb(2.7, 4.1), Bb(2.4, 6.3),
                    Bb(1.75, 7.55), Bb(1.45, 8.25), Bb(1.55, 8.95), Bb(1.1, 9.7), Bb(0.2, 10.0), Bb(-0.7, 9.72),
                    Bb(-1.1, 8.85), Bb(-1.35, 7.65), Bb(-1.9, 6.0), Bb(-2.25, 4.0), Bb(-2.2, 2.2), Bb(-2.45, 1.0)]
        f.solid.append(Geo.smoothClosed(body, tension: 0.95))
        // Bill: long, slender, curving down a little at the tip.
        let beakDir = -lean + q.head - 0.18
        let beakBase = B(1.35, 9.15)
        let side = Geo.polar(beakDir + .pi / 2, 1)
        let tip = beakBase + Geo.polar(beakDir, 1.75) + side * -0.12
        let beak = CGMutablePath()
        beak.move(to: beakBase + side * 0.34)
        beak.addQuadCurve(to: tip, control: beakBase + Geo.polar(beakDir, 1.1) + side * 0.12)
        beak.addQuadCurve(to: beakBase - side * 0.3, control: beakBase + Geo.polar(beakDir, 0.9) - side * 0.18)
        beak.closeSubpath()
        f.solid.append(beak)
        f.solid.append(foot(q.stepNear, q.liftNear, far: false))
        f.solid += flipper(q.flipper, length: 4.0)

        // The white front: a cut-out inside the outline.
        f.holes.append(Geo.smoothClosed([Bb(0.45, 1.05), Bb(1.55, 1.65), Bb(2.15, 3.7), Bb(1.95, 5.9), Bb(1.3, 7.35),
                                         Bb(1.12, 8.05), Bb(0.6, 7.8), Bb(0.3, 6.4), Bb(0.18, 4.0), Bb(0.2, 2.0)], tension: 0.9))
        let eye = B(0.75, 9.3)
        if q.asleep {
            f.holes.append(Geo.stroke([eye + CGPoint(x: -0.28, y: 0.04), eye + CGPoint(x: 0, y: -0.08), eye + CGPoint(x: 0.28, y: 0.04)], width: 0.18))
        } else {
            f.holes.append(Geo.circle(eye, 0.25))
        }
        f.anchor = B(0.0, 10.0)
        return f.transformed(CGAffineTransform(translationX: 0, y: -f.bounds.minY))
    }

    // MARK: Flight

    struct BirdPose {
        var wing: CGFloat = 0      // wing elevation, + up
        var span: CGFloat = 1      // 1 = fully spread, smaller = partly folded
        var pitch: CGFloat = 0
        var y: CGFloat = 0
        var folded = false
        var asleep = false
        var tailSpread: CGFloat = 0
        var tailLift: CGFloat = 0
        /// Fluffed up (resting birds puff their feathers).
        var puff: CGFloat = 1
    }

    static func birdFlyPose(_ s: Species, t: CGFloat) -> BirdPose {
        var q = BirdPose()
        q.wing = 0.95 * cos(tau * t)
        // Upstroke (wings rising) with the wing partly folded, downstroke fully spread.
        q.span = sin(tau * t) > 0 ? 0.72 + 0.28 * (1 - sin(tau * t)) : 1
        q.y = 0.45 * sin(tau * t)
        q.pitch = 0.05 * sin(tau * t + 1)
        return q
    }

    /// A swallow: streamlined body, short beak, long scythe wings and a deeply forked tail.
    static func bird(_ s: Species, _ q: BirdPose, t: CGFloat) -> SpriteFrame {
        var f = SpriteFrame()
        let c = CGPoint(x: 0, y: q.y)
        func B(_ x: CGFloat, _ y: CGFloat) -> CGPoint { c + CGPoint(x: x, y: y * q.puff).rotated(q.pitch) }

        // Tail streamers.
        let spread = 0.14 + q.tailSpread
        let tailBase = B(-2.3, -0.05)
        for (k, a) in [(0, spread), (1, -spread * 1.6)] {
            let dir = Geo.polar(.pi + q.pitch + a - q.tailLift)
            let side = CGPoint(x: -dir.y, y: dir.x)
            let shape = Geo.leaf(tailBase + side * 0.5, tailBase + dir * (k == 0 ? 4.2 : 3.9), tailBase - side * 0.42, bulge: 0.05, tip: 0.04)
            _ = k
            f.solid.append(shape)
        }

        let shoulder = B(0.75, 0.45)
        func wing(_ elevation: CGFloat, span: CGFloat, offset: CGFloat) -> CGPath {
            // Seen from the side, a flapping wing is foreshortened: long when raised or lowered,
            // short as it sweeps through level. It always sweeps back like a scythe.
            let reach = 6.2 * span
            let rise = reach * sin(elevation)
            let back = reach * (0.42 + 0.3 * (1 - abs(sin(elevation))))
            let tip = shoulder + CGPoint(x: -back + offset, y: rise).rotated(q.pitch)
            let lead = shoulder + CGPoint(x: 0.6 + offset, y: 0.1).rotated(q.pitch)
            let trail = shoulder + CGPoint(x: -1.05 + offset, y: -0.08).rotated(q.pitch)
            let bend = abs(sin(elevation)) * 0.16 + 0.05
            return Geo.leaf(trail, tip, lead, bulge: bend, tip: 0.03)
        }
        if q.folded {
            f.solid.append(Geo.leaf(B(1.3, 0.55), B(-4.4, -0.35), B(-0.2, -0.25), bulge: 0.12, tip: 0.05))
        }
        let body = [B(3.0, 0.15), B(2.55, 0.95), B(1.6, 1.05), B(0.0, 0.78), B(-1.8, 0.35), B(-2.6, 0.08), B(-2.5, -0.32),
                    B(-1.0, -0.88), B(1.0, -0.98), B(2.3, -0.58), B(2.95, -0.18)]
        f.solid.append(Geo.smoothClosed(body, tension: 0.95))
        let beakBase = B(2.9, 0.12), beakDir = q.pitch - 0.08
        f.solid.append(Geo.leaf(beakBase + Geo.polar(beakDir + .pi / 2, 0.28), beakBase + Geo.polar(beakDir, 1.0),
                                beakBase - Geo.polar(beakDir + .pi / 2, 0.24), bulge: 0.1, tip: 0.1))
        if !q.folded { f.solid.append(wing(q.wing, span: q.span, offset: 0)) }
        let eye = B(2.2, 0.45)
        if q.asleep {
            f.holes.append(Geo.stroke([eye + CGPoint(x: -0.25, y: 0.03), eye + CGPoint(x: 0, y: -0.06), eye + CGPoint(x: 0.25, y: 0.03)], width: 0.15))
        } else {
            f.holes.append(Geo.circle(eye, 0.22))
        }
        f.anchor = B(1.6, 1.2)
        return f
    }

    // MARK: Dispatch for non-quadrupeds

    static func planRun(_ s: Species, t: CGFloat) -> SpriteFrame {
        s.plan == .bird ? bird(s, birdFlyPose(s, t: t), t: t) : biped(s, bipedRunPose(s, t: t), t: t)
    }

    static func planStanding(_ s: Species) -> SpriteFrame {
        if s.plan == .bird {
            var q = BirdPose(); q.folded = true; q.pitch = 0.08; q.tailLift = 0.42; q.puff = 1.2
            let f = bird(s, q, t: 0)
            return f.transformed(CGAffineTransform(translationX: 0, y: -f.bounds.minY))
        }
        return biped(s, bipedStand(s), t: 0)
    }

    static func planNap(_ s: Species, t: CGFloat) -> SpriteFrame {
        switch s.plan {
        case .bird:
            return birdNap(s, t: t)
        case .biped where s.gait == .waddle:
            // Penguins sleep standing, beak tucked down onto the chest.
            var q = bipedStand(s)
            q.asleep = true; q.head = -0.5; q.flipper = 0.08; q.pitch = -0.04
            return biped(s, q, t: t)
        default:
            // Lying down: legs folded under, chin on the ground, tail resting.
            var q = BipedPose()
            let folded: [CGFloat] = [1.35, -1.95, 1.5, .pi / 2]
            q.near = LegPose(joints: folded); q.far = LegPose(joints: folded.map { $0 * 0.97 })
            q.pitch = -0.04 + 0.012 * sin(tau * t)
            q.neck = -0.85; q.head = 0.05; q.asleep = true; q.tailT = t
            let f = biped(s, q, t: t)
            return f.transformed(CGAffineTransform(translationX: 0, y: -f.bounds.minY))
        }
    }

    static func planTrick(_ s: Species, _ kind: Species.Trick, t: CGFloat) -> SpriteFrame? {
        let r = ease(seg(t, 0, 0.18)) * (1 - ease(seg(t, 0.82, 1)))
        switch kind {
        case .zoomies:
            return nil
        case .spin:
            let f = planRun(s, t: (t * 4).truncatingRemainder(dividingBy: 1))
            let cx = f.bounds.midX, k = cos(tau * 2 * ease(seg(t, 0.05, 0.95)))
            return f.transformed(CGAffineTransform(translationX: cx, y: 0).scaledBy(x: k, y: 1).translatedBy(x: -cx, y: 0))
        case .roar:
            var q = bipedStand(s)
            q.pitch = 0.14 * r; q.neck = 0.42 * r; q.head = 0.38 * r + 0.05 * sin(tau * t * 8) * r
            q.jaw = 0.8 * r; q.arms = 0.35 * r; q.tailT = t
            q.roar = ease(seg(t, 0.22, 0.32)) * (1 - ease(seg(t, 0.7, 0.8)))
            return biped(s, q, t: t)
        case .toboggan:
            // Flops onto its belly and slides, paddling with the flippers, then pops back up.
            var q = BipedPose()
            q.belly = r
            q.flipper = 0.3 + r * (0.9 + 0.45 * sin(tau * t * 5))
            q.stepNear = -1.6 * r; q.stepFar = -1.3 * r
            q.head = 0.25 * r
            var f = biped(s, q, t: t)
            if r > 0.6 {
                // Snow spray behind.
                let b = f.bounds
                for (k, y) in [CGFloat(0.25), 0.55, 0.85].enumerated() {
                    let len = 1.6 + CGFloat((Int(t * 20) + k) % 3) * 0.5
                    f.accents.append(Geo.capsule(CGPoint(x: b.minX - 0.6 - len, y: b.minY + b.height * y * 0.5), 0.22,
                                                 CGPoint(x: b.minX - 0.6, y: b.minY + b.height * y * 0.5), 0.3))
                }
            }
            return f
        case .flap:
            // Stands tall, beak up, flapping its flippers, with little hops.
            var q = bipedStand(s)
            q.flipper = 0.3 + r * (1.05 + 0.95 * sin(tau * t * 7))
            q.pitch = -0.14 * r; q.head = 0.4 * r
            q.bob = 0.6 * r * abs(sin(tau * t * 3.5))
            return biped(s, q, t: t)
        case .barrelRoll:
            // Loop-the-loop.
            let f = bird(s, birdFlyPose(s, t: (t * 3).truncatingRemainder(dividingBy: 1)), t: t)
            let c = CGPoint(x: f.bounds.midX, y: f.bounds.midY + 2.5)
            return f.transformed(CGAffineTransform(translationX: c.x, y: c.y).rotated(by: tau * ease(seg(t, 0.05, 0.95))).translatedBy(x: -c.x, y: -c.y))
        case .swoop:
            // Climb, fold the wings and dive, then pull out flapping hard.
            var q: BirdPose
            if t < 0.15 {
                q = birdFlyPose(s, t: (t * 4).truncatingRemainder(dividingBy: 1))
                q.pitch += 0.3 * ease(t / 0.15); q.y += 1.2 * ease(t / 0.15)
            } else if t < 0.5 {
                let u = seg(t, 0.15, 0.5)
                q = BirdPose(); q.folded = true
                q.pitch = 0.3 - 1.05 * ease(u * 1.5); q.y = 1.2 - 5.2 * ease(u)
            } else {
                let u = seg(t, 0.5, 1)
                q = birdFlyPose(s, t: (t * 7).truncatingRemainder(dividingBy: 1))
                q.pitch += -0.75 * (1 - ease(u * 2)) + 0.45 * sin(.pi * u)
                q.y += -4.0 * (1 - ease(u))
                q.tailSpread = 0.25 * (1 - u)
            }
            return bird(s, q, t: t)
        default:
            return nil
        }
    }

    /// Settled on the ground for a nap: fluffed up, wings folded, tail raised off the ground.
    static func birdNap(_ s: Species, t: CGFloat) -> SpriteFrame {
        var q = BirdPose()
        q.folded = true; q.asleep = true; q.pitch = 0.08; q.tailLift = 0.42
        q.puff = 1.28 + 0.04 * sin(tau * t)
        let f = bird(s, q, t: t)
        return f.transformed(CGAffineTransform(translationX: 0, y: -f.bounds.minY))
    }
}
