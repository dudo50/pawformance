import CoreGraphics

/// A runner: who it is, how it moves, and how it's drawn (`look`). No sprite sheets: the
/// renderer turns the drawing into a smooth, resolution-independent run cycle.
///
/// Adding an animal = adding one entry to `Species.all`. See CONTRIBUTING.md.
public struct Species: Identifiable, Hashable, Sendable, CustomStringConvertible {

    public enum Gait: String, Hashable, Sendable {
        /// Rotary gallop: cats and dogs (horses get the transverse gallop).
        case gallop
        /// A rabbit's hop: the hind legs push together, big airtime.
        case hop
        /// Diagonal pairs move together: small, busy critters.
        case trot
        /// Upright and rocking from foot to foot (penguins).
        case waddle
        /// Two-legged running stride (dinosaurs).
        case stride
        /// Flapping flight (birds).
        case flight
    }

    /// A signature move, played every minute or two (and when you click the pet).
    public enum Trick: String, Hashable, Sendable {
        /// A sudden burst of top speed with speed lines.
        case zoomies
        /// Front down, rump up, tail wagging.
        case playBow
        /// A high, arcing dive, nose first, like a fox hunting mice under snow.
        case pounce
        /// A joyful jump with a mid-air twist and kick.
        case binky
        /// Up on the hind legs, front hooves pawing the air.
        case rear
        /// Running so fast in the wheel that it goes all the way around.
        case loop
        /// A long front stretch, then a back-leg stretch.
        case stretch
        /// A big level leap, legs reaching fore and aft.
        case leap
        /// Turning around in circles, chasing its own tail.
        case spin
        /// Front down, hind hooves kicked up high.
        case buck
        /// Standing up tall on the hind legs to look around.
        case periscope
        /// Sitting up and stuffing its cheeks.
        case cheeks
        /// Sitting back, muzzle to the sky, howling.
        case howl
        /// Flopping onto the belly and sliding along.
        case toboggan
        /// Standing tall and flapping the flippers.
        case flap
        /// Head up, jaws wide, a mighty roar.
        case roar
        /// A loop-the-loop in the air.
        case barrelRoll
        /// A climb, a folded-wing dive, and a pull-out.
        case swoop
    }

    /// The kind of skeleton.
    public enum Plan: Sendable { case quadruped, biped, bird }

    public var plan: Plan {
        switch gait {
        case .waddle, .stride: return .biped
        case .flight: return .bird
        default: return .quadruped
        }
    }

    /// How the animal sleeps when the Mac is idle.
    public enum NapStyle: String, Hashable, Sendable {
        case loaf, tailWrap, curl, sploot, chinDown, standing, ball
    }

    public let id: String
    public let name: String
    public let emoji: String
    public let blurb: String

    public var gait: Gait = .gallop
    /// How the animal is drawn (four-legged animals).
    var look = Look()
    /// How folded the hind legs are when standing (rabbits sit on their haunches).
    var crouch: CGFloat = 0

    // Personality.
    /// Quirky moves done every so often, picked at random. The first is the signature move.
    public var tricks: [Trick] = [.zoomies]
    public var trick: Trick { tricks.first ?? .zoomies }
    public var napStyle: NapStyle = .loaf
    /// Load at which speed lines appear (0...1).
    public var turboAt: Double = 0.75
    /// Stride-rate multiplier: tiny legs scramble, long legs lope.
    public var paceBoost: Double = 1
    /// Tongue out when running hard.
    public var pantsWhenFast = false
    /// Runs inside a wheel of this radius (0 = no wheel).
    public var wheelRadius: CGFloat = 0
    /// One line about the animal's quirks, for contributors and reviewers.
    public var quirk = ""

    var hooves: Bool { if case .hoof = look.front.foot { return true } else { return false } }

    /// How the feet move through a stride (four-legged animals).
    var locomotion: Locomotion {
        switch gait {
        case .hop: return .hop
        case .trot: return .trot
        default: return hooves ? .horseGallop : .gallop
        }
    }

