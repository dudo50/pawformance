import CoreGraphics
import Foundation

extension CGPoint {
    static func + (a: CGPoint, b: CGPoint) -> CGPoint { CGPoint(x: a.x + b.x, y: a.y + b.y) }
    static func - (a: CGPoint, b: CGPoint) -> CGPoint { CGPoint(x: a.x - b.x, y: a.y - b.y) }
    static func * (a: CGPoint, s: CGFloat) -> CGPoint { CGPoint(x: a.x * s, y: a.y * s) }
    var length: CGFloat { hypot(x, y) }
    func rotated(_ a: CGFloat) -> CGPoint {
        CGPoint(x: x * cos(a) - y * sin(a), y: x * sin(a) + y * cos(a))
    }
}

/// Tiny vector toolkit. Every animal is a union of circles, "capsules" (two circles joined
/// by their outer tangents) and a few polygons, so silhouettes stay crisp at any size.
enum Geo {
    static let tau = CGFloat.pi * 2

    /// Unit vector at `angle` (0 = forward/right, π/2 = up).
    static func polar(_ angle: CGFloat, _ r: CGFloat = 1) -> CGPoint {
        CGPoint(x: cos(angle) * r, y: sin(angle) * r)
    }

    /// Vector hanging straight down, rotated forward by `theta` (used for legs).
    static func down(_ theta: CGFloat, _ r: CGFloat = 1) -> CGPoint {
        CGPoint(x: sin(theta) * r, y: -cos(theta) * r)
    }

