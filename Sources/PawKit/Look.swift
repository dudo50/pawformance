import CoreGraphics

/// How a four-legged animal is drawn: designed the way an illustrator would draw it, from reference
/// proportions, then animated by the rig.
///
/// The torso and the head are hand-shaped outlines; neck, legs, ears and tail are attached to them.
/// Units are arbitrary (each animal is scaled to fit the menu bar), but within one animal they're
/// consistent, roughly a tenth of its height at the withers.
struct Look: Sendable {

    // MARK: Skeleton

    /// Distance from the hip joint to the shoulder joint, standing.
    var length: CGFloat = 7.6
    var front = Limb()
    var hind = Limb()

    // MARK: Torso

    /// The body outline, counter-clockwise from the root of the tail: down the rump, along the
    /// thigh and belly, up the chest, then back along the withers and back. The hip joint is at the
    /// origin and the shoulder joint at (`length`, 0).
    var torso: [CGPoint] = []
    /// Where the throat line leaves the chest, and where the crest line meets the withers.
    var throatAt = 0
    var withersAt = 0

    /// Torso points the legs hang from: the brisket and girth (front leg), the flank and the point
    /// of the buttock (hind leg). Found from the outline: the deepest point of the chest, the
    /// rearmost point of the rump, the point behind the elbow and the point just ahead of the stifle.
    var anchors: (chest: Int, girth: Int, flank: Int, buttock: Int) {
        let under = Array(torso[0...throatAt].enumerated())
        func nearest(_ x: CGFloat) -> Int {
            under.filter { $0.element.y < 0 }.min { abs($0.element.x - x) < abs($1.element.x - x) }?.offset ?? 0
        }
        // Front of the forearm: the deepest point of the chest (the brisket).
        // (Split into steps: older compilers time out type-checking these as one expression.)
        let chestFrom: CGFloat = length * 0.55, buttockBelow: CGFloat = 1.5 * length / 7.6
        let forward = under.filter { $0.element.x > chestFrom }
        let low = under.filter { $0.element.y < buttockBelow }
        let chest = forward.min(by: { $0.element.y < $1.element.y })?.offset ?? throatAt
        let buttock = low.min(by: { $0.element.x < $1.element.x })?.offset ?? 0
        let elbowX = length - front.bones[0] * sin(0.5)
        let stifleX = hind.bones[0] * sin(0.62) * 0.7
        return (chest, nearest(elbowX - front.bones[0] * 0.15), nearest(stifleX), buttock)
    }

    // MARK: Neck and head

    var neckLength: CGFloat = 3
    /// Standing, radians above horizontal.
    var neckAngle: CGFloat = 0.75
    /// How far the crest bows out (up) and the throat bows out (down), in units.
    var crest: CGFloat = 0.3
    var throat: CGFloat = 0
    /// Visible head outline from the throatlatch, along the jaw, round the nose and back over the
    /// skull to the poll (counter-clockwise). The top of the neck is at the origin, x points along
    /// the head.
    var head: [CGPoint] = []
    /// Standing tilt of the head (radians, negative = nose down).
    var headAngle: CGFloat = -0.25
    var eye = CGPoint(x: 1, y: 0.4)
    var eyeSize: CGFloat = 0.26
    var eyeSlant: CGFloat = 0.25
    var eyeAspect: CGFloat = 0.72
    /// Corner of the mouth (for panting) and tip of the nose (for howling), in head coordinates.
    var mouth = CGPoint(x: 2.5, y: -0.6)
    var nose = CGPoint(x: 3, y: 0)
    var ear: Ear?
    /// A horse's mane: how far it stands off the crest.
    var mane: CGFloat = 0

    var tail: Tail?

    // MARK: Motion

    /// How much the spine stretches and gathers each stride (fraction of `length`).
    var spineFlex: CGFloat = 0.12
    /// Body rocking (radians).
    var pitchAmp: CGFloat = 0.1
    /// How high the body rises between footfalls (units).
    var suspension: CGFloat = 0.8
    /// How far the back arches up when the stride gathers (units).
    var arch: CGFloat = 0.8

    // MARK: Parts

    struct Limb: Sendable {
        /// Upper, middle and lower bone: upper arm, forearm, pastern in front; thigh, shin,
        /// metatarsus behind.
        var bones: [CGFloat] = [2.7, 3.0, 1.1]
        /// Half-widths (front edge, back edge) at the root, mid upper bone, middle joint (elbow or
        /// stifle), mid middle bone, lower joint (wrist or hock), mid lower bone, and its end.
        var widths: [(CGFloat, CGFloat)] = [(1.3, 1.3), (0.95, 1), (0.6, 0.85), (0.5, 0.5), (0.4, 0.42), (0.34, 0.34), (0.33, 0.33)]
        var foot = Foot.paw(length: 0.62, height: 0.36)

        /// A front leg: the upper arm stays inside the chest, the forearm comes out below the
        /// elbow with the point of the elbow behind it, then tapers to the wrist and pastern.
        static func front(_ bones: [CGFloat], upper u: CGFloat, elbow e: CGFloat, wrist w: CGFloat, pastern c: CGFloat,
                          foot: Foot) -> Limb {
            Limb(bones: bones, widths: [(u, u), (u * 0.82, u * 0.86), (e * 0.78, e * 1.12), (e * 0.66, e * 0.68),
                                        (w, w * 1.05), (c, c), (c * 0.98, c * 0.98)], foot: foot)
        }

        /// A hind leg: a thigh that's a broad wedge (the haunch), and hamstrings running down the
        /// back of the leg to the point of the hock, so the back of the leg is one smooth line.
        static func hind(_ bones: [CGFloat], thigh t: CGFloat, stifle s: CGFloat, hock h: CGFloat, cannon c: CGFloat,
                         foot: Foot) -> Limb {
            Limb(bones: bones, widths: [(t * 0.82, t), (t * 0.66, t * 0.95), (s * 0.78, s * 1.3), (s * 0.58, s * 0.98),
                                        (h * 0.72, h * 1.15), (c, c), (c * 0.98, c * 0.98)], foot: foot)
        }
    }

    enum Foot: Sendable {
        /// Toes ahead of the heel pad, as an oval `length` long.
        case paw(length: CGFloat, height: CGFloat)
        /// Fetlock, sloping pastern and hoof, `size` tall.
        case hoof(size: CGFloat)
    }

    struct Ear: Sendable {
        /// Head coordinates: back and front of the base, and the tip.
        var back: CGPoint
        var front: CGPoint
        var tip: CGPoint
        /// How much the sides bow out, and how round the tip is (0…1).
        var bulge: CGFloat = 0.14
        var round: CGFloat = 0.12
        /// The far ear, relative to the near one (head coordinates), and its extra swing back.
        var far = CGPoint(x: 0.45, y: 0)
        var farTurn: CGFloat = 0
        /// How much the ears bounce with the stride (radians).
        var bounce: CGFloat = 0.06
    }

    struct Tail: Sendable {
        var length: CGFloat
        /// Half-widths from root to tip, evenly spaced.
        var widths: [CGFloat]
        /// Carriage at the root: radians below straight back (negative = raised).
        var droop: CGFloat
        /// How much it bends along its length (positive curls the tip up).
        var curl: CGFloat
        /// How much higher it streams when running (radians).
        var lift: CGFloat = 0.5
        /// Side-to-side wave while running (radians).
        var wave: CGFloat = 0.18
    }
}

extension Look {
    static func pts(_ p: [(CGFloat, CGFloat)]) -> [CGPoint] { p.map { CGPoint(x: $0.0, y: $0.1) } }
}