    public init(id: String, name: String, emoji: String, blurb: String, _ configure: (inout Species) -> Void = { _ in }) {
        self.id = id
        self.name = name
        self.emoji = emoji
        self.blurb = blurb
        configure(&self)
    }

    public var description: String { name }
    public static func == (a: Species, b: Species) -> Bool { a.id == b.id }
    public func hash(into h: inout Hasher) { h.combine(id) }
}

// MARK: - The animals
//
// Each one is drawn from reference proportions: a side-view torso and head traced as outlines,
// real bone lengths, and leg widths at every joint. Units are about a tenth of the height at the
// withers.

public extension Species {

    /// A domestic shorthair: small round head, upright ears set wide, a long supple body and a long
    /// tail carried out behind.
    static let cat = Species(id: "cat", name: String(localized: "Cat"), emoji: "🐈", blurb: String(localized: "The classic. Sprints, naps, judges you.")) {
        $0.look = Look(
            length: 7.4,
            front: .front([2.1, 2.3, 0.75], upper: 0.6, elbow: 0.52, wrist: 0.3, pastern: 0.26,
                          foot: .paw(length: 0.46, height: 0.3)),
            hind: .hind([2.5, 2.6, 1.5], thigh: 1.3, stifle: 0.75, hock: 0.38, cannon: 0.25,
                        foot: .paw(length: 0.5, height: 0.3)),
            torso: Look.pts([(-0.95, 1.75), (-1.5, 1.3), (-1.75, 0.55), (-1.45, -0.1), (-0.5, -0.45), (1.2, -0.75), (3.0, -0.95),
                             (4.8, -1.3), (6.4, -1.75), (7.4, -1.6), (8.05, -0.85), (8.3, 0.25),
                             (7.6, 2.25), (6.0, 2.05), (3.6, 2.0), (1.4, 2.25), (-0.1, 2.15)]),
            throatAt: 11, withersAt: 12,
            neckLength: 1.7, neckAngle: 0.55, crest: 0.15, throat: 0.05,
            head: Look.pts([(-0.45, -0.75), (0.3, -0.92), (1.35, -0.75), (1.7, -0.55), (1.95, -0.38), (2.15, -0.18),
                            (2.2, 0.0), (2.08, 0.18), (1.75, 0.4), (1.2, 0.9), (0.4, 1.15), (-0.35, 1.0)]),
            headAngle: -0.08, eye: CGPoint(x: 1.25, y: 0.45), eyeSize: 0.3, eyeSlant: 0.25, eyeAspect: 0.7,
            mouth: CGPoint(x: 1.7, y: -0.5), nose: CGPoint(x: 2.2, y: 0),
            ear: .init(back: CGPoint(x: -0.1, y: 1.0), front: CGPoint(x: 0.85, y: 1.08), tip: CGPoint(x: 0.25, y: 2.1),
                       bulge: 0.1, round: 0.12, far: CGPoint(x: 0.6, y: -0.08), farTurn: -0.12),
            tail: .init(length: 6.4, widths: [0.33, 0.3, 0.28, 0.27, 0.26, 0.24], droop: 0.05, curl: 0.45, lift: 0.2, wave: 0.2),
            spineFlex: 0.2, pitchAmp: 0.12, suspension: 0.9, arch: 0.9)
        $0.tricks = [.zoomies, .stretch, .leap]; $0.napStyle = .tailWrap
        $0.quirk = "Random zoomies, long stretches and big leaps. Naps with its tail wrapped around its paws."
    }

