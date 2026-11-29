import CoreGraphics

/// Animals that don't run on four legs: a T. rex striding on two, a waddling penguin, and a
/// swallow in flight. Same output as the quadruped rig (vector shapes per frame), different
/// skeletons.
extension RunnerRenderer {
    private static func lerp(_ a: CGFloat, _ b: CGFloat, _ u: CGFloat) -> CGFloat { a + (b - a) * u }

    // MARK: Two legs

    /// Theropod running stride (after trackway and limb studies): long reach, a quick push off
    /// the toes, the foot snapping up under the body in swing.
    static let bipedStride = GaitCycle(
        front: [], hind: [
            GaitCycle.Key(0.00, [0.72, 0.05, 0.62, 1.45]),   // heel strike, leg reaching
            GaitCycle.Key(0.18, [0.32, -0.38, 0.22, 1.57]),  // over the foot
            GaitCycle.Key(0.36, [-0.18, -0.72, -0.5, 1.25]), // driving back
            GaitCycle.Key(0.48, [-0.34, -0.92, -1.15, -0.2]), // toe-off
            GaitCycle.Key(0.63, [0.05, -1.45, -0.55, -1.1]), // knee forward, foot snapped up
            GaitCycle.Key(0.79, [0.7, -1.0, 0.1, 0.2]),      // knee high
            GaitCycle.Key(0.91, [0.86, -0.28, 0.5, 1.1]),    // reaching
        ],
        touchdown: (0, 0, 0, 0.5), flight: (0, 0), extended: 0
    )

    struct BipedPose {
        var near = LegPose(), far = LegPose()
        var pitch: CGFloat = 0
        var bob: CGFloat = 0
        var neck: CGFloat = 0, head: CGFloat = 0, jaw: CGFloat = 0
        var tailT: CGFloat = 0
        var arms: CGFloat = 0
        var asleep = false
        var roar: CGFloat = 0
        /// Penguin extras.
        var flipper: CGFloat = 0, belly: CGFloat = 0, stepNear: CGFloat = 0, stepFar: CGFloat = 0
    }

    static func bipedRunPose(_ s: Species, t: CGFloat) -> BipedPose {
        var q = BipedPose()
        if s.gait == .waddle {
            // Short steps, rocking from foot to foot, flippers held out for balance.
            q.stepNear = sin(tau * t); q.stepFar = sin(tau * t + .pi)
            q.pitch = 0.1 * sin(tau * t)
            q.bob = 0.3 * abs(sin(tau * t))
            q.flipper = 0.85 + 0.3 * sin(tau * t)
            q.head = -0.06 * sin(tau * t)
            return q
        }
        let g = bipedStride
        q.near = LegPose(joints: GaitCycle.sample(g.hind, t))
        q.far = LegPose(joints: GaitCycle.sample(g.hind, t - 0.5))
        q.pitch = 0.04 * sin(tau * t * 2 + 0.6)
        q.bob = 0.35 * cos(tau * t * 2)
        q.neck = 0.04 * sin(tau * t * 2)
        q.head = -0.06 * sin(tau * t * 2 + 0.5)
        q.tailT = t
        q.arms = 0.15 * sin(tau * t * 2)
        return q
    }

    static func bipedStand(_ s: Species) -> BipedPose {
        var q = BipedPose()
        let rest: [CGFloat] = [0.34, -0.4, 0.2, .pi / 2]
        q.near = LegPose(joints: rest.enumerated().map { $0.offset == 0 ? $0.element + 0.12 : $0.element })
        q.far = LegPose(joints: rest)
        if s.gait == .waddle { q.flipper = 0.15 }
        return q
    }

    static func biped(_ s: Species, _ q: BipedPose, t: CGFloat) -> SpriteFrame {
        s.gait == .waddle ? penguin(s, q, t: t) : dino(s, q, t: t)
    }

