import CoreGraphics
import Foundation

/// Runner set 2.0: one articulated rig for the whole pack.
///
/// Every frame is posed from scratch: four-segment legs driven by gait key frames, a spine that
/// flexes, a neck that bridges torso and head, tails and manes with follow-through, and a
/// two-tone depth system (near side opaque, far side faint, markings in between, eyes cut out).
/// The rig works in its own model space (y down, ground at 0, facing right) and is fitted into
/// the menu bar canvas once per animal, at full stride, so it never changes size between frames
/// or between the run and turbo sets.
public enum Rig {
    // MARK: Public

    /// Whether `s` has a rig (every built-in animal does).
    public static func supports(_ s: Species) -> Bool { specs[s.id] != nil }

    /// `count` evenly spaced frames of one stride, fitted into the menu bar canvas.
    /// `amp` is the stride length: 0.5 is an easy lope, 1 is flat out. `lines` adds speed lines.
    public static func frames(_ s: Species, count: Int, amp: CGFloat, lines: Bool = false) -> [SpriteFrame] {
        guard let sp = specs[s.id], count > 0 else { return [] }
        let fit = Fit(sp)
        return (0..<count).map { i in
            let ph = CGFloat(i) / CGFloat(count)
            return fit.frame(build(sp, ph, amp), ph: ph, lines: lines && sp.lines)
        }
    }

    /// One frame of the stride at `phase`, fitted like `frames` (for icons and stills).
    public static func frame(_ s: Species, phase: CGFloat, amp: CGFloat) -> SpriteFrame? {
        guard let sp = specs[s.id] else { return nil }
        return Fit(sp).frame(build(sp, phase - floor(phase), amp), ph: phase, lines: false)
    }

    // MARK: Model

    static let tau = CGFloat.pi * 2

    /// A model-space point; `c` marks a sharp corner in a smooth outline.
    struct V {
        var x: CGFloat, y: CGFloat, c = false
        init(_ x: CGFloat, _ y: CGFloat, _ c: Bool = false) { self.x = x; self.y = y; self.c = c }
        static func + (a: V, b: V) -> V { V(a.x + b.x, a.y + b.y, a.c) }
        static func - (a: V, b: V) -> V { V(a.x - b.x, a.y - b.y, a.c) }
        static func * (a: V, k: CGFloat) -> V { V(a.x * k, a.y * k, a.c) }
        func rot(_ a: CGFloat) -> V { let co = cos(a), s = sin(a); return V(x * co - y * s, x * s + y * co, c) }
        var len: CGFloat { hypot(x, y) }
        var unit: V { let l = max(0.0001, len); return V(x / l, y / l) }
    }

    static func P(_ a: [[CGFloat]]) -> [V] { a.map { V($0[0], $0[1], $0.count > 2 && $0[2] != 0) } }
    static func mid(_ a: V, _ b: V) -> V { V((a.x + b.x) / 2, (a.y + b.y) / 2) }
    static func clamp(_ x: CGFloat, _ a: CGFloat, _ b: CGFloat) -> CGFloat { min(max(x, a), b) }
    static func circlePts(_ c: V, _ r: CGFloat, _ n: Int) -> [V] {
        (0..<n).map { i in let t = tau * CGFloat(i) / CGFloat(n); return V(c.x + cos(t) * r, c.y + sin(t) * r) }
    }

    enum Layer { case near, far, fur, top }

    enum Item {
        case spline([V], Layer)
        case cap(V, V, CGFloat, CGFloat, Layer)
        case ring(V, CGFloat, CGFloat, Layer)
        /// Cut-outs; with `tone` the cut is refilled at the markings' opacity.
        case hole([V], tone: Bool)
        case dot(V, CGFloat, tone: Bool)
        /// A stroked line drawn as an accent (sound waves, snow spray).
        case stroke([V], CGFloat)
    }

    final class Scene {
        var items: [Item] = []
        var anchor = V(0, 0)
        func spline(_ p: [V], _ l: Layer = .near) { items.append(.spline(p, l)) }
        func cap(_ a: V, _ b: V, _ ra: CGFloat, _ rb: CGFloat, _ l: Layer = .near) { items.append(.cap(a, b, ra, rb, l)) }
        func ring(_ c: V, _ R: CGFloat, _ r: CGFloat, _ l: Layer = .near) { items.append(.ring(c, R, r, l)) }
        func hole(_ p: [V], tone: Bool = false) { items.append(.hole(p, tone: tone)) }
        func dot(_ c: V, _ r: CGFloat, tone: Bool = false) { items.append(.dot(c, r, tone: tone)) }
        func stroke(_ p: [V], _ w: CGFloat) { items.append(.stroke(p, w)) }

        /// Moves every point (radii stay as they are): spins, squashes, rolls.
        func mapPoints(_ f: (V) -> V) {
            items = items.map { it in
                switch it {
                case let .spline(p, l): return .spline(p.map(f), l)
                case let .cap(a, b, ra, rb, l): return .cap(f(a), f(b), ra, rb, l)
                case let .ring(c, R, r, l): return .ring(f(c), R, r, l)
                case let .hole(p, tone): return .hole(p.map(f), tone: tone)
                case let .dot(c, r, tone): return .dot(f(c), r, tone: tone)
                case let .stroke(p, w): return .stroke(p.map(f), w)
                }
            }
            anchor = f(anchor)
        }

        /// The lowest point of anything visible (y grows downwards).
        var lowest: CGFloat { var m = -CGFloat.infinity; forEachPoint { _, y in m = max(m, y) }; return m }
        var midX: CGFloat {
            var lo = CGFloat.infinity, hi = -CGFloat.infinity
            forEachPoint { x, _ in lo = min(lo, x); hi = max(hi, x) }
            return (lo + hi) / 2
        }

        /// Every point that bounds a visible shape (cut-outs excluded).
        func forEachPoint(_ body: (CGFloat, CGFloat) -> Void) {
            for it in items {
                switch it {
                case let .spline(p, _): for v in p { body(v.x, v.y) }
                case let .cap(a, b, ra, rb, _):
                    body(a.x - ra, a.y - ra); body(a.x + ra, a.y + ra); body(b.x - rb, b.y - rb); body(b.x + rb, b.y + rb)
                case let .ring(c, R, _, _): body(c.x - R, c.y - R); body(c.x + R, c.y + R)
                case let .stroke(p, w): for v in p { body(v.x - w, v.y - w); body(v.x + w, v.y + w) }
                case .hole, .dot: break
                }
            }
        }
    }

    struct Built { let scene: Scene; let dy: CGFloat }

    // MARK: Gaits (segment angles from straight down, + = swung forward)

    typealias Key = (CGFloat, [CGFloat])

    /// Cyclic cubic Hermite (Catmull-Rom tangents) over unevenly spaced keys.
    static func sample(_ keys: [Key], _ phase: CGFloat) -> [CGFloat] {
        let u = phase - floor(phase), n = keys.count
        var k = n - 1
        for i in 0..<n where keys[i].0 <= u { k = i }
        func key(_ j: Int) -> Key {
            let w = ((j % n) + n) % n
            return (keys[w].0 + CGFloat(Int(floor(Double(j) / Double(n)))), keys[w].1)
        }
        let A = key(k - 1), B = key(k), C = key(k + 1), D = key(k + 2)
        let h = C.0 - B.0, s = (u - B.0) / max(0.0001, h), s2 = s * s, s3 = s2 * s
        return (0..<B.1.count).map { j in
            let m1 = (C.1[j] - A.1[j]) / (C.0 - A.0) * h
            let m2 = (D.1[j] - B.1[j]) / (D.0 - B.0) * h
            let a = (2 * s3 - 3 * s2 + 1) * B.1[j] + (s3 - 2 * s2 + s) * m1
            return a + (-2 * s3 + 3 * s2) * C.1[j] + (s3 - s2) * m2
        }
    }

    static func bump(_ ph: CGFloat, _ at: [CGFloat]) -> CGFloat {
        at.reduce(CGFloat(0)) { v, c in
            var d = ph - c
            d -= d.rounded()
            return max(v, exp(-d * d / 0.004))
        }
    }

    /// A smooth maximum, so the body glides from one planted paw to the next.
    static func softMax(_ ys: [CGFloat]) -> CGFloat {
        let m = ys.max() ?? 0
        return m + log(ys.reduce(0) { $0 + exp(2.5 * ($1 - m)) }) / 2.5
    }

    struct Gait {
        let front: [Key], hind: [Key]
        let nh: CGFloat, fh: CGFloat, nf: CGFloat, ff: CGFloat
        let flexAt: CGFloat, pitchAt: CGFloat, pf: CGFloat
        let liftAt: [CGFloat]
        let restF: [CGFloat], restH: [CGFloat]
    }