    /// A German Shepherd: big upright ears, a long wedge muzzle, a sloping topline, deep chest,
    /// angulated hind legs and a bushy tail carried low.
    static let dog = Species(id: "dog", name: String(localized: "Dog"), emoji: "🐕", blurb: String(localized: "A loyal German Shepherd: ears up, tail out, all heart.")) {
        $0.look = Look(
            length: 7.6,
            front: .front([2.7, 3.0, 1.1], upper: 0.8, elbow: 0.68, wrist: 0.38, pastern: 0.32,
                          foot: .paw(length: 0.62, height: 0.36)),
            hind: .hind([3.2, 3.4, 1.9], thigh: 1.7, stifle: 0.95, hock: 0.46, cannon: 0.3,
                        foot: .paw(length: 0.66, height: 0.36)),
            torso: Look.pts([(-1.15, 2.35), (-1.85, 1.75), (-2.1, 0.8), (-1.75, -0.1), (-0.6, -0.6), (1.2, -0.95),
                             (3.0, -1.05), (4.6, -1.45), (6.0, -2.0), (7.2, -2.3), (8.3, -1.75), (8.85, -0.6), (8.9, 0.5),
                             (8.0, 3.5), (6.6, 3.4), (4.2, 3.0), (2.0, 2.8), (0.5, 2.75)]),
            throatAt: 12, withersAt: 13,
            neckLength: 3.3, neckAngle: 0.8, crest: 0.35, throat: 0.1,
            head: Look.pts([(-0.7, -1.3), (0.25, -1.6), (1.6, -1.38), (3.05, -1.05), (4.0, -0.78), (4.55, -0.48),
                            (4.75, -0.1), (4.55, 0.22), (3.5, 0.4), (2.1, 0.78), (1.25, 1.3), (0.25, 1.55), (-0.75, 1.25)]),
            headAngle: -0.3, eye: CGPoint(x: 1.3, y: 0.6), eyeSize: 0.32, eyeSlant: 0.3, eyeAspect: 0.66,
            mouth: CGPoint(x: 3.5, y: -0.92), nose: CGPoint(x: 4.75, y: 0),
            ear: .init(back: CGPoint(x: -0.45, y: 1.35), front: CGPoint(x: 0.75, y: 1.5), tip: CGPoint(x: -0.05, y: 3.75),
                       bulge: 0.14, round: 0.1, far: CGPoint(x: -0.12, y: -0.12), farTurn: 0.06),
            tail: .init(length: 5.6, widths: [0.42, 0.55, 0.62, 0.6, 0.5, 0.32], droop: 1.15, curl: 0.9, lift: 0.7, wave: 0.15),
            spineFlex: 0.12, pitchAmp: 0.1, suspension: 0.8, arch: 0.8)
        $0.tricks = [.playBow, .spin, .zoomies]; $0.napStyle = .chinDown; $0.pantsWhenFast = true
        $0.quirk = "Play-bows, chases its own tail and pants when running hard. Thumps its tail in its sleep."
    }

    /// A Pembroke Welsh Corgi: long, low and deep-chested on short sturdy legs, a foxy head with big
    /// upright ears, a fluffy chest and rump and just a stub of a tail.
    static let corgi = Species(id: "corgi", name: String(localized: "Corgi"), emoji: "🐶", blurb: String(localized: "Tiny legs. Maximum effort.")) {
        $0.look = Look(
            length: 6.4,
            front: .front([1.6, 1.3, 0.55], upper: 0.62, elbow: 0.6, wrist: 0.42, pastern: 0.38,
                          foot: .paw(length: 0.6, height: 0.38)),
            hind: .hind([1.8, 1.5, 0.8], thigh: 1.15, stifle: 0.72, hock: 0.45, cannon: 0.38,
                        foot: .paw(length: 0.62, height: 0.38)),
            torso: Look.pts([(-0.9, 2.35), (-1.75, 1.95), (-2.15, 1.0), (-1.95, 0.05), (-0.8, -0.45), (1.2, -0.85), (2.8, -1.0),
                             (4.3, -1.25), (5.6, -1.45), (6.6, -1.45), (7.45, -0.9), (7.85, 0.05), (7.65, 0.95),
                             (6.6, 2.55), (4.8, 2.45), (2.8, 2.4), (1.0, 2.45), (-0.2, 2.4)]),
            throatAt: 12, withersAt: 13,
            neckLength: 2.3, neckAngle: 0.7, crest: 0.3, throat: 0.12,
            head: Look.pts([(-0.65, -1.25), (0.3, -1.42), (1.35, -1.2), (2.35, -0.85), (3.05, -0.56), (3.45, -0.3),
                            (3.55, -0.05), (3.3, 0.17), (2.45, 0.34), (1.6, 0.74), (0.9, 1.25), (0.0, 1.42), (-0.7, 1.12)]),
            headAngle: -0.2, eye: CGPoint(x: 1.45, y: 0.36), eyeSize: 0.33, eyeSlant: 0.3, eyeAspect: 0.7,
            mouth: CGPoint(x: 2.7, y: -0.85), nose: CGPoint(x: 3.5, y: 0),
            ear: .init(back: CGPoint(x: -0.3, y: 1.25), front: CGPoint(x: 0.85, y: 1.35), tip: CGPoint(x: 0.15, y: 3.35),
                       bulge: 0.14, round: 0.14, far: CGPoint(x: -0.12, y: -0.12), farTurn: 0.06),
            spineFlex: 0.08, pitchAmp: 0.07, suspension: 0.45, arch: 0.4)
        $0.tricks = [.zoomies, .spin, .playBow]; $0.napStyle = .sploot; $0.paceBoost = 1.15; $0.pantsWhenFast = true
        $0.quirk = "Tiny legs scramble faster. Frapping zoomies, tail chasing, play bows. Sleeps in a full sploot."
    }