    /// T. rex: a horizontal body balanced over the hips by a long tail, a massive head with a
    /// hinged jaw, tiny arms, and powerful three-segment legs on bird-like feet.
    private static func dino(_ s: Species, _ q: BipedPose, t: CGFloat) -> SpriteFrame {
        var f = SpriteFrame()
        let hip = CGPoint(x: 0, y: q.bob)
        func L(_ x: CGFloat, _ y: CGFloat) -> CGPoint { hip + CGPoint(x: x, y: y).rotated(q.pitch) }

        func leg(_ l: LegPose) -> Leg {
            let a = jointAngles(l, front: false), len = [s.hindUpper, s.hindLower, s.hindFoot]
            var pts = [L(0.1, -0.3)]
            for i in 0..<3 { pts.append(pts[i] + Geo.down(a[i], len[i])) }
            return Leg(p: pts, toe: a[3], front: false)
        }
        let far = leg(q.far), near = leg(q.near)
        let farShapes = legShapes(far, s), nearShapes = legShapes(near, s)
        f.faint += farShapes

        // Tail: thick at the base, tapering to a point, swaying as it counterbalances.
        let tailPts = Geo.walk(from: L(-1.4, 0.55), length: 11.5, steps: 16) { u in
            .pi + q.pitch - 0.1 + 0.16 * u + (q.asleep ? 0.12 : 0.1 * sin(tau * q.tailT - u * 3))
        }
        f.solid += Geo.tube(tailPts, (0...16).map { k in
            let u = CGFloat(k) / 16
            return 1.6 * pow(1 - u, 0.85) + 0.12
        })
        // Torso: deep over the hips and chest.
        f.solid.append(Geo.smoothClosed([
            L(-1.9, 1.35), L(-0.4, 2.05), L(1.6, 2.0), L(3.5, 1.7), L(4.6, 1.15), L(5.0, -0.3), L(4.2, -1.55),
            L(2.6, -1.85), L(1.0, -1.7), L(-0.4, -1.35), L(-1.7, -0.7),
        ]))
        // Arms: famously small.
        let shoulder = L(4.2, -0.55)
        let elbow = shoulder + Geo.down(0.55 + q.arms, 1.05)
        let wrist = elbow + Geo.down(1.35 + q.arms, 0.85)
        f.solid.append(Geo.capsule(shoulder, 0.42, elbow, 0.28))
        f.solid.append(Geo.capsule(elbow, 0.28, wrist, 0.2))
        f.solid.append(Geo.stroke([wrist, wrist + Geo.down(2.2, 0.35)], width: 0.16))
        f.faint.append(Geo.capsule(shoulder + CGPoint(x: 0.35, y: 0.1), 0.36, elbow + CGPoint(x: 0.45, y: 0.15), 0.24))

        // Neck and head.
        let neckBase = L(4.2, 0.6)
        let neckDir = q.pitch + 0.42 + q.neck
        let headC = neckBase + Geo.polar(neckDir, 2.1)
        f.solid.append(Geo.capsule(neckBase, 1.55, headC, 1.2))
        let R = s.headRadius
        let ha = q.pitch + q.head - 0.12
        func H(_ x: CGFloat, _ y: CGFloat) -> CGPoint { headC + CGPoint(x: x * R, y: y * R).rotated(ha) }
        let skull = [(-0.75, 0.62), (0.15, 0.92), (0.62, 0.98), (1.15, 0.78), (1.9, 0.62), (2.55, 0.46), (2.88, 0.22),
                     (2.92, -0.08), (2.3, -0.2), (1.3, -0.24), (0.3, -0.2), (-0.55, -0.3), (-0.9, 0.12)]
        f.solid.append(Geo.smoothClosed(skull.map { H($0.0, $0.1) }, tension: 0.9))
        // Lower jaw, hinged below the eye.
        let hinge = H(-0.35, -0.15)
        let jaw = [(-0.55, -0.1), (0.4, -0.22), (1.5, -0.26), (2.55, -0.22), (2.72, -0.38), (2.35, -0.66),
                   (1.25, -0.74), (0.25, -0.86), (-0.45, -0.62)]
        f.solid.append(Geo.smoothClosed(jaw.map { hinge + (H($0.0, $0.1) - hinge).rotated(-q.jaw) }, tension: 0.9))
        if q.jaw > 0.12 {
            // Teeth along the open jaws.
            for k in 0..<5 {
                let x = 0.7 + CGFloat(k) * 0.42
                let top = H(x, -0.2)
                f.solid.append(Geo.leaf(top + Geo.polar(ha, 0.14), top + Geo.polar(ha - .pi / 2, 0.38), top - Geo.polar(ha, 0.14), bulge: 0, tip: 0.1))
            }
        }
        let eye = H(0.62, 0.5)
        if q.asleep {
            f.holes.append(Geo.stroke([eye + CGPoint(x: -0.35, y: 0.05), eye + CGPoint(x: 0, y: -0.08), eye + CGPoint(x: 0.35, y: 0.05)], width: 0.2))
        } else {
            f.holes.append(Geo.ellipse(eye, rx: 0.3, ry: 0.22, angle: ha + 0.2))
            f.holes.append(Geo.stroke([H(1.15, 0.72), H(0.55, 0.78)], width: 0.12)) // brow ridge
        }
        if q.jaw <= 0.12 { f.holes.append(Geo.stroke([H(0.2, -0.22), H(1.4, -0.27), H(2.35, -0.22)], width: 0.11)) }
        if q.roar > 0 {
            // Sound waves out of the open jaws.
            let mouth = H(3.0, -0.3)
            for i in 0..<3 {
                let phase = (t * 3 + CGFloat(i) / 3).truncatingRemainder(dividingBy: 1)
                let r = R * (0.5 + 1.4 * phase)
                f.accents.append(Geo.stroke((0...6).map { j in mouth + Geo.polar(ha - 0.15 - 0.5 + CGFloat(j) / 6, r) },
                                            width: 0.4 * q.roar * (1 - 0.5 * phase)))
            }
        }
        f.solid += nearShapes
        f.anchor = H(-0.2, 1.0)
        let lowest = (farShapes + nearShapes).map { $0.boundingBoxOfPath.minY }.min() ?? 0
        return f.transformed(CGAffineTransform(translationX: 0, y: -lowest))
    }

