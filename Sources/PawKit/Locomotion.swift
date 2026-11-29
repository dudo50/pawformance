import CoreGraphics

/// Run cycles driven by where the feet go, the way procedural animation is done in games.
///
/// Each foot follows a path: planted on the ground and sliding straight back while the body passes
/// over it (stance), then lifted, folded and swung forward to land again (swing). The leg's joints
/// are then solved from the foot position with two-bone inverse kinematics, so paws never slide or
/// float, and elbows and hocks always bend the way real ones do.
struct Locomotion {
    /// One leg's cycle. Positions are in units of the leg's length.
    struct LegCycle {
        /// Fraction of the stride the foot spends on the ground.
        let duty: CGFloat
        /// Where the foot lands and lifts off, ahead of (+) or behind (−) the shoulder or hip.
        let land: CGFloat
        let lift: CGFloat
        /// Lower bone angle (pastern or metatarsus, from straight down, + = foot ahead of the
        /// joint) at touchdown, mid-stance and lift-off. Toes stay flat on the ground throughout.
        let stance: (CGFloat, CGFloat, CGFloat)
        /// Toe angle at lift-off (π/2 = flat and pointing forward, 0 = straight down).
        let toeOff: CGFloat
        /// Swing keys from lift-off (v = 0) to touchdown (v = 1).
        let swing: [Key]

        struct Key {
            let v: CGFloat
            /// 0 = lift-off position, 1 = touchdown position (can overshoot either way).
            let x: CGFloat
            /// Height above the ground.
            let y: CGFloat
            /// Lower bone angle.
            let a: CGFloat
            /// Toe angle.
            let toe: CGFloat
            init(_ v: CGFloat, _ x: CGFloat, _ y: CGFloat, _ a: CGFloat, _ toe: CGFloat) {
                self.v = v; self.x = x; self.y = y; self.a = a; self.toe = toe
            }
        }
    }

    let front: LegCycle
    let hind: LegCycle
    /// Touchdown time within the stride for (front far, front near, hind far, hind near).
    let touchdown: (CGFloat, CGFloat, CGFloat, CGFloat)
    /// Hip height while running, relative to standing.
    let height: CGFloat
    /// Body motion over the stride: [rise, pitch, stretch, arch], each roughly in −1…1 and scaled
    /// by the species (rise by `suspension`, pitch by `pitchAmp`, stretch by `spineFlex`, arch
    /// by `archAmount`).
    let body: [GaitCycle.Key]

    // MARK: Gaits

    /// Rotary gallop of cats, dogs, foxes and cheetahs (after Muybridge): the hind feet land under
    /// the belly one after the other and drive the body forward, the front legs reach out and land
    /// one after the other, then all four legs gather under the body in the air.
    static let gallop = Locomotion(
        front: LegCycle(
            duty: 0.34, land: 0.42, lift: -0.32, stance: (0.3, 0.12, -0.55), toeOff: 0.7,
            swing: [
                .init(0.0, 0.0, 0.0, -0.55, 0.7),
                .init(0.22, -0.06, 0.2, -2.0, -1.5),  // paw flicks up behind, wrist folded
                .init(0.5, 0.4, 0.3, -1.9, -2.0),     // forearm swings forward, paw still tucked
                .init(0.76, 1.12, 0.17, 0.35, 0.75),  // unfolds and reaches past the landing spot
                .init(1.0, 1.0, 0.0, 0.3, .pi / 2),
            ]),
        hind: LegCycle(
            duty: 0.36, land: 0.34, lift: -0.5, stance: (0.4, 0.1, -0.75), toeOff: 0.35,
            swing: [
                .init(0.0, 0.0, 0.0, -0.75, 0.35),
                .init(0.24, -0.08, 0.18, -1.15, -0.5), // trails behind, hock folding
                .init(0.55, 0.5, 0.27, -0.55, 0.2),    // tucked up under the belly
                .init(0.8, 1.1, 0.13, 0.45, 1.05),     // reaching forward
                .init(1.0, 1.0, 0.0, 0.4, .pi / 2),
            ]),
        touchdown: (0.38, 0.52, 0.0, 0.13),
        height: 0.93,
        body: [
            .init(0.0, [0.1, -0.2, -0.6, 0.7]),
            .init(0.2, [-0.15, 0.25, 0.4, 0.0]),   // hind legs driving
            .init(0.38, [0.15, 1.0, 1.0, -0.2]),   // fully stretched, front legs reaching
            .init(0.6, [-0.2, -0.6, 0.1, 0.1]),    // front legs take the weight
            .init(0.8, [0.45, -0.5, -0.8, 0.8]),   // pushing off the front, legs gathering
            .init(0.9, [0.6, -0.3, -1.0, 1.0]),    // gathered, in the air
        ])