    /// A red fox: slender and long-legged, a narrow pointed muzzle, tall ears and a huge brush.
    static let fox = Species(id: "fox", name: String(localized: "Fox"), emoji: "🦊", blurb: String(localized: "Quick, brown, and very fluffy.")) {
        $0.look = Look(
            length: 5.4,
            front: .front([2.0, 2.4, 0.9], upper: 0.6, elbow: 0.48, wrist: 0.26, pastern: 0.22,
                          foot: .paw(length: 0.42, height: 0.27)),
            hind: .hind([2.4, 2.7, 1.45], thigh: 1.15, stifle: 0.62, hock: 0.32, cannon: 0.22,
                        foot: .paw(length: 0.44, height: 0.27)),
            torso: Look.pts([(-0.85, 1.55), (-1.35, 1.05), (-1.5, 0.4), (-1.2, -0.1), (-0.4, -0.4), (0.9, -0.75), (2.0, -0.85),
                             (3.5, -1.1), (4.6, -1.55), (5.5, -1.55), (6.1, -0.95), (6.35, 0.1), (6.2, 0.75),
                             (5.5, 2.05), (4.0, 1.85), (2.4, 1.75), (1.0, 1.85), (-0.1, 1.8)]),
            throatAt: 12, withersAt: 13,
            neckLength: 2.0, neckAngle: 0.7, crest: 0.2, throat: 0.15,
            head: Look.pts([(-0.45, -0.85), (0.3, -1.0), (1.1, -0.75), (1.9, -0.45), (2.55, -0.25), (2.85, -0.08),
                            (2.88, 0.06), (2.6, 0.18), (1.9, 0.3), (1.1, 0.6), (0.4, 0.95), (-0.35, 0.85)]),
            headAngle: -0.15, eye: CGPoint(x: 1.05, y: 0.38), eyeSize: 0.24, eyeSlant: 0.4, eyeAspect: 0.6,
            mouth: CGPoint(x: 2.0, y: -0.5), nose: CGPoint(x: 2.88, y: 0),
            ear: .init(back: CGPoint(x: -0.3, y: 0.85), front: CGPoint(x: 0.55, y: 0.95), tip: CGPoint(x: -0.05, y: 2.4),
                       bulge: 0.12, round: 0.08, far: CGPoint(x: -0.1, y: -0.1), farTurn: 0.06),
            tail: .init(length: 5.5, widths: [0.45, 0.85, 1.1, 1.15, 1.0, 0.55], droop: 0.3, curl: 0.25, lift: 0.25, wave: 0.15),
            spineFlex: 0.14, pitchAmp: 0.1, suspension: 0.8, arch: 0.7)
        $0.tricks = [.pounce, .leap, .spin]; $0.napStyle = .curl
        $0.quirk = "Dives nose-first like it's hunting mice, leaps and twirls. Sleeps curled up in its tail."
    }