    static let restF: [CGFloat] = [-0.5, 0, 0.2, 1.5708], restH: [CGFloat] = [0.62, -0.78, 0.1, 1.5708]
    static let gallopF: [Key] = [(0, [0.25, 0.55, 0.55, 1.4]), (0.18, [-0.25, 0, 0.15, 1.57]), (0.36, [-0.8, -0.55, -0.95, 0.1]),
                                 (0.52, [-0.7, -1.5, -2.4, -1.4]), (0.7, [0.05, -0.55, -1.7, -0.6]), (0.86, [0.5, 0.9, 0.75, 1.2])]
    static let gallopH: [Key] = [(0, [1.1, -0.2, 0.5, 1.5]), (0.18, [0.7, -0.7, 0.05, 1.57]), (0.36, [-0.1, -0.95, -0.95, 0.3]),
                                 (0.52, [0.35, -1.85, -0.4, -0.1]), (0.7, [1.05, -1.3, 0.55, 0.9]), (0.86, [1.25, -0.45, 0.85, 1.4])]
    static let hopF: [Key] = [(0, [0.3, 0.45, 0.6, 1.5]), (0.22, [-0.2, -0.05, 0.2, 1.57]), (0.45, [-0.7, -0.8, -1.2, -0.2]),
                              (0.62, [-0.4, -1.6, -2.4, -1.6]), (0.8, [0.4, 0.4, 0.2, 0.9]), (0.92, [0.6, 0.9, 1.0, 1.3])]
    static let hopH: [Key] = [(0, [1.2, -0.4, 1.0, 1.57]), (0.18, [1.0, -1.1, 1.3, 1.57]), (0.38, [-0.3, -0.9, -0.7, 0.2]),
                              (0.55, [-0.1, -1.4, -1.6, -1.2]), (0.78, [0.8, -1.5, 0.4, 0.9])]
    static let trotF: [Key] = [(0, [0.25, 0.3, 0.3, 1.5]), (0.25, [-0.1, -0.05, 0.1, 1.57]), (0.5, [-0.45, -0.5, -0.8, 0.3]), (0.75, [0, -0.6, -1.2, 0])]
    static let trotH: [Key] = [(0, [0.95, -0.4, 0.4, 1.5]), (0.25, [0.6, -0.8, 0.1, 1.57]), (0.5, [0.15, -1, -0.5, 0.6]), (0.75, [0.8, -1.5, 0, 0.9])]
    static let strideKeys: [Key] = [(0, [0.8, -0.05, 0.55, 1.45]), (0.2, [0.4, -0.55, 0.15, 1.57]), (0.42, [-0.2, -0.85, -0.65, 0.5]),
                                    (0.6, [0.25, -1.7, -0.35, 0.3]), (0.8, [0.95, -1.05, 0.55, 1.0])]
    static let strideRest: [CGFloat] = [0.45, -0.6, 0.2, 1.57]

    static let gaits: [String: Gait] = [
        "gallop": Gait(front: gallopF, hind: gallopH, nh: 0, fh: 0.1, nf: 0.55, ff: 0.45, flexAt: 0.95, pitchAt: 0.2, pf: 1,
                       liftAt: [0.955], restF: restF, restH: restH),
        "transverse": Gait(front: gallopF, hind: gallopH, nh: 0, fh: 0.1, nf: 0.45, ff: 0.55, flexAt: 0.95, pitchAt: 0.2, pf: 1,
                           liftAt: [0.955], restF: restF, restH: restH),
        "hop": Gait(front: hopF, hind: hopH, nh: 0, fh: 0.04, nf: 0.52, ff: 0.56, flexAt: 0.95, pitchAt: 0.3, pf: 1,
                    liftAt: [0.46], restF: [-0.2, -0.05, 0.2, 1.57], restH: [1.0, -1.1, 1.3, 1.57]),
        "trot": Gait(front: trotF, hind: trotH, nh: 0.5, fh: 0, nf: 0, ff: 0.5, flexAt: 0, pitchAt: 0, pf: 2,
                     liftAt: [0.48, 0.98], restF: restF, restH: restH),
    ]

    // MARK: Species

    enum Plan { case quad, biped, penguin, bird }

    struct Neck {
        var a: V, b: V, arch: CGFloat, dew: CGFloat
        var ruff: (n: Int, len: CGFloat)? = nil
    }

    struct Head {
        var at: V, ang: CGFloat, pts: [V], poll: V, throat: V
        var eye: (V, CGFloat)? = nil
        var ears: [[V]] = []
        var earInner: [[V]] = []
        var farEar: V? = nil
        var earBounce: CGFloat = 0
        /// Root, angle and length of each whisker.
        var whiskers: [(V, CGFloat, CGFloat)] = []
        /// Corner of the mouth (where a panting tongue hangs) and the cheek pouch.
        var mouth: V? = nil
        var cheek: V? = nil
    }

    struct Tail {
        var at: V, len: CGFloat, ang: CGFloat, curl: CGFloat, amp: CGFloat, lag: CGFloat, w: [CGFloat]
        var freq: CGFloat = 1, ph0: CGFloat = 0, sharp = false
        var strands: [Tail] = []
    }

    struct Wheel { var x: CGFloat, r: CGFloat, t: CGFloat, spokes: Int }

    struct Spec {
        var plan = Plan.quad, gait = "gallop", lines = true, id = ""
        var S = V(0, 0), H = V(0, 0), span: CGFloat = 30, farOff = V(-1.5, -1.8)
        var fl: [CGFloat] = [], fr: [CGFloat] = [], hl: [CGFloat] = [], hr: [CGFloat] = []
        var torso: [V] = []
        var neck = Neck(a: V(0, 0), b: V(0, 0), arch: 0, dew: 0)
        var head = Head(at: V(0, 0), ang: 0, pts: [], poll: V(0, 0), throat: V(0, 0))
        var tail: Tail? = nil
        var mane: CGFloat? = nil
        var flex: CGFloat = 0, pitch: CGFloat = 0, lift: CGFloat = 0, legAmp: CGFloat = 1
        var hoof = false
        var wheel: Wheel? = nil
        var deco: ((Scene, (V) -> V, (V) -> V) -> Void)? = nil
        // Two-legged runners.
        var ll: [CGFloat] = [], lr: [CGFloat] = [], jaw: [V] = [], jawPiv = V(0, 0), arm = V(0, 0)
    }

    static let specs: [String: Spec] = {
        var d: [String: Spec] = [
            "cat": cat(), "dog": dog(), "corgi": corgi(), "fox": fox(), "wolf": wolf(), "bunny": bunny(),
            "horse": horse(), "cheetah": cheetah(), "hamster": hamster(), "dino": dino(),
            "penguin": Spec(plan: .penguin), "bird": Spec(plan: .bird),
        ]
        for k in d.keys { d[k]!.id = k }
        return d
    }()

    static func cat() -> Spec {
        var s = Spec(S: V(19, 3), H: V(-19, -1), span: 24)
        s.fl = [11, 13, 5, 3.4]; s.fr = [5.4, 3.0, 2.2, 2.1, 1.7]; s.hl = [14, 15, 10, 3.4]; s.hr = [8, 3.6, 2.3, 2.1, 1.7]
        s.torso = P([[27, -1], [24, -7], [15, -10], [3, -10.5], [-9, -11], [-19, -10.5], [-26, -6], [-28, 0],
                     [-24, 5], [-14, 4.5], [-4, 4], [8, 6.5], [18, 7.5], [25, 4]])
        s.neck = Neck(a: V(16, -9), b: V(26, 1), arch: 1, dew: 0.5)
        var h = Head(at: V(31, -11), ang: 0.05, pts: P([[-5.5, -2], [-4, -5.8], [0, -7.2], [4.5, -6.2], [7.5, -3.6], [9.2, -1],
                                                         [9.6, 1], [8, 2.8], [5, 3.8], [1, 4.4], [-3, 3.6]]),
                     poll: V(-4, -4), throat: V(-2, 3.5))
        h.eye = (V(4.6, -2.2), 1.4)
        h.ears = [P([[-3.8, -4.5], [-4.6, -9.5], [-3.4, -12.8, 1], [0.2, -9.8], [2.6, -6.4]])]
        h.farEar = V(2.2, 0.3); h.earBounce = 0.04
        h.whiskers = [(V(8.6, 1.6), -0.12, 7), (V(8.4, 2.2), 0.12, 6.5)]
        s.head = h
        s.tail = Tail(at: V(-23.5, -5.8), len: 37, ang: 0.2, curl: 1.05, amp: 0.28, lag: 0.5, w: [3.0, 2.6, 2.3, 2.15, 2.0, 1.9, 1.85, 1.8, 1.7, 1.5])
        s.flex = 0.18; s.pitch = 0.06; s.lift = 3.5
        return s
    }

    static func dog() -> Spec {
        var s = Spec(S: V(24, 0), H: V(-24, -2), span: 30)
        s.fl = [14, 16, 6, 4.5]; s.fr = [7.5, 4.2, 3.2, 2.8, 2.2]; s.hl = [17, 17, 11, 4.5]; s.hr = [10.5, 5.0, 3.3, 2.8, 2.2]
        let torso = P([[35, -2], [31, -10], [20, -15], [4, -13], [-14, -12.5], [-28, -12], [-36, -6], [-37, 3],
                       [-30, 8], [-18, 8], [-6, 9], [8, 13], [22, 14], [32, 8]])
        s.torso = torso
        s.neck = Neck(a: V(18, -14), b: V(33, 4), arch: 3, dew: 2)
        var h = Head(at: V(46, -22), ang: 0.22, pts: P([[-7, -3], [-3, -7.5], [4, -6.5], [8, -4.5], [16, -2.8], [21.5, -1.6],
                                                         [22.5, 0.2], [21, 2], [15, 4], [7, 5.5], [-1, 6.5], [-6, 4]]),
                     poll: V(-5, -5), throat: V(-2, 6))
        h.eye = (V(6.5, -2.6), 1.4)
        h.ears = [P([[-6.5, -4], [-8.5, -11], [-8, -20, 1], [-3.5, -13], [0, -7]])]
        h.farEar = V(-3, 0.8); h.earBounce = 0.05; h.mouth = V(15, 4)
        s.head = h
        s.tail = Tail(at: V(-32, -9), len: 32, ang: -0.55, curl: 1.0, amp: 0.18, lag: 0.6, w: [4.8, 4.4, 4.6, 4.8, 4.6, 4.1, 3, 1.4])
        s.flex = 0.09; s.pitch = 0.06; s.lift = 3
        // German Shepherd saddle: follows the topline, ends in a soft curve above the ribs.
        let saddle = [(2, 0.35), (2, 0.7), (3, 0.0), (3, 0.3), (3, 0.6), (3, 0.9)].map { k -> V in
            let q = curveAt(torso, k.0, CGFloat(k.1))
            return V(q.x, q.y + 0.35)
        } + P([[-12.5, -5.5], [-2, -3.2], [8, -4.2], [14, -8.5]])
        s.deco = { sc, T, _ in sc.hole(saddle.map(T), tone: true) }
        return s
    }