    /// Transverse gallop of a horse: longer stance, a single suspension with the legs gathered.
    static let horseGallop = Locomotion(
        front: LegCycle(
            duty: 0.38, land: 0.36, lift: -0.3, stance: (0.25, 0.1, -0.45), toeOff: 0.8,
            swing: [
                .init(0.0, 0.0, 0.0, -0.45, 0.8),
                .init(0.25, -0.02, 0.18, -1.9, -1.0),  // knee folds, hoof flips up behind
                .init(0.55, 0.45, 0.25, -1.6, -1.2),
                .init(0.8, 1.1, 0.14, 0.3, 0.9),
                .init(1.0, 1.0, 0.0, 0.25, .pi / 2),
            ]),
        hind: LegCycle(
            duty: 0.38, land: 0.3, lift: -0.44, stance: (0.35, 0.1, -0.6), toeOff: 0.6,
            swing: [
                .init(0.0, 0.0, 0.0, -0.6, 0.6),
                .init(0.28, -0.05, 0.15, -1.0, 0.0),
                .init(0.6, 0.55, 0.22, -0.4, 0.4),
                .init(0.82, 1.08, 0.1, 0.4, 1.1),
                .init(1.0, 1.0, 0.0, 0.35, .pi / 2),
            ]),
        touchdown: (0.34, 0.48, 0.0, 0.14),
        height: 0.95,
        body: [
            .init(0.0, [0.0, -0.3, -0.5, 0.5]),
            .init(0.22, [-0.2, 0.3, 0.3, 0.0]),
            .init(0.4, [0.0, 0.9, 0.9, 0.0]),
            .init(0.62, [-0.2, -0.6, 0.2, 0.0]),
            .init(0.85, [0.5, -0.4, -0.7, 0.6]),
        ])

    /// Trot: diagonal pairs swing together, always a foot down. Small, busy critters.
    static let trot = Locomotion(
        front: LegCycle(
            duty: 0.58, land: 0.3, lift: -0.28, stance: (0.25, 0.1, -0.4), toeOff: 0.9,
            swing: [
                .init(0.0, 0.0, 0.0, -0.4, 0.9),
                .init(0.35, 0.2, 0.22, -1.4, -0.6),
                .init(0.72, 1.05, 0.14, 0.25, 0.9),
                .init(1.0, 1.0, 0.0, 0.25, .pi / 2),
            ]),
        hind: LegCycle(
            duty: 0.58, land: 0.28, lift: -0.34, stance: (0.3, 0.1, -0.5), toeOff: 0.6,
            swing: [
                .init(0.0, 0.0, 0.0, -0.5, 0.6),
                .init(0.38, 0.25, 0.2, -0.8, -0.1),
                .init(0.74, 1.05, 0.12, 0.3, 1.0),
                .init(1.0, 1.0, 0.0, 0.3, .pi / 2),
            ]),
        touchdown: (0.5, 0.0, 0.0, 0.5),
        height: 0.96,
        body: [
            .init(0.0, [-0.2, 0.15, 0.2, 0.0]),
            .init(0.25, [0.25, -0.15, -0.2, 0.2]),
            .init(0.5, [-0.2, 0.15, 0.2, 0.0]),
            .init(0.75, [0.25, -0.15, -0.2, 0.2]),
        ])

    /// A rabbit's hop. The long hind feet land together far forward under the belly, flat, and
    /// push the body up into a long stretch; the front paws reach out and land one after the
    /// other; then the hind legs swing forward past them while the back rounds for the next push.
    static let hop = Locomotion(
        front: LegCycle(
            duty: 0.44, land: 0.42, lift: -0.3, stance: (0.25, 0.1, -0.55), toeOff: 0.8,
            swing: [
                .init(0.0, 0.0, 0.0, -0.55, 0.8),
                .init(0.25, 0.05, 0.26, -1.9, -1.4),  // tucked up under the chest
                .init(0.55, 0.5, 0.34, -1.3, -0.8),
                .init(0.82, 1.15, 0.16, 0.5, 0.9),     // reaching for the ground
                .init(1.0, 1.0, 0.0, 0.25, .pi / 2),
            ]),
        hind: LegCycle(
            duty: 0.38, land: 0.5, lift: -0.62, stance: (1.15, 0.55, -0.95), toeOff: -0.4,
            swing: [
                .init(0.0, 0.0, 0.0, -0.95, -0.4),
                .init(0.22, -0.16, 0.3, -1.2, -0.8),   // stretched out behind in the leap
                .init(0.45, 0.0, 0.44, -1.3, -0.7),    // still up behind as the front paws land
                .init(0.7, 0.55, 0.32, -0.1, 0.5),     // swinging forward under the body
                .init(0.9, 1.05, 0.08, 0.95, 1.3),
                .init(1.0, 1.0, 0.0, 1.15, .pi / 2),
            ]),
        touchdown: (0.54, 0.64, 0.0, 0.05),
        height: 0.82,
        body: [
            .init(0.0, [0.0, -0.05, -1.0, 1.0]),   // gathered, hind feet planted
            .init(0.2, [0.3, 0.75, 0.0, 0.3]),     // pushing up and forward
            .init(0.42, [1.0, 0.1, 1.0, -0.1]),    // long stretch in the air
            .init(0.6, [0.6, -0.8, 0.55, 0.0]),    // front paws land on straight legs, hips high
            .init(0.78, [0.15, -0.45, -0.45, 0.6]), // hind legs come through
            .init(0.92, [0.0, -0.2, -1.0, 1.0]),
        ])