    /// A grey wolf: long legs, a deep narrow chest, a thick ruff round the neck, a broad head with
    /// a long strong muzzle, and a bushy tail carried low.
    static let wolf = Species(id: "wolf", name: String(localized: "Wolf"), emoji: "🐺", blurb: String(localized: "Leader of the pack.")) {
        $0.look = Look(
            length: 7.8,
            front: .front([2.9, 3.3, 1.15], upper: 0.85, elbow: 0.72, wrist: 0.42, pastern: 0.35,
                          foot: .paw(length: 0.66, height: 0.38)),
            hind: .hind([3.4, 3.6, 2.0], thigh: 1.85, stifle: 1.0, hock: 0.48, cannon: 0.33,
                        foot: .paw(length: 0.68, height: 0.38)),
            torso: Look.pts([(-1.15, 2.45), (-1.85, 1.8), (-2.1, 0.85), (-1.75, -0.1), (-0.6, -0.6), (1.2, -1.0), (2.4, -1.15),
                             (4.5, -1.55), (6.2, -2.3), (7.4, -2.6), (8.5, -1.9), (9.1, -0.6), (9.2, 0.7),
                             (8.1, 3.8), (6.5, 3.55), (4.2, 3.25), (2.0, 3.15), (0.4, 3.05)]),
            throatAt: 12, withersAt: 13,
            neckLength: 3.3, neckAngle: 0.55, crest: 0.6, throat: 0.45,
            head: Look.pts([(-0.6, -1.25), (0.3, -1.45), (1.5, -1.2), (2.8, -0.95), (3.65, -0.72), (4.15, -0.45),
                            (4.3, -0.15), (4.15, 0.12), (3.2, 0.32), (2.0, 0.6), (1.2, 1.1), (0.3, 1.35), (-0.6, 1.1)]),
            headAngle: -0.25, eye: CGPoint(x: 1.3, y: 0.55), eyeSize: 0.27, eyeSlant: 0.3, eyeAspect: 0.62,
            mouth: CGPoint(x: 3.1, y: -0.85), nose: CGPoint(x: 4.3, y: -0.1),
            ear: .init(back: CGPoint(x: -0.3, y: 1.2), front: CGPoint(x: 0.6, y: 1.3), tip: CGPoint(x: 0.05, y: 2.7),
                       bulge: 0.14, round: 0.12, far: CGPoint(x: -0.12, y: -0.12), farTurn: 0.06),
            tail: .init(length: 5.0, widths: [0.5, 0.75, 0.85, 0.82, 0.7, 0.4], droop: 1.0, curl: 0.3, lift: 0.6, wave: 0.12),
            spineFlex: 0.13, pitchAmp: 0.09, suspension: 0.9, arch: 0.8)
        $0.pantsWhenFast = true
        $0.tricks = [.howl, .leap, .spin]; $0.napStyle = .curl
        $0.quirk = "Howls at the moon, leaps, chases its tail. Sleeps curled up nose under tail."
    }