    static func corgi() -> Spec {
        var s = Spec(S: V(22, 0), H: V(-22, -1), span: 28)
        s.fl = [8, 7, 3.5, 3.6]; s.fr = [6.5, 4.2, 3.3, 2.9, 2.3]; s.hl = [10, 8, 5, 3.6]; s.hr = [9.5, 4.8, 3.3, 2.9, 2.3]
        s.torso = P([[33, -2], [29, -10], [18, -13.5], [2, -13], [-14, -13], [-26, -12], [-34, -6], [-35, 3],
                     [-29, 9], [-16, 9], [-2, 10], [12, 12.5], [24, 12], [31, 7]])
        s.neck = Neck(a: V(16, -13), b: V(31, 2), arch: 2.5, dew: 2.5)
        var h = Head(at: V(40, -19), ang: 0.12, pts: P([[-6, -2], [-3.5, -6.5], [3, -7], [7.5, -4.5], [13, -2.4], [17, -1.4],
                                                         [17.6, 0.6], [15.5, 2.4], [9, 4], [2, 5.5], [-3.5, 4.5]]),
                     poll: V(-4.5, -5), throat: V(-1.5, 5.5))
        h.eye = (V(5.6, -2.6), 1.4)
        h.ears = [P([[-6.5, -4], [-8, -11], [-6, -19, 1], [-1, -13], [2, -6]])]
        h.farEar = V(-3.6, 0.6); h.earBounce = 0.07; h.mouth = V(13, 3.4)
        s.head = h
        s.tail = Tail(at: V(-31, -7), len: 18, ang: 0.45, curl: 0.55, amp: 0.3, lag: 0.5, w: [3.8, 4.2, 4.8, 5, 4.8, 4, 2.2], freq: 2)
        s.flex = 0.08; s.pitch = 0.07; s.lift = 2.5
        return s
    }

    static func fox() -> Spec {
        var s = Spec(S: V(20, 3), H: V(-20, 0), span: 24)
        s.fl = [10, 11, 4.5, 3.4]; s.fr = [5.6, 3.2, 2.3, 2.1, 1.8]; s.hl = [12.5, 12.5, 8.5, 3.4]; s.hr = [8.6, 4.0, 2.4, 2.1, 1.8]
        s.torso = P([[28, 1], [25, -6], [15, -9.5], [0, -9.5], [-13, -9.5], [-22, -8.5], [-27, -3], [-27, 4],
                     [-21, 7], [-10, 6], [2, 6.5], [13, 9], [22, 9], [27, 5]])
        s.neck = Neck(a: V(12, -9), b: V(27, 4), arch: 1.5, dew: 2.5, ruff: (n: 3, len: 2.6))
        var h = Head(at: V(34, -15), ang: 0.12, pts: P([[-5.5, -2], [-3, -6], [2.5, -6.2], [6.5, -3.8], [12, -2], [17.5, -0.8],
                                                         [19.2, 0.2, 1], [17, 1.3], [11, 2.2], [5, 3.6], [-0.5, 6.5, 1], [-4.5, 4.8]]),
                     poll: V(-4, -4.5), throat: V(-2, 5.5))
        h.eye = (V(5, -2.4), 1.2)
        h.ears = [P([[-5.6, -4.4], [-7, -11], [-5, -18.5, 1], [-0.8, -12], [2.4, -5.8]])]
        h.farEar = V(-2.6, 0.6); h.earBounce = 0.05
        h.whiskers = [(V(16, 1.2), -0.08, 5)]
        s.head = h
        s.tail = Tail(at: V(-24, -6), len: 38, ang: 0.05, curl: 0.05, amp: 0.1, lag: 0.45, w: [4.4, 6, 7.8, 9, 9.6, 9.6, 9, 7.6, 5.4, 2.4])
        s.flex = 0.13; s.pitch = 0.06; s.lift = 3.5
        return s
    }

    static func wolf() -> Spec {
        var s = Spec(S: V(25, 1), H: V(-25, -1), span: 32)
        s.fl = [16, 19, 6.5, 4.8]; s.fr = [8.2, 4.8, 3.4, 3.1, 2.5]; s.hl = [19, 20, 12, 4.8]; s.hr = [11.5, 5.6, 3.5, 3.1, 2.5]
        s.torso = P([[37, -1], [34, -12], [24, -17], [8, -15.5], [-8, -14], [-22, -13.5], [-33, -10], [-38, -3],
                     [-37, 5], [-30, 8], [-18, 6], [-6, 7.5], [8, 13], [22, 16], [32, 10]])
        s.neck = Neck(a: V(18, -17), b: V(36, 6), arch: 5, dew: 6, ruff: (n: 5, len: 4.2))
        s.mane = 1.9
        var h = Head(at: V(50, -18), ang: 0.32, pts: P([[-8, -2], [-4.5, -8], [3, -8], [8, -5.5], [15, -4], [21.5, -3], [23, -1],
                                                         [21.5, 1.4], [15, 3.4], [7, 5.6], [0, 8.4, 1], [-6.5, 6]]),
                     poll: V(-5.5, -6.5), throat: V(-3, 7.5))
        h.eye = (V(6, -3.4), 1.3)
        h.ears = [P([[-6.8, -5.5], [-8, -10], [-6.8, -14.5, 1], [-3, -11], [-0.5, -7.5]])]
        h.farEar = V(-3, 0.6); h.earBounce = 0.04; h.mouth = V(15, 3.6)
        s.head = h
        s.tail = Tail(at: V(-32, -8.5), len: 33, ang: -0.42, curl: 0.18, amp: 0.13, lag: 0.6, w: [4.4, 4.8, 5.1, 5.2, 5.1, 4.8, 4.2, 3.2, 1.8])
        s.flex = 0.11; s.pitch = 0.05; s.lift = 3
        return s
    }

    static func bunny() -> Spec {
        var s = Spec(gait: "hop", S: V(12, 0), H: V(-12, 5), span: 16)
        s.fl = [6, 7, 3, 3.2]; s.fr = [5, 3, 2.3, 2.1, 1.8]; s.hl = [9, 10, 9, 3]; s.hr = [10, 4.5, 2.8, 2.4, 2.0]
        s.torso = P([[16, 2], [15, -5], [8, -9], [-2, -11], [-12, -11], [-19, -6], [-21, 2], [-18, 9], [-10, 11], [0, 9], [8, 8], [14, 6]])
        s.neck = Neck(a: V(8, -9), b: V(15, 4), arch: 1, dew: 1)
        var h = Head(at: V(19, -10), ang: 0.1, pts: P([[-5, -2], [-3, -5.5], [2, -6], [6, -4], [8.5, -1], [9, 1], [7.5, 3], [4, 4],
                                                        [-1, 4.5], [-4, 3]]),
                     poll: V(-3.5, -4.5), throat: V(-1.5, 4))
        h.eye = (V(3.2, -2), 1.4)
        h.ears = [P([[-4, -3.5], [-7.5, -9], [-11.5, -16], [-14.5, -22.5], [-13, -25.5], [-9.5, -23], [-5, -16], [-1.5, -9.5], [1, -5]])]
        h.earInner = [P([[-5.4, -8], [-9.2, -15], [-12.2, -21.2], [-11.4, -22.6], [-8, -16.6], [-4.2, -9.6]])]
        h.farEar = V(-2.4, -0.8); h.earBounce = 0.16
        s.head = h
        s.tail = Tail(at: V(-19, -3), len: 3.6, ang: 0.6, curl: 0, amp: 0.2, lag: 0.3, w: [3.6, 4.4, 4.6, 4.2, 3])
        s.flex = 0.18; s.pitch = 0.12; s.lift = 5
        return s
    }

    static func horse() -> Spec {
        var s = Spec(gait: "transverse", S: V(26, 4), H: V(-26, 5), span: 32)
        s.hoof = true; s.legAmp = 0.92
        s.fl = [12, 20, 16, 4.5]; s.fr = [8, 4.6, 3.2, 2.4, 3.0]; s.hl = [18, 20, 16, 4.5]; s.hr = [12, 6.2, 3.4, 2.4, 3.0]
        s.torso = P([[36, 0], [33, -10], [24, -16], [14, -15], [0, -13], [-14, -13], [-26, -14], [-35, -10], [-39, -2],
                     [-37, 7], [-30, 12], [-16, 13], [0, 14], [14, 14], [26, 13], [33, 8]])
        s.neck = Neck(a: V(20, -16), b: V(34, 2), arch: 6, dew: -1)
        var h = Head(at: V(52, -38), ang: 0.75, pts: P([[-6, -4], [-2, -6], [6, -5.2], [14, -4], [20, -3.4], [23, -2], [23.6, 0.8],
                                                         [22, 3], [18, 3.4], [16.5, 4.6], [10, 5], [2, 6], [-4, 5]]),
                     poll: V(-4.5, -5), throat: V(-3, 5))
        h.eye = (V(3, -2.6), 1.5)
        h.ears = [P([[-5.5, -3], [-8.6, -7.6], [-10.8, -12.8, 1], [-6.2, -9.8], [-1.2, -5.4]])]
        h.farEar = V(-2.6, -0.2); h.earBounce = 0.05
        s.head = h
        var tail = Tail(at: V(-35, -11), len: 36, ang: -0.1, curl: -1.0, amp: 0.22, lag: 0.7, w: [4, 4.8, 5.6, 6.1, 6.3, 6.1, 5.6, 4.6, 2.6])
        var strand = tail
        strand.w = [1.8, 2.4, 3, 3.2, 3.2, 3, 2.6, 2, 1]; strand.len = 39; strand.ph0 = 1.1; strand.ang = 0; strand.curl = -1.15
        tail.strands = [strand]
        s.tail = tail
        s.mane = 4.5
        s.flex = 0.04; s.pitch = 0.05; s.lift = 3
        return s
    }

