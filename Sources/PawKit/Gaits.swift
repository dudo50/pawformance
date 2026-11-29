import CoreGraphics

/// Gaits as joint-angle keyframes, the way an animator works from reference footage.
///
/// Every leg has three segments plus a foot, like the real thing:
/// - front: upper arm (shoulder → elbow), forearm (elbow → wrist), pastern (wrist → paw), toes
/// - hind: thigh (hip → stifle), shin (stifle → hock), metatarsus (hock → paw), toes
///
/// Angles are measured from straight down, positive when the far end swings forward. A leg's own
/// cycle starts when its foot touches down; `touchdown` says when that happens within the stride.
/// Keys are interpolated with a smooth cyclic spline, so legs accelerate and decelerate naturally.
struct GaitCycle {
    struct Key {
        let phase: CGFloat
        let a: [CGFloat]
        init(_ phase: CGFloat, _ a: [CGFloat]) { self.phase = phase; self.a = a }
    }

    let front: [Key]
    let hind: [Key]
    /// Touchdown time within the stride for (front far, front near, hind far, hind near).
    let touchdown: (CGFloat, CGFloat, CGFloat, CGFloat)
    /// Airborne window in the stride: (start, length). Zero length = always a foot down.
    let flight: (CGFloat, CGFloat)
    /// Stride phase at which the spine is most stretched (legs reaching fore and aft).
    let extended: CGFloat

    /// Standing pose of a front and a hind leg.
    static let restFront: [CGFloat] = [-0.5, 0.0, 0.2, .pi / 2]
    static let restHind: [CGFloat] = [0.62, -0.78, 0.1, .pi / 2]

    /// Rotary gallop of cats and dogs (after Muybridge's high-speed sequences): hind feet land,
    /// push off, the front legs reach out and land one after the other, then the body gathers in
    /// the air with all four legs tucked under it.
    static let gallop = GaitCycle(
        front: [
            Key(0.00, [0.12, 0.5, 0.62, 1.42]),     // touchdown, leg reaching
            Key(0.14, [-0.42, 0.04, 0.24, 1.57]),   // under the shoulder, carrying weight
            Key(0.28, [-0.86, -0.42, -0.62, 1.3]),  // behind, pastern flexed, toes still down
            Key(0.37, [-0.98, -0.66, -1.35, -0.3]), // toe-off, paw flicks back
            Key(0.52, [-0.7, -0.55, -2.35, -2.75]), // wrist folds, paw tucked up behind the forearm
            Key(0.68, [-0.18, 0.28, -1.55, -1.9]),  // forearm swings forward, paw still folded
            Key(0.84, [0.22, 0.92, 0.35, 0.75]),    // unfolding, reaching
            Key(0.94, [0.25, 0.8, 0.82, 1.3]),
        ],
        hind: [
            Key(0.00, [1.02, -0.12, 0.45, 1.45]),   // touchdown far under the belly
            Key(0.15, [0.6, -0.58, 0.08, 1.57]),    // under the hip
            Key(0.30, [0.02, -0.88, -0.48, 1.35]),  // driving back, heel rising
            Key(0.40, [-0.34, -1.02, -1.12, -0.15]), // push-off: the whole leg extended behind
            Key(0.54, [-0.05, -1.38, -0.4, -1.1]),  // hock folds, foot lifts and trails
            Key(0.70, [0.6, -1.32, 0.12, -0.25]),   // thigh swings forward, foot tucked under
            Key(0.85, [1.05, -0.78, 0.4, 0.7]),     // reaching under the belly
            Key(0.94, [1.12, -0.28, 0.52, 1.2]),
        ],
        touchdown: (0.40, 0.48, 0.0, 0.07),
        flight: (0.84, 0.16),
        extended: 0.4
    )

    /// Transverse gallop of a horse: the front feet land earlier in the stride, one suspension.
    static let horseGallop = GaitCycle(
        front: gallop.front, hind: gallop.hind,
        touchdown: (0.32, 0.42, 0.0, 0.1),
        flight: (0.8, 0.2),
        extended: 0.34
    )