    /// A rabbit: a round body over big haunches, long ears, long hind feet and a cotton tail.
    static let bunny = Species(id: "bunny", name: String(localized: "Bunny"), emoji: "🐇", blurb: String(localized: "Hops harder the more you compile.")) {
        $0.gait = .hop
        $0.crouch = 0.62
        $0.look = Look(
            length: 4.4,
            front: .front([1.4, 1.5, 0.6], upper: 0.45, elbow: 0.4, wrist: 0.26, pastern: 0.24,
                          foot: .paw(length: 0.4, height: 0.25)),
            hind: .hind([2.2, 2.4, 2.0], thigh: 1.45, stifle: 0.8, hock: 0.4, cannon: 0.27,
                        foot: .paw(length: 0.7, height: 0.3)),
            torso: Look.pts([(-1.0, 1.9), (-1.75, 1.35), (-2.05, 0.45), (-1.8, -0.3), (-0.9, -0.7), (0.6, -0.95), (1.8, -1.0),
                             (3.2, -1.15), (4.3, -1.3), (5.0, -0.9), (5.35, -0.1), (5.3, 0.6),
                             (4.5, 2.3), (3.2, 2.6), (1.8, 2.85), (0.5, 2.8), (-0.4, 2.5)]),
            throatAt: 11, withersAt: 12,
            neckLength: 1.2, neckAngle: 0.9, crest: 0.05, throat: 0.3,
            head: Look.pts([(-0.5, -1.0), (0.3, -1.2), (1.2, -1.05), (1.85, -0.72), (2.25, -0.4), (2.42, -0.1),
                            (2.38, 0.15), (2.1, 0.45), (1.5, 0.85), (0.7, 1.12), (-0.1, 1.1), (-0.6, 0.85)]),
            headAngle: -0.25, eye: CGPoint(x: 1.0, y: 0.4), eyeSize: 0.33, eyeSlant: 0.1, eyeAspect: 0.8,
            mouth: CGPoint(x: 1.9, y: -0.7), nose: CGPoint(x: 2.4, y: 0),
            ear: .init(back: CGPoint(x: -0.3, y: 0.95), front: CGPoint(x: 0.35, y: 1.05), tip: CGPoint(x: -1.0, y: 4.6),
                       bulge: 0.25, round: 0.3, far: CGPoint(x: 0.25, y: -0.05), farTurn: 0.3, bounce: 0.18),
            tail: .init(length: 0.8, widths: [0.5, 0.6, 0.5], droop: -0.8, curl: 0, lift: 0, wave: 0.1),
            spineFlex: 0.25, pitchAmp: 0.3, suspension: 2.0, arch: 0.9)
        $0.tricks = [.binky, .periscope, .zoomies]; $0.napStyle = .loaf; $0.paceBoost = 0.9
        $0.quirk = "Binkies (twisting jumps of joy), stands up tall to look around. Flicks an ear while napping."
    }

    /// A Thoroughbred: a deep barrel on long, clean legs with knees, hocks and hooves, a long arched
    /// neck with a mane, and a long head carried low.
    static let horse = Species(id: "horse", name: String(localized: "Horse"), emoji: "🐎", blurb: String(localized: "Full gallop when the fans spin up.")) {
        $0.look = Look(
            length: 13.5,
            front: .front([3.5, 4.2, 3.4], upper: 1.6, elbow: 1.35, wrist: 0.62, pastern: 0.47,
                          foot: .hoof(size: 1.25)),
            hind: .hind([5.0, 4.8, 3.6], thigh: 3.0, stifle: 1.75, hock: 0.82, cannon: 0.48,
                        foot: .hoof(size: 1.25)),
            torso: Look.pts([(-2.3, 4.5), (-3.2, 3.5), (-3.5, 1.9), (-3.0, 0.4), (-1.4, -0.6), (1.4, -2.2),
                             (4.5, -3.3), (8.0, -4.0), (11.0, -4.3), (12.6, -3.9), (14.0, -2.3), (14.6, -0.2), (14.3, 1.6),
                             (11.6, 5.9), (9.6, 5.3), (6.0, 5.0), (2.5, 5.3), (0.3, 5.6)]),
            throatAt: 12, withersAt: 13,
            neckLength: 7.2, neckAngle: 0.68, crest: 0.9, throat: -0.15,
            head: Look.pts([(-0.9, -1.6), (0.3, -2.2), (1.5, -2.2), (2.6, -1.55), (4.2, -1.25), (5.4, -1.2), (5.9, -1.25),
                            (6.35, -0.95), (6.55, -0.5), (6.45, -0.05), (5.6, 0.25), (3.8, 0.6), (2.0, 0.95), (0.6, 1.05),
                            (-0.6, 0.6)]),
            headAngle: -0.88, eye: CGPoint(x: 1.7, y: 0.45), eyeSize: 0.4, eyeSlant: 0.15, eyeAspect: 0.7,
            mouth: CGPoint(x: 5.9, y: -1.1), nose: CGPoint(x: 6.5, y: -0.4),
            ear: .init(back: CGPoint(x: 0.1, y: 0.95), front: CGPoint(x: 0.75, y: 1.0), tip: CGPoint(x: 0.7, y: 2.5),
                       bulge: 0.18, round: 0.15, far: CGPoint(x: 0.35, y: 0.05)),
            mane: 0.5,
            tail: .init(length: 9, widths: [0.55, 0.8, 0.95, 0.95, 0.8, 0.45], droop: 0.95, curl: -0.35, lift: 0.75, wave: 0.12),
            spineFlex: 0.05, pitchAmp: 0.08, suspension: 1.6, arch: 0.6)
        $0.tricks = [.rear, .buck, .zoomies]; $0.napStyle = .standing; $0.paceBoost = 0.9
        $0.quirk = "Long, loping strides. Rears up, bucks, bolts. Dozes standing up."
    }