    static func cheetah() -> Spec {
        var s = Spec(S: V(26, 2), H: V(-26, -3), span: 32)
        s.fl = [14, 18, 6.5, 4.2]; s.fr = [7, 4.2, 2.9, 2.6, 2.1]; s.hl = [19, 19, 13, 4.2]; s.hr = [10.5, 5.0, 3.0, 2.6, 2.1]
        s.torso = P([[36, 0], [32, -9], [22, -13], [8, -12.5], [-8, -12], [-22, -12.5], [-32, -9], [-36, -2], [-34, 6],
                     [-26, 7], [-14, 4], [-2, 6], [12, 12], [24, 13], [32, 8]])
        s.neck = Neck(a: V(18, -12), b: V(34, 3), arch: 2, dew: 1)
        var h = Head(at: V(46, -18), ang: 0.06, pts: P([[-5.5, -2], [-3, -6], [2, -6.5], [6.5, -4.5], [9.5, -2], [10.5, 0.4],
                                                         [9.5, 2.4], [6, 3.6], [1, 4.8], [-3.5, 3.8]]),
                     poll: V(-4, -4.5), throat: V(-1.5, 4.5))
        h.eye = (V(4.8, -2), 1.25)
        h.ears = [P([[-4, -4.5], [-4.8, -7.5], [-2.6, -9.2], [-0.4, -7.6], [0, -5.5]])]
        h.farEar = V(-2.5, 0.4); h.earBounce = 0.03
        s.head = h
        s.tail = Tail(at: V(-31, -7.5), len: 42, ang: -0.33, curl: 0.95, amp: 0.2, lag: 0.5, w: [4, 3, 2.6, 2.5, 2.4, 2.4, 2.4, 2.5, 2.5, 2.0])
        s.flex = 0.2; s.pitch = 0.05; s.lift = 4
        let spots: [[CGFloat]] = [[13, -7, 1.3], [5, -9, 1.2], [7, -2, 1.4], [-3, -7, 1.4], [-1, 0, 1.2], [-10, -9, 1.3],
                                  [-11, -2, 1.4], [-19, -6, 1.2], [16, 4, 1.3], [-28, -6, 1.2], [-30, 1, 1.1], [22, -6, 1.2]]
        let tear = P([[5.4, -0.9], [7.4, 2.0], [7.8, 3.9, 1], [6.2, 2.3], [4.4, -0.4]])
        s.deco = { sc, T, HW in
            for p in spots { sc.dot(T(V(p[0], p[1])), p[2], tone: true) }
            sc.hole(tear.map(HW))
        }
        return s
    }

    static func hamster() -> Spec {
        var s = Spec(gait: "trot", lines: false, S: V(9, 6), H: V(-9, 5), span: 12)
        s.wheel = Wheel(x: 3, r: 30, t: 2.4, spokes: 12)
        s.fl = [3, 3.5, 2, 2.2]; s.fr = [3, 2, 1.6, 1.5, 1.3]; s.hl = [4, 4, 3, 2.2]; s.hr = [5, 2.6, 1.8, 1.5, 1.3]
        s.torso = P([[15, 1], [14, -6], [8, -11], [-1, -13], [-10, -12], [-16, -7], [-18, 0], [-16, 7], [-9, 10.5], [0, 11], [9, 10], [14, 6]])
        s.neck = Neck(a: V(6, -10), b: V(12, 4), arch: 1, dew: -1)
        var h = Head(at: V(15, -3), ang: 0.05, pts: P([[-6, -3], [-3, -7], [2, -7.5], [6.5, -5], [9, -2], [10, 0.8], [8.5, 3],
                                                        [5, 4.5], [0, 5.5], [-4, 4.5]]),
                     poll: V(-4, -6), throat: V(-2, 5))
        h.eye = (V(3.6, -2.6), 1.5)
        h.ears = [P([[-3, -6], [-4.2, -9], [-1.8, -10.6], [0.5, -8.6], [0.2, -6.4]])]
        h.farEar = V(-3, 1); h.earBounce = 0.05
        h.whiskers = [(V(9.4, 1.2), -0.15, 6), (V(9.2, 1.9), 0.12, 5.5)]
        h.cheek = V(4.5, 2.5)
        s.head = h
        s.flex = 0.03; s.pitch = 0.03; s.lift = 1.2
        return s
    }

    static func dino() -> Spec {
        var s = Spec(plan: .biped, H: V(0, 0), farOff: V(-1.5, -2))
        s.pitch = 0.03; s.lift = 1.5
        s.ll = [16, 16, 10, 6]; s.lr = [9, 5, 3, 2.4, 1.6]
        s.torso = P([[26, -6], [22, -14], [10, -18], [-4, -18], [-14, -16], [-20, -8], [-16, 3], [-4, 8], [8, 9], [18, 6], [24, 1]])
        s.neck = Neck(a: V(14, -17), b: V(25, -3), arch: 2, dew: 2)
        var h = Head(at: V(38, -26), ang: 0.08, pts: P([[-6.5, -3], [-3, -7.5], [5, -8], [8, -8.6], [11, -6.8], [18, -5.6], [22.5, -4],
                                                         [23, -1.2], [21, 0.6], [12, 1], [3, 1.8], [-4, 2.5]]),
                     poll: V(-5, -4), throat: V(-1, 5))
        h.eye = (V(6, -4.6), 1.35)
        s.head = h
        s.jawPiv = V(-2, 1)
        s.jaw = P([[-4, 0.5], [6, 1.2], [16, 1.4], [20, 1.8], [18.5, 3.8], [9, 6.4], [0, 7], [-4.5, 4.5]])
        s.tail = Tail(at: V(-10, -7.2), len: 56, ang: -0.12, curl: 0.35, amp: 0.14, lag: 0.4,
                      w: [9, 8.7, 8.1, 7.3, 6.4, 5.5, 4.6, 3.7, 2.9, 2.2, 1.6, 1.1, 0.7])
        s.arm = V(20, 1)
        return s
    }

    /// A point on a closed Catmull-Rom outline, so markings can hug an edge exactly.
    static func curveAt(_ pts: [V], _ i: Int, _ t: CGFloat) -> V {
        let n = pts.count, p0 = pts[(i - 1 + n) % n], p1 = pts[i], p2 = pts[(i + 1) % n], p3 = pts[(i + 2) % n], u = 1 - t
        let c1 = V(p1.x + (p2.x - p0.x) / 6, p1.y + (p2.y - p0.y) / 6), c2 = V(p2.x - (p3.x - p1.x) / 6, p2.y - (p3.y - p1.y) / 6)
        let a = u * u * u, b = 3 * u * u * t, c = 3 * u * t * t, d = t * t * t
        return V(a * p1.x + b * c1.x + c * c2.x + d * p2.x, a * p1.y + b * c1.y + c * c2.y + d * p2.y)
    }

    // MARK: Shared parts

    /// The tail's outline. `grow` widens it (for a knock-out gap) and `from` drops the first
    /// segments, so a gap can start where the tail leaves the body.
    /// With `floorY` the tail lies on the ground at its full thickness instead of sinking into it.
    static func tailPts(_ tl: Tail, _ ph: CGFloat, _ amp: CGFloat, from: Int = 0, grow: CGFloat = 0, floorY: CGFloat? = nil) -> [V] {
        let n = tl.w.count - 1, seg = tl.len / CGFloat(n)
        var p = tl.at, C = [p], D: [V] = []
        for i in 0..<n {
            let f = (CGFloat(i) + 0.5) / CGFloat(n)
            let wave = sin(tau * ph * tl.freq - CGFloat(i) * tl.lag + tl.ph0) * (0.35 + 0.65 * f)
            let t = tl.ang + tl.curl * f + tl.amp * amp * wave
            let d = V(-cos(t), -sin(t))
            p = V(p.x + d.x * seg, p.y + d.y * seg)
            C.append(p); D.append(d)
        }
        if let fy = floorY {
            for i in 1...n {
                let lowest: CGFloat = fy - tl.w[i] - grow
                C[i].y = min(C[i].y, lowest)
            }
            D = (0..<n).map { i -> V in (C[i + 1] - C[i]).unit }
        }
        var L: [V] = [], R: [V] = []
        for i in 0...n {
            let dj = i == 0 ? D[0] : (i == n ? D[n - 1] : (D[i - 1] + D[i]).unit)
            let w = tl.w[i] + grow
            L.append(V(C[i].x - dj.y * w, C[i].y + dj.x * w))
            R.append(V(C[i].x + dj.y * w, C[i].y - dj.x * w))
        }
        let dn = D[n - 1], wn = tl.w[n] + grow
        L.append(V(C[n].x + dn.x * (wn + 0.5), C[n].y + dn.y * (wn + 0.5), tl.sharp))
        if from > 0 { return Array(L[from...]) + Array(R[from...].reversed()) }
        // The root closes in a wedge buried in the body, so the tail grows out of the croup.
        let root = V(C[0].x - D[0].x * tl.w[0] * 1.8, C[0].y - D[0].y * tl.w[0] * 1.8)
        return L + R.reversed() + [root]
    }