    /// Rabbit half-bound: the front feet land one after the other, then the long hind feet swing
    /// past them and land together for the next push.
    static let hop = GaitCycle(
        front: [
            Key(0.00, [0.15, 0.45, 0.55, 1.45]),
            Key(0.14, [-0.45, 0.0, 0.15, 1.57]),
            Key(0.27, [-0.85, -0.5, -0.9, 0.9]),
            Key(0.36, [-0.9, -0.6, -1.6, -0.6]),
            Key(0.58, [-0.55, -0.25, -2.1, -2.5]),
            Key(0.8, [0.0, 0.55, -0.4, 0.4]),
        ],
        hind: [
            Key(0.00, [1.25, -0.55, 1.05, 1.57]),   // landing ahead, long foot flat
            Key(0.14, [0.85, -1.0, 0.95, 1.57]),    // loading the spring
            Key(0.28, [-0.1, -0.85, -0.85, 0.7]),   // extending
            Key(0.36, [-0.45, -0.95, -1.35, -0.6]), // push-off
            Key(0.55, [-0.35, -1.45, -1.5, -1.9]),  // trailing
            Key(0.78, [0.55, -1.85, 0.25, 0.6]),    // folding forward under the body
            Key(0.92, [1.15, -1.1, 0.95, 1.4]),
        ],
        touchdown: (0.46, 0.52, 0.0, 0.03),
        flight: (0.36, 0.1),
        extended: 0.36
    )

    /// Trot: diagonal pairs move together. Small, busy critters.
    static let trot = GaitCycle(
        front: [
            Key(0.00, [0.0, 0.42, 0.5, 1.5]),
            Key(0.25, [-0.5, 0.0, 0.2, 1.57]),
            Key(0.48, [-0.85, -0.45, -0.75, 0.9]),
            Key(0.68, [-0.55, -0.25, -1.6, -1.2]),
            Key(0.85, [-0.1, 0.35, -0.3, 0.6]),
        ],
        hind: [
            Key(0.00, [0.95, -0.35, 0.35, 1.5]),
            Key(0.25, [0.6, -0.75, 0.1, 1.57]),
            Key(0.48, [0.15, -0.98, -0.55, 1.2]),
            Key(0.68, [0.35, -1.45, -0.35, -0.4]),
            Key(0.85, [0.85, -0.95, 0.2, 0.8]),
        ],
        touchdown: (0.5, 0.0, 0.0, 0.5),
        flight: (0, 0),
        extended: 0.25
    )

    /// Joint angles of a leg `phase` of the way through its own cycle.
    static func sample(_ keys: [Key], _ phase: CGFloat) -> [CGFloat] {
        let n = keys.count
        let u = phase - floor(phase)
        // Find the segment [k, k+1] containing u (cyclic).
        var k = n - 1
        for i in 0..<n where keys[i].phase <= u { k = i }
        func key(_ i: Int) -> (CGFloat, [CGFloat]) {
            let wrapped = ((i % n) + n) % n
            let lap = CGFloat((i - wrapped) / n)
            return (keys[wrapped].phase + lap, keys[wrapped].a)
        }
        let (t0, p0) = key(k - 1), (t1, p1) = key(k), (t2, p2) = key(k + 1), (t3, p3) = key(k + 2)
        let h = t2 - t1, s = (u - t1) / max(0.0001, h)
        let s2 = s * s, s3 = s2 * s
        return (0..<p1.count).map { j in
            // Cubic Hermite with Catmull-Rom tangents over uneven key spacing.
            let m1 = (p2[j] - p0[j]) / (t2 - t0) * h
            let m2 = (p3[j] - p1[j]) / (t3 - t1) * h
            return (2 * s3 - 3 * s2 + 1) * p1[j] + (s3 - 2 * s2 + s) * m1 + (-2 * s3 + 3 * s2) * p2[j] + (s3 - s2) * m2
        }
    }
}