    static func circle(_ c: CGPoint, _ r: CGFloat) -> CGPath {
        CGPath(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2), transform: nil)
    }

    static func ellipse(_ c: CGPoint, rx: CGFloat, ry: CGFloat, angle: CGFloat) -> CGPath {
        var t = CGAffineTransform(translationX: c.x, y: c.y).rotated(by: angle)
        return CGPath(ellipseIn: CGRect(x: -rx, y: -ry, width: rx * 2, height: ry * 2), transform: &t)
    }

    /// Convex hull of two circles: a tapered, rounded stroke from `c1` to `c2`.
    static func capsule(_ c1: CGPoint, _ r1: CGFloat, _ c2: CGPoint, _ r2: CGFloat) -> CGPath {
        let d = (c2 - c1).length
        if d <= abs(r1 - r2) + 0.0001 {
            return r1 >= r2 ? circle(c1, r1) : circle(c2, r2)
        }
        let a = atan2(c2.y - c1.y, c2.x - c1.x)
        let beta = acos(max(-1, min(1, (r1 - r2) / d)))
        let p = CGMutablePath()
        p.addArc(center: c1, radius: r1, startAngle: a + beta, endAngle: a - beta + tau, clockwise: false)
        p.addArc(center: c2, radius: r2, startAngle: a - beta, endAngle: a + beta, clockwise: false)
        p.closeSubpath()
        return p
    }

    static func polygon(_ pts: [CGPoint]) -> CGPath {
        let p = CGMutablePath()
        p.addLines(between: pts)
        p.closeSubpath()
        return p
    }

    /// A smooth tube through `pts` with per-point radii (tails, manes).
    static func tube(_ pts: [CGPoint], _ radii: [CGFloat]) -> [CGPath] {
        guard pts.count > 1 else { return pts.first.map { [circle($0, radii[0])] } ?? [] }
        return (0..<(pts.count - 1)).map { capsule(pts[$0], radii[$0], pts[$0 + 1], radii[$0 + 1]) }
    }

    /// Walks a curve that starts at `start` heading `angle`, bending by `bend(s)` along the way.
    static func walk(from start: CGPoint, length: CGFloat, steps: Int, angle: (CGFloat) -> CGFloat) -> [CGPoint] {
        var pts = [start]
        var p = start
        let step = length / CGFloat(steps)
        for i in 1...steps {
            let s = (CGFloat(i) - 0.5) / CGFloat(steps)
            p = p + polar(angle(s), step)
            pts.append(p)
        }
        return pts
    }

    /// A smooth closed outline through `pts` (Catmull-Rom spline as cubic Béziers).
    static func smoothClosed(_ pts: [CGPoint], tension: CGFloat = 1) -> CGPath {
        let n = pts.count
        let path = CGMutablePath()
        path.move(to: pts[0])
        for i in 0..<n {
            let p0 = pts[(i - 1 + n) % n], p1 = pts[i], p2 = pts[(i + 1) % n], p3 = pts[(i + 2) % n]
            path.addCurve(to: p2, control1: p1 + (p2 - p0) * (tension / 6), control2: p2 - (p3 - p1) * (tension / 6))
        }
        path.closeSubpath()
        return path
    }

    /// A leaf-shaped ear: base `a` → `apex` → base `b`, sides bulging outward, tip softly rounded.
    static func leaf(_ a: CGPoint, _ apex: CGPoint, _ b: CGPoint, bulge: CGFloat = 0.14, tip: CGFloat = 0.14) -> CGPath {
        let c = (a + apex + b) * (1.0 / 3)
        func control(_ p: CGPoint, _ q: CGPoint) -> CGPoint {
            let m = (p + q) * 0.5
            let out = m - c
            let len = max(0.0001, out.length)
            return m + out * (bulge * (q - p).length / len)
        }
        let tipA = apex + (a - apex) * tip, tipB = apex + (b - apex) * tip
        let path = CGMutablePath()
        path.move(to: a)
        path.addQuadCurve(to: tipA, control: control(a, apex))
        path.addQuadCurve(to: tipB, control: apex)
        path.addQuadCurve(to: b, control: control(apex, b))
        path.closeSubpath()
        return path
    }

    /// A fringe of fur along `edge`: curved clumps leaning towards the end of the edge, pointing
    /// away from `centre`, closed by a strip `inset` deep on the inner side so it fuses with the body.
    /// `depth(i)` is the length of clump i.
    static func fringe(_ edge: [CGPoint], away centre: CGPoint, inset: CGFloat, depth: (Int) -> CGFloat) -> CGPath {
        let path = CGMutablePath()
        guard edge.count >= 2 else { return path }
        func normal(_ i: Int) -> CGPoint {
            let d = unit(edge[min(edge.count - 1, i + 1)] - edge[max(0, i - 1)])
            var n = CGPoint(x: -d.y, y: d.x)
            let mid = edge[i] - centre
            if n.x * mid.x + n.y * mid.y < 0 { n = n * -1 }
            return n
        }
        path.move(to: edge[0])
        for i in 0..<(edge.count - 1) {
            let a = edge[i], b = edge[i + 1], n = (normal(i) + normal(i + 1)) * 0.5, h = depth(i)
            let tip = a + (b - a) * 0.88 + n * h
            path.addQuadCurve(to: tip, control: a + (b - a) * 0.42 + n * (h * 0.8))
            path.addQuadCurve(to: b, control: a + (b - a) * 0.97 + n * (h * 0.22))
        }
        for i in stride(from: edge.count - 1, through: 0, by: -1) {
            path.addLine(to: edge[i] - normal(i) * inset)
        }
        path.closeSubpath()
        return path
    }

    /// Pseudo-random but repeatable variation in [lo, hi] for clump `i`, so fur looks hand-drawn.
    static func jitter(_ i: Int, _ lo: CGFloat, _ hi: CGFloat) -> CGFloat {
        let pattern: [CGFloat] = [0.55, 0.15, 0.9, 0.4, 0.75, 0.05, 0.6, 1.0, 0.3, 0.8]
        return lo + (hi - lo) * pattern[((i % pattern.count) + pattern.count) % pattern.count]
    }

    static func unit(_ p: CGPoint) -> CGPoint { let l = max(0.0001, p.length); return p * (1 / l) }

    /// A rounded stroke along a polyline, returned as a fill path.
    static func stroke(_ pts: [CGPoint], width: CGFloat) -> CGPath {
        let p = CGMutablePath()
        p.addLines(between: pts)
        return p.copy(strokingWithWidth: width, lineCap: .round, lineJoin: .round, miterLimit: 2)
    }
}