    struct NeckHead { let HW: (V) -> V; let A: V, poll: V, crest: V, n1: V }

    static func neckHead(_ sc: Scene, _ sp: Spec, _ T: (V) -> V, _ hAng: CGFloat, _ ph: CGFloat, _ amp: CGFloat, _ pf: CGFloat,
                         at: V? = nil, asleep: Bool = false, earsBack: CGFloat = 0) -> NeckHead {
        let hd = sp.head, piv = at ?? T(hd.at)
        let HW: (V) -> V = { p in p.rot(hAng) + piv }
        let A = T(sp.neck.a), B = T(sp.neck.b), poll = HW(hd.poll), thr = HW(hd.throat)
        let v1 = poll - A, n1 = V(v1.y, -v1.x).unit, crest = mid(A, poll) + n1 * sp.neck.arch
        let v2 = B - thr, n2 = V(v2.y, -v2.x).unit, dew = mid(thr, B) + n2 * sp.neck.dew
        sc.spline([A, crest, poll, thr, dew, B])
        if let rf = sp.neck.ruff {
            let dir = v2.unit
            for i in 1...rf.n {
                let t = CGFloat(i) / CGFloat(rf.n + 1)
                let q = thr + v2 * t + n2 * (sp.neck.dew * 4 * t * (1 - t) - 0.6)
                let sway = 0.6 * amp * sin(tau * ph * pf - CGFloat(i))
                let tip = q + n2 * rf.len + dir * (rf.len * 0.8 + sway)
                sc.spline([q - dir * 1.7, V(tip.x, tip.y, true), q + dir * 1.7], .fur)
            }
        }
        sc.spline(hd.pts.map(HW))
        let eb = hd.earBounce * amp * sin(tau * ph * pf - 1.2) - earsBack
        for (ei, e) in hd.ears.enumerated() {
            let base = e[0]
            let bend: (V) -> V = { p in (p - base).rot(eb) + base }
            let pts = e.map(bend)
            if let off = hd.farEar { sc.spline(pts.map { HW($0 + off) }, .far) }
            sc.spline(pts.map(HW))
            if ei < hd.earInner.count { sc.hole(hd.earInner[ei].map { HW(bend($0)) }, tone: true) }
        }
        for w in hd.whiskers {
            let tip = V(w.0.x + cos(w.1) * w.2, w.0.y + sin(w.1) * w.2)
            sc.cap(HW(w.0), HW(tip), 0.3, 0.14, .top)
        }
        if let eye = hd.eye {
            if asleep {
                sc.hole(lid(eye.0, eye.1).map(HW))
            } else {
                sc.dot(HW(eye.0), eye.1)
            }
        }
        sc.anchor = HW(V(0, -7))
        return NeckHead(HW: HW, A: A, poll: poll, crest: crest, n1: n1)
    }

    /// A mane that flows back along the crest of the neck in soft locks.
    static func mane(_ sc: Scene, _ w0: CGFloat, _ nh: NeckHead, _ ph: CGFloat, _ amp: CGFloat) {
        let A = nh.A, poll = nh.poll, crest = nh.crest, n1 = nh.n1, N = 7
        let cc = V(2 * crest.x - (A.x + poll.x) / 2, 2 * crest.y - (A.y + poll.y) / 2)
        func Q(_ t: CGFloat) -> V {
            let u = 1 - t, a = u * u, b = 2 * t * u, c = t * t
            return V(a * poll.x + b * cc.x + c * A.x, a * poll.y + b * cc.y + c * A.y)
        }
        var M: [V] = []
        for i in 0...N { let q = Q(CGFloat(i) / CGFloat(N)); M.append(q - n1 * 2.5) }
        let back = (A - poll).unit
        for i in stride(from: N, through: 0, by: -1) {
            let t = CGFloat(i) / CGFloat(N), q2 = Q(t)
            let w = w0 * (0.55 + 0.45 * sin(.pi * min(1, 0.1 + t)))
            let fl = 0.7 * amp * sin(tau * ph * 2 - CGFloat(i) * 0.8), sw = w * 0.9 + amp * 1.5
            M.append(q2 + n1 * (w + fl) + back * sw - V(amp, 0))
            if i > 0 {
                let q3 = Q((CGFloat(i) - 0.5) / CGFloat(N))
                M.append(q3 + n1 * (w * 0.72) + back * (sw * 0.5))
            }
        }
        sc.spline(M, .fur)
    }

    /// Exercise wheel: rim on the near side, spokes and stand on the far side.
    /// It turns exactly one spoke per stride, so any frame count loops cleanly.
    static func wheel(_ sc: Scene, _ w: Wheel, _ ph: CGFloat, _ floor: CGFloat) {
        let c = V(w.x, floor - w.r), n = w.spokes, a0 = -tau * ph / CGFloat(n)
        sc.ring(c, w.r + w.t, w.r, .top)
        for i in 0..<n {
            let a = a0 + tau * CGFloat(i) / CGFloat(n)
            sc.cap(c, V(c.x + cos(a) * (w.r + 0.5), c.y + sin(a) * (w.r + 0.5)), 0.75, 0.55, .far)
        }
        sc.spline(circlePts(c, 3, 12), .far)
        let base = floor + w.t + 7
        sc.cap(c, V(c.x - w.r * 0.6, base), 1.5, 1.7, .far)
        sc.cap(c, V(c.x + w.r * 0.6, base), 1.5, 1.7, .far)
        sc.cap(V(c.x - w.r * 0.85, base), V(c.x + w.r * 0.85, base), 1.6, 1.6, .far)
    }

    // MARK: Body plans

    static func build(_ sp: Spec, _ ph: CGFloat, _ amp: CGFloat) -> Built {
        switch sp.plan {
        case .quad: return quad(sp, ph, amp)
        case .biped: return biped(sp, ph, amp)
        case .penguin: return penguin(ph, amp)
        case .bird: return bird(ph, amp)
        }
    }

    static func quad(_ sp: Spec, _ ph: CGFloat, _ amp: CGFloat) -> Built {
        let G = gaits[sp.gait] ?? gaits["gallop"]!
        let sc = Scene()
        var paws: [CGFloat] = []
        let flex = sp.flex * amp * cos(tau * (ph - G.flexAt))
        let pitch = -sp.pitch * amp * cos(tau * G.pf * (ph - G.pitchAt))
        let la = amp * sp.legAmp, span = sp.span
        let T: (V) -> V = { p in p.rot(flex * clamp(p.x / span, -1, 1)).rot(pitch) }
        func leg(_ base: V, _ keys: [Key], _ rest: [CGFloat], _ lens: [CGFloat], _ rad: [CGFloat], _ off: CGFloat, _ l: Layer, _ k: CGFloat) {
            let a = sample(keys, ph - off)
            var ang = (0..<4).map { rest[$0] + (a[$0] - rest[$0]) * la }
            if sp.hoof { ang[3] = ang[2] + 0.45 }
            var pts = [base], p = base
            for i in 0..<4 { p = V(p.x + sin(ang[i]) * lens[i], p.y + cos(ang[i]) * lens[i]); pts.append(p) }
            for i in 0..<4 { sc.cap(pts[i], pts[i + 1], rad[i] * k, rad[i + 1] * k, l) }
            paws.append(max(pts[3].y + rad[3] * k, pts[4].y + rad[4] * k))
        }
        leg(T(sp.S + sp.farOff), G.front, G.restF, sp.fl, sp.fr, G.ff, .far, 0.9)
        leg(T(sp.H + sp.farOff), G.hind, G.restH, sp.hl, sp.hr, G.fh, .far, 0.9)
        leg(T(sp.S), G.front, G.restF, sp.fl, sp.fr, G.nf, .near, 1)
        leg(T(sp.H), G.hind, G.restH, sp.hl, sp.hr, G.nh, .near, 1)
        sc.spline(sp.torso.map(T))
        if let tl = sp.tail {
            sc.spline(tailPts(tl, ph, amp).map(T))
            for st in tl.strands { sc.spline(tailPts(st, ph, amp).map(T)) }
        }
        let hAng = sp.head.ang + pitch * 0.3 + 0.04 * amp * sin(tau * G.pf * (ph - G.pitchAt) - 0.6)
        let nh = neckHead(sc, sp, T, hAng, ph, amp, G.pf)
        if let w = sp.mane { mane(sc, w, nh, ph, amp) }
        sp.deco?(sc, T, nh.HW)
        let g0 = softMax(paws), lift = sp.lift * amp * bump(ph, G.liftAt)
        if let w = sp.wheel { wheel(sc, w, ph, g0 + lift) }
        return Built(scene: sc, dy: -g0 - lift)
    }

    /// Extra controls for the two-legged runner: standing still, rearing back for a roar.
    struct BX {
        var still = false
        var pitchUp: CGFloat = 0, neckUp: CGFloat = 0, headUp: CGFloat = 0
        var jaw: CGFloat? = nil
        var roar: CGFloat = 0, arms: CGFloat = 0, waveT: CGFloat = 0
    }