    // MARK: Solving

    /// Where the foot is (relative to the leg root, ground at y = 0) and how its lower bone and
    /// toes are angled, `phase` of the way through the leg's own cycle (0 = touchdown).
    static func foot(_ c: LegCycle, phase: CGFloat) -> (x: CGFloat, y: CGFloat, a: CGFloat, toe: CGFloat) {
        let u = phase - floor(phase)
        if u < c.duty {
            let s = u / c.duty
            let a = s < 0.5 ? c.stance.0 + (c.stance.1 - c.stance.0) * smooth(s * 2)
                            : c.stance.1 + (c.stance.2 - c.stance.1) * smooth((s - 0.5) * 2)
            // Toes stay flat until the very end, then roll onto their tips.
            let roll = smooth(max(0, (s - 0.78) / 0.22))
            return (c.land + (c.lift - c.land) * s, 0, a, .pi / 2 + (c.toeOff - .pi / 2) * roll)
        }
        let v = (u - c.duty) / (1 - c.duty)
        // The foot leaves and arrives at the speed the ground passes under it, so there is no jolt.
        let groundSpeed = -(1 - c.duty) / c.duty
        let k = c.swing
        var i = 0
        while i < k.count - 2 && v > k[i + 1].v { i += 1 }
        let k0 = k[max(0, i - 1)], k1 = k[i], k2 = k[i + 1], k3 = k[min(k.count - 1, i + 2)]
        let h = k2.v - k1.v, s = (v - k1.v) / max(0.0001, h)
        func hermite(_ p1: CGFloat, _ p2: CGFloat, _ m1: CGFloat, _ m2: CGFloat) -> CGFloat {
            let s2 = s * s, s3 = s2 * s
            return (2 * s3 - 3 * s2 + 1) * p1 + (s3 - 2 * s2 + s) * m1 + (-2 * s3 + 3 * s2) * p2 + (s3 - s2) * m2
        }
        func slope(_ a: Locomotion.LegCycle.Key, _ b: Locomotion.LegCycle.Key, _ f: (Locomotion.LegCycle.Key) -> CGFloat) -> CGFloat {
            b.v == a.v ? 0 : (f(b) - f(a)) / (b.v - a.v)
        }
        func channel(_ f: (Locomotion.LegCycle.Key) -> CGFloat, ends: CGFloat?) -> CGFloat {
            let m1 = (i == 0 ? (ends ?? slope(k1, k2, f)) : slope(k0, k2, f)) * h
            let m2 = (i + 2 >= k.count ? (ends ?? slope(k1, k2, f)) : slope(k1, k3, f)) * h
            return hermite(f(k1), f(k2), m1, m2)
        }
        let xf = channel({ $0.x }, ends: groundSpeed)
        return (c.lift + (c.land - c.lift) * xf, max(0, channel({ $0.y }, ends: 0)),
                channel({ $0.a }, ends: nil), channel({ $0.toe }, ends: nil))
    }

    static func smooth(_ x: CGFloat) -> CGFloat { let c = max(0, min(1, x)); return c * c * (3 - 2 * c) }

    /// Two-bone IK: angles (from straight down, + forward) of bones `a` and `b` reaching from
    /// `root` to `target`, bending backwards (elbows) or forwards (stifles).
    static func reach(from root: CGPoint, to target: CGPoint, _ a: CGFloat, _ b: CGFloat, kneeForward: Bool) -> (CGFloat, CGFloat) {
        let d = target - root
        let dist = max(abs(a - b) + 0.001, min(a + b - 0.001, d.length))
        let base = atan2(d.x, -d.y)
        let inner = acos(max(-1, min(1, (a * a + dist * dist - b * b) / (2 * a * dist))))
        let upper = kneeForward ? base + inner : base - inner
        let knee = root + Geo.down(upper, a)
        let toward = root + Geo.down(base, dist) - knee
        return (upper, atan2(toward.x, -toward.y))
    }
}