    /// Built for speed: a small rounded head, a very deep chest, a wasp waist, long slender legs and
    /// a long tail that curls up at the tip.
    static let cheetah = Species(id: "cheetah", name: String(localized: "Cheetah"), emoji: "🐆", blurb: String(localized: "For when your CPU hits 100%.")) {
        $0.look = Look(
            length: 6.6,
            front: .front([2.2, 3.0, 1.0], upper: 0.65, elbow: 0.55, wrist: 0.29, pastern: 0.25,
                          foot: .paw(length: 0.42, height: 0.27)),
            hind: .hind([2.7, 3.1, 1.7], thigh: 1.25, stifle: 0.65, hock: 0.33, cannon: 0.24,
                        foot: .paw(length: 0.46, height: 0.27)),
            torso: Look.pts([(-0.95, 1.3), (-1.4, 0.85), (-1.55, 0.25), (-1.25, -0.15), (-0.4, -0.45), (0.8, -0.6), (2.2, -0.55),
                             (3.8, -1.3), (5.2, -2.3), (6.5, -2.35), (7.3, -1.4), (7.55, -0.2), (7.4, 0.8),
                             (6.6, 2.4), (5.2, 2.0), (3.2, 1.55), (1.5, 1.6), (0.2, 1.65)]),
            throatAt: 12, withersAt: 13,
            neckLength: 2.2, neckAngle: 0.45, crest: 0.15, throat: 0.05,
            head: Look.pts([(-0.3, -0.8), (0.4, -0.95), (1.2, -0.85), (1.75, -0.6), (2.05, -0.35), (2.2, -0.1),
                            (2.18, 0.1), (1.9, 0.35), (1.3, 0.65), (0.6, 0.85), (-0.05, 0.85), (-0.45, 0.65)]),
            headAngle: -0.1, eye: CGPoint(x: 1.15, y: 0.35), eyeSize: 0.25, eyeSlant: 0.2, eyeAspect: 0.72,
            mouth: CGPoint(x: 1.7, y: -0.55), nose: CGPoint(x: 2.2, y: 0),
            ear: .init(back: CGPoint(x: -0.25, y: 0.7), front: CGPoint(x: 0.25, y: 0.82), tip: CGPoint(x: -0.15, y: 1.25),
                       bulge: 0.4, round: 0.4, far: CGPoint(x: 0.35, y: 0)),
            tail: .init(length: 7, widths: [0.4, 0.36, 0.34, 0.32, 0.32, 0.34], droop: 0.5, curl: 0.9, lift: 0.4, wave: 0.15),
            spineFlex: 0.3, pitchAmp: 0.12, suspension: 1.4, arch: 1.1)
        $0.tricks = [.zoomies, .leap, .stretch]; $0.napStyle = .loaf; $0.turboAt = 0.6; $0.paceBoost = 1.15
        $0.quirk = "The fastest: turbo from 60% load, sprint bursts, huge leaps and lazy stretches."
    }