    static func biped(_ sp: Spec, _ ph: CGFloat, _ amp: CGFloat, _ x: BX = BX()) -> Built {
        let sc = Scene()
        var paws: [CGFloat] = []
        let load = clamp((amp - 0.5) / 0.5, 0, 1), legAmp = x.still ? 0 : amp
        let pitch = -sp.pitch * legAmp * cos(tau * 2 * (ph - 0.1)) - x.pitchUp
        let T: (V) -> V = { $0.rot(pitch) }
        func leg(_ base: V, _ off: CGFloat, _ l: Layer, _ k: CGFloat) {
            let a = sample(strideKeys, ph - off)
            let ang = (0..<4).map { strideRest[$0] + (a[$0] - strideRest[$0]) * legAmp }
            var pts = [base], p = base
            for i in 0..<4 { p = V(p.x + sin(ang[i]) * sp.ll[i], p.y + cos(ang[i]) * sp.ll[i]); pts.append(p) }
            for i in 0..<4 { sc.cap(pts[i], pts[i + 1], sp.lr[i] * k, sp.lr[i + 1] * k, l) }
            paws.append(max(pts[3].y + sp.lr[3] * k, pts[4].y + sp.lr[4] * k))
        }
        leg(T(sp.H + sp.farOff), 0.5, .far, 0.9)
        leg(T(sp.H), 0, .near, 1)
        sc.spline(sp.torso.map(T))
        if let tl = sp.tail { sc.spline(tailPts(tl, ph * 2, amp).map(T)) }
        let nb = mid(sp.neck.a, sp.neck.b)
        let at = T(nb) + (sp.head.at - nb).rot(-x.neckUp)
        let hAng = sp.head.ang + pitch * 0.3 + 0.04 * legAmp * sin(tau * 2 * ph) - x.headUp
        let nh = neckHead(sc, sp, T, hAng, ph, amp, 2, at: at)
        // The jaw drops open as the load climbs: a roar at full tilt.
        let jo = x.jaw ?? (0.05 + 0.22 * clamp((load - 0.45) / 0.4, 0, 1) + 0.03 * sin(tau * 2 * ph)), jp = sp.jawPiv
        sc.spline(sp.jaw.map { nh.HW(($0 - jp).rot(jo) + jp) })
        for x in [CGFloat(11), 14.5, 18] { sc.spline([V(x - 0.7, 0.6), V(x, 2.6, true), V(x + 0.7, 0.6)].map(nh.HW), .fur) }
        if x.roar > 0 { waves(sc, from: nh.HW(V(22, 1.5)), dir: hAng + jo * 0.5, t: x.waveT, strength: x.roar, size: 9) }
        func arm(_ at: V, _ l: Layer, _ k: CGFloat) {
            let a1 = 0.55 + 0.25 * legAmp * sin(tau * 2 * ph) + 0.9 * x.arms, a2 = 1.6 + 0.25 * legAmp * sin(tau * 2 * ph + 1) + 0.6 * x.arms
            let e = V(at.x + sin(a1) * 5, at.y + cos(a1) * 5), h = V(e.x + sin(a2) * 4.5, e.y + cos(a2) * 4.5)
            sc.cap(at, e, 2.4 * k, 1.7 * k, l)
            sc.cap(e, h, 1.7 * k, 1.2 * k, l)
            sc.cap(h, V(h.x + sin(a2 - 0.6) * 2, h.y + cos(a2 - 0.6) * 2), 0.9 * k, 0.45 * k, l)
        }
        arm(T(sp.arm + V(-1.2, -1.5)), .far, 0.9)
        arm(T(sp.arm), .near, 1)
        return Built(scene: sc, dy: -softMax(paws) - sp.lift * legAmp * bump(ph, [0.46, 0.96]))
    }

    /// Sound waves rolling out from `from` (a howl, a roar), one after another.
    static func waves(_ sc: Scene, from nose: V, dir: CGFloat, t: CGFloat, strength: CGFloat, size: CGFloat) {
        for i in 0..<2 {
            let phase = (t * 3 + CGFloat(i) * 0.5).truncatingRemainder(dividingBy: 1)
            let rr = size * (0.6 + 1.6 * phase)
            let arc = (0...6).map { j -> V in
                let a = dir - 0.55 + 1.1 * CGFloat(j) / 6
                return nose + V(cos(a), sin(a)) * rr
            }
            sc.stroke(arc, size * 0.2 * strength * (1 - 0.5 * phase))
        }
    }

    /// A closed eye: a thin lid line curving down.
    static func lid(_ c: V, _ r: CGFloat) -> [V] {
        [V(c.x - r * 1.2, c.y - r * 0.15, true), V(c.x, c.y + r * 0.7), V(c.x + r * 1.2, c.y - r * 0.15, true), V(c.x, c.y + r * 0.1)]
    }

    static let penguinBody = P([[-4, -2.5], [-9.5, -5], [-12, -13], [-11.5, -24], [-8.5, -32], [-4.5, -38], [0.5, -40.5], [5.5, -39.5],
                                [8.8, -36.5], [9.8, -32.5], [9.2, -28], [11, -20.5], [12.2, -12], [10.5, -5], [5, -2.5]])
    static let penguinTail = P([[-9, -6], [-14, -2.5, 1], [-7.5, -3.2]])
    static let penguinBeak = P([[8.6, -37], [15, -35.6, 1], [9.4, -33.6]])
    static let penguinBelly = P([[6, -30.5], [8.8, -25], [10.2, -18], [10.6, -10], [8.6, -5], [4, -3.6], [2, -9], [1.6, -18], [2.8, -26]])
    static let flipper = P([[-1.8, 0], [-2.9, 6], [-2.9, 12], [-0.9, 16], [1.3, 12], [2.3, 6], [1.9, 0]])
    static let flipperGap = P([[-2.6, -0.8], [-3.65, 6], [-3.65, 12.1], [-0.9, 16.9], [2.05, 12.1], [3.05, 6], [2.65, -0.8]])

    /// Extra controls for the penguin: flipper angle, belly-sliding, hopping, beak, sleep.
    struct PX {
        var flipper: CGFloat? = nil
        var belly: CGFloat = 0, hop: CGFloat = 0, beakDown: CGFloat = 0, breath: CGFloat = 0
        var asleep = false
    }

    static func penguin(_ ph: CGFloat, _ amp: CGFloat, _ x: PX = PX()) -> Built {
        let sc = Scene()
        let s1 = sin(tau * ph), lean = 0.06 * amp * s1, bob = -1.3 * amp * abs(s1) - x.hop
        let T: (V) -> V = { p in let q = p.rot(lean); return V(q.x, q.y * (1 + 0.02 * x.breath) + bob, p.c) }
        func foot(_ off: CGFloat, _ l: Layer, _ k: CGFloat) {
            let u = ph + off, fx = -3.2 * amp * cos(tau * u), lift = 1.8 * amp * max(0, sin(tau * u)) + x.hop
            sc.cap(T(V(fx * 0.3 - 2.5, -6)), V(fx - 0.6, -2.4 - lift), 2.6 * k, 1.9 * k, l)
            sc.cap(V(fx - 2, -1.7 - lift), V(fx + 4.2, -1.3 - lift * 0.5), 1.7 * k, 1.3 * k, l)
        }
        foot(0.5, .far, 0.92)
        foot(0, .near, 1)
        let fa = x.flipper ?? (0.3 + 0.14 * amp * sin(tau * ph * 2))
        sc.spline(flipper.map { T($0.rot(fa + 0.35) + V(-4, -28)) }, .far)
        sc.spline(penguinBody.map(T))
        sc.spline(penguinTail.map(T))
        let beakRoot = V(9, -35.3)
        sc.spline(penguinBeak.map { T(($0 - beakRoot).rot(x.beakDown) + beakRoot) })
        if x.asleep { sc.hole(lid(V(5.4, -35.2), 1.3).map(T)) } else { sc.dot(T(V(5.4, -35.2)), 1.3) }
        sc.hole(penguinBelly.map(T), tone: true)
        // The near flipper sits on the body, separated from it by a knock-out gap.
        sc.hole(flipperGap.map { T($0.rot(fa) + V(-2, -27)) })
        sc.spline(flipper.map { T($0.rot(fa) + V(-2, -27)) }, .top)
        sc.anchor = T(V(1, -40))
        if x.belly > 0 {
            // Tipped forward onto the belly, then rested on the ground.
            let c = V(0, -18)
            sc.mapPoints { ($0 - c).rot(x.belly * 1.45) + c }
            return Built(scene: sc, dy: -sc.lowest)
        }
        return Built(scene: sc, dy: 0)
    }

    static let wingShape = P([[6, 0], [9, 5], [6, 11], [-2, 18], [-14, 25, 1], [-9, 20], [-15, 21.5, 1], [-8, 16], [-12, 16, 1],
                              [-5, 12], [-7, 7], [-6, 2], [-4, 0]])
    static let birdBody = P([[14, -1], [11, -3.6], [5, -4.6], [-4, -3.8], [-12, -1.8], [-16, -0.4], [-12, 2], [-4, 3.6], [5, 4.2], [11, 2.6]])
    static let birdHead = P([[-3, -3], [1, -4.6], [5, -3.6], [7.2, -1.4], [7, 1], [4, 2.8], [-1, 3.2]])
    static let birdBeak = P([[6.6, -1.7], [10.8, -0.3, 1], [6.6, 1]])
    static let birdTail = P([[-13, -1.6], [-22, -3], [-31, -5.5, 1], [-24, -1.2], [-30, 3.2, 1], [-21, 1.8], [-13, 1.6]])

