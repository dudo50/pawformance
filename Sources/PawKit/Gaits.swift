import CoreGraphics

/// Cyclic keyframes, interpolated with a smooth spline so motion accelerates and decelerates
/// naturally. Used for the body's motion over a stride and for the two-legged stride.
///
/// Every leg has three segments plus a foot, like the real thing:
/// - front: upper arm (shoulder → elbow), forearm (elbow → wrist), pastern (wrist → paw), toes
/// - hind: thigh (hip → stifle), shin (stifle → hock), metatarsus (hock → paw), toes
///
/// Angles are measured from straight down, positive when the far end swings forward.
struct GaitCycle {
    struct Key {
        let phase: CGFloat
        let a: [CGFloat]
        init(_ phase: CGFloat, _ a: [CGFloat]) { self.phase = phase; self.a = a }
    }

    let front: [Key]
    let hind: [Key]
    /// Standing pose of a front and a hind leg.
    static let restFront: [CGFloat] = [-0.5, 0.0, 0.2, .pi / 2]
    static let restHind: [CGFloat] = [0.62, -0.78, 0.1, .pi / 2]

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