    /// Penguin: an upright egg of a body with a white front, head flowing into it, a short beak,
    /// flippers held out for balance and flat webbed feet.
    private static func penguin(_ s: Species, _ q: BipedPose, t: CGFloat) -> SpriteFrame {
        var f = SpriteFrame()
        // Lean: 0 = upright, belly = lying on the belly (tobogganing).
        let lean = 0.1 + q.pitch + q.belly * (.pi / 2 - 0.1)
        let base = CGPoint(x: 0, y: q.bob)
        func B(_ x: CGFloat, _ y: CGFloat) -> CGPoint { base + CGPoint(x: x, y: y).rotated(-lean) }
        let breath: CGFloat = q.asleep ? 1 + 0.025 * sin(tau * t) : 1
        func Bb(_ x: CGFloat, _ y: CGFloat) -> CGPoint { B(x * breath, y) }

        // Feet first (far one faint).
        func foot(_ step: CGFloat, far: Bool) -> CGPath {
            let lift = max(0, step) * 0.5 * (1 - q.belly)
            let heel = B(0.9 + step * 0.55 - q.belly * 1.4, 0.32 + lift) + (far ? CGPoint(x: 0.45, y: 0.12) : .zero)
            let toeDir = Geo.polar(-lean * (1 - q.belly) + q.belly * 0.15 + (far ? 0.05 : 0) - lift * 0.25)
            return Geo.leaf(heel + Geo.polar(-lean + .pi / 2, 0.48), heel + toeDir * 2.5, heel - Geo.polar(-lean + .pi / 2, 0.36), bulge: 0.24, tip: 0.22)
        }
        f.faint.append(foot(q.stepFar, far: true))
        // Far flipper, held out behind.
        let shoulder = B(-1.15, 6.9)
        func flipper(_ angle: CGFloat, length: CGFloat) -> CGPath {
            // `angle` swings it out from hanging along the side (0) to straight out behind (π/2).
            let dir = Geo.polar(-lean - .pi / 2 - angle)
            let side = CGPoint(x: -dir.y, y: dir.x)
            return Geo.leaf(shoulder + side * 0.6, shoulder + dir * length, shoulder - side * 0.5, bulge: 0.24, tip: 0.3)
        }
        f.faint.append(flipper(q.flipper * 0.8 + 0.25, length: 3.9))

        let body = [Bb(0.0, 0.2), Bb(1.6, 0.55), Bb(2.5, 2.1), Bb(2.65, 4.2), Bb(2.15, 6.2), Bb(1.45, 7.5), Bb(1.75, 8.45),
                    Bb(1.55, 9.35), Bb(0.75, 9.95), Bb(-0.55, 9.8), Bb(-1.35, 8.9), Bb(-1.65, 7.4), Bb(-2.1, 5.0),
                    Bb(-2.25, 3.0), Bb(-2.0, 1.4), Bb(-2.75, 0.45), Bb(-1.4, 0.25)]
        f.solid.append(Geo.smoothClosed(body, tension: 0.95))
        // Beak.
        let beakDir = -lean + q.head - 0.12
        let beakBase = B(1.6, 9.12)
        f.solid.append(Geo.leaf(beakBase + Geo.polar(beakDir + .pi / 2, 0.36), beakBase + Geo.polar(beakDir, 1.45),
                                beakBase - Geo.polar(beakDir + .pi / 2, 0.3), bulge: 0.15, tip: 0.12))
        f.solid.append(foot(q.stepNear, far: false))
        f.solid.append(flipper(q.flipper, length: 4.2))

        // The white front: a cut-out inside the outline.
        f.holes.append(Geo.smoothClosed([Bb(0.55, 1.05), Bb(1.75, 1.75), Bb(2.15, 3.6), Bb(1.85, 5.8), Bb(1.12, 7.4),
                                         Bb(1.25, 8.2), Bb(0.62, 7.9), Bb(0.32, 6.4), Bb(0.18, 4.0), Bb(0.2, 2.0)], tension: 0.9))
        let eye = B(0.95, 9.2)
        if q.asleep {
            f.holes.append(Geo.stroke([eye + CGPoint(x: -0.3, y: 0.04), eye + CGPoint(x: 0, y: -0.08), eye + CGPoint(x: 0.3, y: 0.04)], width: 0.18))
        } else {
            f.holes.append(Geo.circle(eye, 0.27))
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
            let lead = shoulder + CGPoint(x: 0.75 + offset, y: 0.1).rotated(q.pitch)
            let trail = shoulder + CGPoint(x: -1.55 + offset, y: -0.1).rotated(q.pitch)
            let bend = abs(sin(elevation)) * 0.22 + 0.06
            return Geo.leaf(trail, tip, lead, bulge: bend, tip: 0.04)
        }
        if q.folded {
            f.solid.append(Geo.leaf(B(1.3, 0.55), B(-4.4, -0.35), B(-0.2, -0.25), bulge: 0.12, tip: 0.05))
        } else {
            f.faint.append(wing(q.wing + 0.12, span: q.span * 0.96, offset: 0.55))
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
            let folded: [CGFloat] = [1.35, -1.95, 1.45, .pi / 2]
            q.near = LegPose(joints: folded); q.far = LegPose(joints: folded.map { $0 * 0.97 })
            q.pitch = -0.05 + 0.012 * sin(tau * t)
            q.neck = -0.75; q.head = -0.12; q.asleep = true; q.tailT = t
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