    /// Extra controls for the swallow: height, pitch, folded wings, a roll, sleep.
    struct BrX {
        var y: CGFloat = 0, pitch: CGFloat = 0, roll: CGFloat = 0
        var folded = false, asleep = false, perched = false
        var puff: CGFloat = 1, tailLift: CGFloat = 0
    }

    static let foldedWing = P([[7, -2.5], [2, -4.2], [-8, -3.8], [-20, -2.2, 1], [-12, -0.2], [-2, 1.6], [5, 1.2]])
    static let foldedGap = P([[8.4, -3.4], [2, -5.4], [-8.2, -5], [-22, -2.4, 1], [-12.2, 0.9], [-2, 2.8], [6.2, 2.4]])

    static func bird(_ ph: CGFloat, _ amp: CGFloat, _ x: BrX = BrX()) -> Built {
        // A bird always beats its wings fully; load only changes how fast (the stride rate).
        let sc = Scene()
        let th = 1.1 * cos(tau * ph)
        let fold = 1 - 0.34 * max(0, sin(tau * (ph - 0.5)))
        let bob = x.folded ? 0 : 2.4 * cos(tau * ph + 0.6)
        let pitch = (x.folded ? 0 : 0.05 * sin(tau * ph)) + x.pitch
        let T: (V) -> V = { p in let q = (p * x.puff).rot(pitch); return V(q.x, q.y + bob + x.y, p.c) }
        // Wings beat in a vertical plane: seen from the side they foreshorten through level,
        // and fold back on the upstroke.
        func wing(_ root: V, _ l: Layer, _ dth: CGFloat) {
            let sn = sin(th + dth), cs = cos(th + dth)
            sc.spline(wingShape.map { p in
                let s = p.y * fold
                return T(V(root.x + p.x - (1 - fold) * p.y * 0.9, root.y - s * sn + s * 0.1 * cs, p.c))
            }, l)
        }
        if !x.folded { wing(V(2, -4), .far, 0.1) }
        sc.spline(birdBody.map(T))
        let tw = 0.06 * sin(tau * ph + 1) - x.tailLift, tailRoot = V(-13, 0)
        sc.spline(birdTail.map { T(($0 - tailRoot).rot(tw) + tailRoot) })
        let hp = T(V(12.5, x.asleep ? -0.6 : -2)), ha = -pitch * 0.8 + (x.asleep ? 0.25 : 0)
        let HW: (V) -> V = { p in (p * x.puff).rot(ha) + hp }
        sc.spline(birdHead.map(HW))
        sc.spline(birdBeak.map(HW))
        if x.asleep { sc.hole(lid(V(3.4, -1.2), 1.05).map(HW)) } else { sc.dot(HW(V(3.4, -1.2)), 1.05) }
        if x.perched {
            // Two short legs straight down to little forward-pointing feet.
            for (off, l, k) in [(V(-1.2, -0.4), Layer.far, CGFloat(0.9)), (V(0, 0), Layer.near, CGFloat(1))] {
                let hip = T(V(1.5, 2.8) + off), foot = hip + V(0.6, 5)
                sc.cap(hip, foot, 0.8 * k, 0.5 * k, l)
                sc.cap(foot, foot + V(2.6, 0.2), 0.5 * k, 0.35 * k, l)
            }
        }
        if x.folded {
            // Folded along the back, set off from the body by a knock-out gap.
            sc.hole(foldedGap.map(T))
            sc.spline(foldedWing.map(T), .top)
        } else {
            wing(V(1, -2.5), .near, 0)
        }
        sc.anchor = HW(V(1, -5))
        if x.roll != 0 { let c = V(0, -6); sc.mapPoints { ($0 - c).rot(x.roll) + c } }
        return Built(scene: sc, dy: 0)
    }

    // MARK: Naps

    /// loaf: paws tucked, head bowed, tail wrapped round. chinDown: sphinx with the chin on the
    /// paws. headUp: sphinx, head held up. curl: curled up, brush wrapped round the front.
    /// sploot: belly flat, hind legs stretched out behind.
    /// ball: curled up tight (a hamster in its wheel).
    enum NapPose { case loaf, chinDown, headUp, curl, sploot, ball }

    static let napPoses: [String: NapPose] = ["cat": .loaf, "dog": .chinDown, "corgi": .sploot, "fox": .curl, "wolf": .curl,
                                              "cheetah": .headUp, "bunny": .loaf, "hamster": .ball]
    /// Ears laid back along the body while asleep (a rabbit's).
    static let napEarsBack: [String: CGFloat] = ["bunny": 0.95]

    /// Whether `s` naps on the rig.
    public static func supportsNap(_ s: Species) -> Bool { specs[s.id] != nil }

    /// `count` frames of one breath, at the same scale and ground line as the run, centred in
    /// the canvas (and shrunk only if a long sleeper would not fit).
    public static func naps(_ s: Species, count: Int) -> [SpriteFrame] {
        guard let sp = specs[s.id], count > 0 else { return [] }
        let built = (0..<count).map { napBuilt(s, sp, CGFloat($0) / CGFloat(count)) }
        let fit = centred(built, scale: Fit(sp).s)
        return built.enumerated().map { fit.frame($0.element, ph: CGFloat($0.offset) / CGFloat(count), lines: false) }
    }

    /// A fit at the run's scale (shrunk only if needed), centred in the canvas, on the ground.
    static func centred(_ built: [Built], scale: CGFloat) -> Fit {
        var lo = CGPoint(x: CGFloat.infinity, y: CGFloat.infinity), hi = CGPoint(x: -CGFloat.infinity, y: -CGFloat.infinity)
        for o in built { o.scene.forEachPoint { x, y in
            lo = CGPoint(x: min(lo.x, x), y: min(lo.y, y + o.dy)); hi = CGPoint(x: max(hi.x, x), y: max(hi.y, y + o.dy))
        } }
        let canvas = RunnerSprite.canvas, ground: CGFloat = 0.35
        let below = max(0, hi.y), w = hi.x - lo.x, h = below - lo.y
        let k = min(1, (canvas.width - 1) / (w * scale), (canvas.height - ground - 0.3) / (h * scale))
        let sc = scale * k
        return Fit(s: sc, tx: (canvas.width - w * sc) / 2 - lo.x * sc, ty: ground + below * sc, height: h * sc)
    }

    // MARK: Standing still

    /// The animal standing at rest (for the animal picker): every foot planted, spine straight,
    /// tail and ears still, eyes open. A gait at zero stride is exactly its rest pose; the rabbit
    /// sits in its crouch, the hamster stands in its wheel and the swallow perches, wings folded.
    public static func standing(_ s: Species) -> SpriteFrame? {
        guard let sp = specs[s.id] else { return nil }
        let b: Built
        if sp.plan == .bird {
            var x = BrX()
            // Perched upright, nose up, wings folded, forked tail hanging down.
            x.folded = true; x.perched = true; x.pitch = -0.5; x.tailLift = -0.1
            b = bird(0, 1, x)
        } else {
            b = build(sp, 0, 0)
        }
        // Rest on the lowest point, not the smoothed paw height used while running.
        let still = Built(scene: b.scene, dy: -b.scene.lowest)
        return centred([still], scale: Fit(sp).s).frame(still, ph: 0, lines: false)
    }