    /// A Syrian hamster: a round body, a round head with full cheeks, tiny legs. Lives in its wheel.
    static let hamster = Species(id: "hamster", name: String(localized: "Hamster"), emoji: "🐹", blurb: String(localized: "A wheel-certified athlete.")) {
        $0.gait = .trot
        $0.look = Look(
            length: 3.2,
            front: .front([0.6, 0.55, 0.3], upper: 0.38, elbow: 0.32, wrist: 0.24, pastern: 0.22,
                          foot: .paw(length: 0.35, height: 0.22)),
            hind: .hind([0.75, 0.65, 0.4], thigh: 0.6, stifle: 0.42, hock: 0.27, cannon: 0.24,
                        foot: .paw(length: 0.4, height: 0.22)),
            torso: Look.pts([(-1.1, 1.6), (-1.55, 0.9), (-1.6, 0.0), (-1.3, -0.75), (-0.4, -1.1), (1.0, -1.15), (2.4, -1.15),
                             (3.4, -1.0), (4.0, -0.5), (4.2, 0.2),
                             (3.7, 2.0), (2.6, 2.4), (1.2, 2.5), (0.0, 2.25)]),
            throatAt: 9, withersAt: 10,
            neckLength: 0.7, neckAngle: 0.6, crest: 0.1, throat: 0.2,
            head: Look.pts([(-0.6, -1.05), (0.2, -1.25), (0.95, -1.05), (1.5, -0.7), (1.85, -0.35), (1.98, -0.05),
                            (1.9, 0.2), (1.6, 0.55), (1.0, 0.9), (0.3, 1.05), (-0.4, 0.9)]),
            headAngle: -0.1, eye: CGPoint(x: 0.95, y: 0.35), eyeSize: 0.25, eyeSlant: 0, eyeAspect: 0.9,
            mouth: CGPoint(x: 1.4, y: -0.75), nose: CGPoint(x: 1.98, y: 0),
            ear: .init(back: CGPoint(x: -0.15, y: 0.85), front: CGPoint(x: 0.35, y: 0.95), tip: CGPoint(x: 0.05, y: 1.45),
                       bulge: 0.5, round: 0.5, far: CGPoint(x: 0.4, y: 0)),
            spineFlex: 0.05, pitchAmp: 0.05, suspension: 0.25, arch: 0.15)
        $0.tricks = [.loop, .cheeks, .zoomies]; $0.napStyle = .ball; $0.wheelRadius = 4.5; $0.paceBoost = 1.25
        $0.quirk = "Runs in its wheel (sometimes all the way around), stuffs its cheeks. Naps in a ball."
    }

    /// An emperor-style penguin: upright, white-fronted, waddling with its flippers out.
    static let penguin = Species(id: "penguin", name: String(localized: "Penguin"), emoji: "🐧", blurb: String(localized: "Waddles with purpose.")) {
        $0.gait = .waddle
        $0.tricks = [.toboggan, .flap]; $0.napStyle = .standing; $0.paceBoost = 1.1
        $0.quirk = "Flops onto its belly and toboggans, flaps its flippers. Sleeps standing up, beak tucked in."
    }

    /// A T. rex: a body balanced over the hips by a long tail, a huge head, tiny arms.
    static let dino = Species(id: "dino", name: String(localized: "Dinosaur"), emoji: "🦖", blurb: String(localized: "A T. rex, tiny arms and all.")) {
        $0.gait = .stride
        $0.look.hind = .hind([3.9, 4.1, 2.4], thigh: 2.3, stifle: 1.4, hock: 0.72, cannon: 0.55,
                             foot: .paw(length: 1.55, height: 0.42))
        $0.tricks = [.roar, .spin]; $0.napStyle = .chinDown; $0.paceBoost = 0.9
        $0.quirk = "Roars with its jaws wide open and chases its own tail. Naps lying down, chin on the ground."
    }

    /// A barn swallow on the wing: long scythe wings and a forked tail. Lands to nap.
    static let bird = Species(id: "bird", name: String(localized: "Bird"), emoji: "🐦", blurb: String(localized: "A swallow on the wing.")) {
        $0.gait = .flight
        $0.tricks = [.barrelRoll, .swoop]; $0.napStyle = .loaf; $0.paceBoost = 1.2
        $0.quirk = "Loops the loop and dives. Lands for a nap, head sunk into its feathers."
    }

    /// Every runner, in picker order.
    static let all: [Species] = [.cat, .dog, .corgi, .fox, .wolf, .bunny, .horse, .cheetah, .hamster, .penguin, .dino, .bird]

    static func named(_ id: String) -> Species { all.first { $0.id == id } ?? .cat }
}