    static func nap(_ sp: Spec, _ pose: NapPose, _ ph: CGFloat) -> Built {
        let sc = Scene()
        let breath = sin(tau * ph)
        // Spine curl and how much the body bunches up.
        let (curl, squash): (CGFloat, CGFloat) = {
            switch pose {
            case .loaf: return (0.32, 0.8)
            case .chinDown, .headUp: return (0.03, 1)
            case .curl: return (0.4, 0.8)
            case .sploot: return (0, 1)
            case .ball: return (0.55, 0.72)
            }
        }()
        let span = sp.span
        let Tb: (V) -> V = { p in let q = V(p.x * squash, p.y, p.c); return q.rot(curl * clamp(q.x / span, -1, 1)) }
        // The belly rests on the ground; breathing lifts the back.
        let G = sp.torso.map { Tb($0).y }.max() ?? 0
        let T: (V) -> V = { p in let q = Tb(p); return V(q.x, G + (q.y - G) * (1 + 0.035 * breath), q.c) }

        // Legs fold flat along the ground. Front: elbow down behind the shoulder, then the
        // forearm reaches forward (or tucks back under the chest).
        func front(_ base: V, _ l: Layer, _ k: CGFloat, tuck: Bool) {
            let len = sp.fl, r = sp.fr.map { $0 * k }, dir: CGFloat = tuck ? -1 : 1
            let a1 = -acos(clamp((G - r[1] - base.y) / len[0], -1, 1))
            let e = V(base.x + sin(a1) * len[0], min(G - r[1], base.y + len[0]))
            let w = V(e.x + dir * len[1], G - r[2]), p = V(w.x + dir * len[2], G - r[3]), t = V(p.x + dir * len[3], G - r[4])
            sc.cap(base, e, r[0], r[1], l); sc.cap(e, w, r[1], r[2], l); sc.cap(w, p, r[2], r[3], l); sc.cap(p, t, r[3], r[4], l)
        }
        // Hind: knee forward under the belly, hock back on the ground, foot forward beside the haunch;
        // or, splooting, the whole leg stretched out flat behind.
        func hind(_ base: V, _ l: Layer, _ k: CGFloat, splay: Bool) {
            let len = sp.hl, r = sp.hr.map { $0 * k }
            if splay {
                let kn = V(base.x - len[0] * 0.9, G - r[1]), hk = V(kn.x - len[1], G - r[2])
                let p = V(hk.x - len[2], G - r[3]), t = V(p.x - len[3], G - r[4])
                sc.cap(base, kn, r[0], r[1], l); sc.cap(kn, hk, r[1], r[2], l); sc.cap(hk, p, r[2], r[3], l); sc.cap(p, t, r[3], r[4], l)
                return
            }
            let a1 = acos(clamp((G - r[1] - base.y) / len[0], -1, 1))
            let kn = V(base.x + sin(a1) * len[0], min(G - r[1], base.y + len[0]))
            let hk = V(kn.x - len[1] * 0.95, G - r[2]), p = V(hk.x + len[2], G - r[3]), t = V(p.x + len[3], G - r[4])
            sc.cap(base, kn, r[0], r[1], l); sc.cap(kn, hk, r[1], r[2], l); sc.cap(hk, p, r[2], r[3], l); sc.cap(p, t, r[3], r[4], l)
        }
        let tucked = pose == .loaf || pose == .curl || pose == .ball
        front(T(sp.S + sp.farOff), .far, 0.9, tuck: tucked)
        hind(T(sp.H + sp.farOff), .far, 0.9, splay: pose == .sploot)
        front(T(sp.S), .near, 1, tuck: tucked)
        hind(T(sp.H), .near, 1, splay: pose == .sploot)
        sc.spline(sp.torso.map(T))

        // Head: where it rests, and how it is tilted.
        let hd = sp.head
        let hAng = hd.ang + (pose == .headUp ? 0.12 : pose == .loaf ? 0.22 : pose == .ball ? 0.6 : 0.3)
        let headBottom = hd.pts.map { $0.rot(hAng).y }.max() ?? 0
        let paws = 2 * sp.fr[3]
        var at: V
        switch pose {
        case .headUp:
            at = T(hd.at + V(-3, 7)) + V(0, -0.3 * breath)
        case .chinDown, .sploot:
            // Chin on the front paws.
            let shoulder = T(sp.S)
            at = V(shoulder.x + (Tb(hd.at).x - shoulder.x) * 0.85, G - paws - headBottom + 0.6)
        case .loaf:
            at = T(hd.at + V(-4, 0.5)) + V(0, -0.25 * breath)
        case .curl:
            at = V(Tb(hd.at).x - 4, G - headBottom)
        case .ball:
            at = T(hd.at + V(-6, 6))
        }
        let nh = neckHead(sc, sp, T, hAng, ph, 0.3, 1, at: at, asleep: true, earsBack: napEarsBack[sp.id] ?? 0)
        if let w = sp.mane { mane(sc, w, nh, ph, 0.2) }
        sp.deco?(sc, T, nh.HW)

        // Tail, laid out in place from its root: along the ground behind, or wrapped round the
        // front over the paws, set off from the body by a knock-out gap.
        if let tl = sp.tail, tl.len < 8 {
            sc.spline(tailPts(tl, ph, 0.3).map(T))
        } else if var tl = sp.tail {
            tl.amp = 0.06
            tl.at = T(tl.at)
            switch pose {
            case .headUp:
                tl.ang = -0.75; tl.curl = 1.5
                sc.spline(tailPts(tl, ph, 1, floorY: G))
            case .chinDown:
                tl.ang = -0.75; tl.curl = 0.8
                sc.spline(tailPts(tl, ph, 1, floorY: G))
            case .sploot:
                tl.ang = 0.6; tl.curl = 0.35
                sc.spline(tailPts(tl, ph, 1))
            case .loaf, .curl, .ball:
                tl.len *= pose == .loaf ? 1.3 : 1.5
                tl.ang = -1.25; tl.curl = -2.0
                sc.hole(tailPts(tl, ph, 1, from: 2, grow: 1.1, floorY: G))
                sc.spline(tailPts(tl, ph, 1, floorY: G), .top)
            }
        }
        if let w = sp.wheel { wheel(sc, w, 0, G) }
        return Built(scene: sc, dy: -G)
    }

    // MARK: Fitting into the canvas

    /// Maps model space into the canvas (y up), sized so the whole stride at full length fits.
    struct Fit {
        let s: CGFloat, tx: CGFloat, ty: CGFloat, height: CGFloat

        init(s: CGFloat, tx: CGFloat, ty: CGFloat, height: CGFloat) { self.s = s; self.tx = tx; self.ty = ty; self.height = height }

        init(_ sp: Spec) {
            var lo = CGPoint(x: CGFloat.infinity, y: CGFloat.infinity), hi = CGPoint(x: -CGFloat.infinity, y: -CGFloat.infinity)
            func grow(_ x: CGFloat, _ y: CGFloat) {
                lo = CGPoint(x: min(lo.x, x), y: min(lo.y, y)); hi = CGPoint(x: max(hi.x, x), y: max(hi.y, y))
            }
            for i in 0..<24 {
                let o = Rig.build(sp, CGFloat(i) / 24, 1)
                for it in o.scene.items {
                    switch it {
                    case let .spline(p, _): for v in p { grow(v.x, v.y + o.dy) }
                    case let .cap(a, b, ra, rb, _):
                        grow(a.x - ra, a.y - ra + o.dy); grow(a.x + ra, a.y + ra + o.dy)
                        grow(b.x - rb, b.y - rb + o.dy); grow(b.x + rb, b.y + rb + o.dy)
                    case let .ring(c, R, _, _): grow(c.x - R, c.y - R + o.dy); grow(c.x + R, c.y + R + o.dy)
                    case .hole, .dot, .stroke: break
                    }
                }
            }
            let canvas = RunnerSprite.canvas
            let reserve: CGFloat = 3.6, right: CGFloat = 0.4, ground: CGFloat = 0.35, top: CGFloat = 0.3
            let availW = canvas.width - reserve - right, availH = canvas.height - ground - top
            // Anything below the paws (a wheel stand, a wing on the downstroke) sits on the ground line.
            let below = max(0, hi.y), bw = hi.x - lo.x, bh = below - lo.y
            s = min(availW / bw, availH / bh) * 0.97
            tx = reserve + (availW - bw * s) / 2 - lo.x * s
            ty = ground + below * s
            height = bh * s
        }

        func place(_ v: V, _ dy: CGFloat) -> V { V(tx + v.x * s, ty - (v.y + dy) * s, v.c) }
        func cg(_ v: V, _ dy: CGFloat) -> CGPoint { let m = place(v, dy); return CGPoint(x: m.x, y: m.y) }

        func frame(_ o: Built, ph: CGFloat, lines: Bool) -> SpriteFrame {
            var f = SpriteFrame()
            let dy = o.dy
            func put(_ path: CGPath, _ l: Layer) {
                switch l {
                case .near: f.solid.append(path)
                case .far: f.far.append(path)
                case .fur: f.fur.append(path)
                case .top: f.top.append(path)
                }
            }
            for it in o.scene.items {
                switch it {
                case let .spline(p, l): put(Rig.spline(p.map { place($0, dy) }), l)
                case let .cap(a, b, ra, rb, l): put(Geo.capsule(cg(a, dy), ra * s, cg(b, dy), rb * s), l)
                case let .ring(c, R, r, l):
                    // One path, inner circle wound the other way: a hole under the non-zero rule.
                    let m = place(c, dy), path = CGMutablePath()
                    path.addPath(Rig.spline(circlePts(m, R * s, 28)))
                    path.addPath(Rig.spline(Array(circlePts(m, r * s, 28).reversed())))
                    put(path, l)
                case let .hole(p, tone):
                    let path = Rig.spline(p.map { place($0, dy) })
                    f.holes.append(path)
                    if tone { f.tone.append(path) }
                case let .dot(c, r, tone):
                    let path = Geo.circle(cg(c, dy), r * s)
                    f.holes.append(path)
                    if tone { f.tone.append(path) }
                case let .stroke(p, w):
                    f.accents.append(Geo.stroke(p.map { cg($0, dy) }, width: w * s))
                }
            }
            f.anchor = cg(o.scene.anchor, dy)
            if lines {
                for (k, level) in [CGFloat(0.74), 0.5, 0.27].enumerated() {
                    let u = (ph * 2 + CGFloat(k) * 0.37).truncatingRemainder(dividingBy: 1)
                    let y = 0.35 + height * level, x2 = 3.2 - u * 1.4, x1 = x2 - (0.7 + 0.9 * (1 - u))
                    f.accents.append(Geo.capsule(CGPoint(x: x1, y: y), 0.13, CGPoint(x: x2, y: y), 0.13))
                }
            }
            return f
        }
    }

    /// A smooth closed outline through `pts` (Catmull-Rom as cubic Béziers); corners stay sharp.
    static func spline(_ pts: [V]) -> CGPath {
        let n = pts.count, path = CGMutablePath()
        guard n > 2 else { return path }
        path.move(to: CGPoint(x: pts[0].x, y: pts[0].y))
        for i in 0..<n {
            let p0 = pts[(i - 1 + n) % n], p1 = pts[i], p2 = pts[(i + 1) % n], p3 = pts[(i + 2) % n]
            let k1: CGFloat = p1.c ? 0 : 1.0 / 6, k2: CGFloat = p2.c ? 0 : 1.0 / 6
            let c1 = CGPoint(x: p1.x + (p2.x - p0.x) * k1, y: p1.y + (p2.y - p0.y) * k1)
            let c2 = CGPoint(x: p2.x - (p3.x - p1.x) * k2, y: p2.y - (p3.y - p1.y) * k2)
            path.addCurve(to: CGPoint(x: p2.x, y: p2.y), control1: c1, control2: c2)
        }
        path.closeSubpath()
        return path
    }
}
