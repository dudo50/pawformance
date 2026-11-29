import CoreGraphics

/// A runner is described entirely by numbers. No sprite sheets: the renderer turns these
/// proportions into a smooth, resolution-independent run cycle.
///
/// Adding an animal = adding one entry to `Species.all`. See CONTRIBUTING.md.
public struct Species: Identifiable, Hashable, Sendable, CustomStringConvertible {

    public enum Gait: String, Hashable, Sendable {
        /// Rotary gallop: cats, dogs, horses. Front and hind pairs alternate.
        case gallop
        /// Bunny hop: both hind legs push together, big airtime.
        case hop
        /// Diagonal pairs move together: small, busy critters.
        case trot
        /// Upright and rocking from foot to foot (penguins).
        case waddle
        /// Two-legged running stride (dinosaurs).
        case stride
        /// Flapping flight (birds).
        case flight

        var cycle: GaitCycle {
            switch self {
            case .gallop: return .gallop
            case .hop: return .hop
            case .trot, .waddle, .stride, .flight: return .trot
            }
        }
    }

    public enum Ears: Hashable, Sendable {
        /// Triangle ears. `tilt` > 0 leans them back.
        case pointed(size: CGFloat, width: CGFloat, tilt: CGFloat)
        /// Floppy ears that stream back while running.
        case floppy(length: CGFloat, width: CGFloat)
        /// Long upright ears (bunnies).
        case long(length: CGFloat, width: CGFloat)
        /// Small round ears (hamsters, big cats).
        case round(radius: CGFloat)
        case none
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

    public enum Tail: Hashable, Sendable {
        /// Long thin tail with a travelling wave. `lift` raises it, `curl` bends the tip up.
        case whip(length: CGFloat, width: CGFloat, lift: CGFloat, curl: CGFloat)
        /// Happy wagging tail pointing up and back at `angle` (radians).
        case wag(length: CGFloat, width: CGFloat, angle: CGFloat)
        /// Big fluffy tail (foxes, squirrels).
        case bushy(length: CGFloat, width: CGFloat, lift: CGFloat)
        /// A pom-pom (bunnies, corgis).
        case pom(radius: CGFloat)
        /// Flowing tail (horses).
        case flowing(length: CGFloat, width: CGFloat)
        /// A bushy tail carried low that sweeps back and curves up at the tip (shepherds, wolves).
        case saber(length: CGFloat, width: CGFloat)
        case none
    }

    public let id: String
    public let name: String
    public let emoji: String
    public let blurb: String

    public var gait: Gait = .gallop

    // Body: a capsule from hip to chest.
    public var bodyLength: CGFloat = 8.6
    public var hipRadius: CGFloat = 2.4
    public var chestRadius: CGFloat = 2.6
    /// How much the spine stretches and gathers each stride.
    public var spineFlex: CGFloat = 0.14
    /// Body rocking (radians).
    public var pitchAmp: CGFloat = 0.10
    /// Airtime at full stretch.
    public var suspension: CGFloat = 0.8

    // Legs: two segments each, tapered, with a round paw.
    /// Leg bones: upper arm, forearm and pastern in front; thigh, shin and metatarsus behind.
    /// The hind shin and metatarsus are scaled automatically so the animal stands level.
    public var frontUpper: CGFloat = 2.5
    public var frontLower: CGFloat = 3.0
    public var frontFoot: CGFloat = 0.9
    public var hindUpper: CGFloat = 2.6
    public var hindLower: CGFloat = 2.8
    public var hindFoot: CGFloat = 1.6
    public var legTop: CGFloat = 1.0
    public var legBottom: CGFloat = 0.55
    public var paw: CGFloat = 0.6
    public var frontSwing: CGFloat = 0.9
    public var hindSwing: CGFloat = 0.9
    public var frontFold: CGFloat = 1.6
    public var hindFold: CGFloat = 1.3
    /// Backward angle of the hock (hind "knee").
    public var hock: CGFloat = 0.35
    public var legDrop: CGFloat = 0.4

    // Head.
    public var neckLength: CGFloat = 2.5
    public var neckAngle: CGFloat = 0.55
    public var neckWidth: CGFloat = 1.2
    public var headRadius: CGFloat = 2.35
    public var snoutLength: CGFloat = 0.6
    public var snoutRadius: CGFloat = 0.9
    public var snoutAngle: CGFloat = -0.2
    public var eyeRadius: CGFloat = 0.42
    public var ears: Ears = .pointed(size: 2.2, width: 0.85, tilt: 0.1)
    public var tail: Tail = .whip(length: 8, width: 0.5, lift: 0.5, curl: 0.9)
    public var mane = false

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
    /// One line about the animal's quirks, shown in the picker.
    public var quirk = ""

    // Shape details.
    /// How far the belly tucks up behind the chest (0 = round, 0.6 = greyhound).
    public var bellyTuck: CGFloat = 0.22
    /// Height of the back between withers and croup, relative to the smaller body radius.
    public var backLine: CGFloat = 0.88
    /// How much the back arches when the stride gathers.
    public var archAmount: CGFloat = 0.35
    /// Fullness of the cheeks (cats, hamsters).
    public var cheeks: CGFloat = 0
    /// Lower jaw strength (dogs, horses).
    public var jaw: CGFloat = 0
    /// Hind paw size relative to `paw` (bunnies have big feet).
    public var hindPaw: CGFloat = 1
    /// Cut-out spots on the coat.
    public var spots = false

    // Drawing.
    /// Head profile as a closed outline in head-radius units (x forward, y up), traced smoothly.
    public var headShape: [CGPoint] = HeadShape.cat
    /// Eye centre and mouth corner on that profile.
    public var eyeAt = CGPoint(x: 0.48, y: 0.26)
    public var mouthAt = CGPoint(x: 0.95, y: -0.35)
    /// Extra rotation of the whole head (radians, − tips the nose down).
    public var headTilt: CGFloat = 0
    /// How much the top of the neck arches (horses have a big crest).
    public var crest: CGFloat = 0.05
    /// Hooves instead of paws.
    public var hooves = false
    /// Constant nose-up tilt of the body, for breeds with a sloping topline.
    public var stanceTilt: CGFloat = 0
    /// How folded the hind legs are when standing (rabbits sit on their haunches).
    public var crouch: CGFloat = 0
    /// Fur detail: tufts on the tail, chest ruff, cheeks and thighs (0 = smooth coat).
    public var furTufts: CGFloat = 0
    /// A fine inner-ear line on pointed ears.
    public var innerEars = false
    /// Eye shape: slant (radians) and height relative to width.
    public var eyeSlant: CGFloat = 0.25
    public var eyeAspect: CGFloat = 0.78
    /// A fine mouth line along the muzzle, in head-profile coordinates (empty = none).
    public var mouthLine: [CGPoint] = []
    /// A ruff of longer hair on the cheeks, throat and crest (0 = none).
    public var ruff: CGFloat = 0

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

public extension Species {

    static let cat = Species(id: "cat", name: "Cat", emoji: "🐈", blurb: "The classic. Sprints, naps, judges you.") {
        $0.frontUpper = 2.4; $0.frontLower = 2.55; $0.frontFoot = 0.8; $0.hindFoot = 1.45
        $0.legTop = 1.05; $0.legBottom = 0.58
        $0.tail = .whip(length: 8, width: 0.5, lift: 0.05, curl: 0.75)
        $0.headRadius = 2.2; $0.ears = .pointed(size: 1.8, width: 1.05, tilt: 0.06)
        $0.bellyTuck = 0.25; $0.headShape = HeadShape.cat
        $0.tricks = [.zoomies, .stretch, .leap]; $0.napStyle = .tailWrap
        $0.quirk = "Random zoomies, long stretches and big leaps. Naps with its tail wrapped around its paws."
    }

    /// A German Shepherd: upright ears, long wedge muzzle, sloping topline, angulated hind legs
    /// and a bushy saber tail.
    static let dog = Species(id: "dog", name: "Dog", emoji: "🐕", blurb: "A loyal German Shepherd: ears up, tail out, all heart.") {
        $0.bodyLength = 9.8; $0.hipRadius = 2.25; $0.chestRadius = 3.15
        $0.frontUpper = 3.9; $0.frontLower = 3.5; $0.hindUpper = 4.4; $0.hindLower = 3.3
        $0.legTop = 1.15; $0.legBottom = 0.6; $0.paw = 0.66; $0.hock = 0.52
        $0.neckLength = 3.0; $0.neckAngle = 0.62; $0.neckWidth = 1.5
        $0.headRadius = 2.15; $0.eyeRadius = 0.4
        $0.ears = .pointed(size: 2.8, width: 1.05, tilt: -0.08)
        $0.tail = .saber(length: 6.4, width: 0.72)
        $0.bellyTuck = 0.32; $0.backLine = 0.92; $0.headShape = HeadShape.dog; $0.stanceTilt = 0.07
        $0.eyeAt = CGPoint(x: 0.56, y: 0.34); $0.mouthAt = CGPoint(x: 1.4, y: -0.46); $0.headTilt = -0.1; $0.crest = 0.18
        $0.tricks = [.playBow, .spin, .zoomies]; $0.napStyle = .chinDown; $0.pantsWhenFast = true
        $0.quirk = "Play-bows, chases its own tail and pants when running hard. Thumps its tail in its sleep."
    }

    /// A Pembroke Welsh Corgi: long, low and deep-chested, sturdy short legs, foxy head, big
    /// upright ears and a fluffy rump with just a stub of a tail.
    static let corgi = Species(id: "corgi", name: "Corgi", emoji: "🐶", blurb: "Tiny legs. Maximum effort.") {
        $0.bodyLength = 7.4; $0.hipRadius = 2.35; $0.chestRadius = 2.75
        $0.frontUpper = 2.3; $0.frontLower = 1.45; $0.frontFoot = 0.6
        $0.hindUpper = 2.2; $0.hindLower = 1.4; $0.hindFoot = 0.9
        $0.legTop = 0.98; $0.legBottom = 0.62; $0.paw = 0.66
        $0.frontSwing = 0.85; $0.hindSwing = 0.85; $0.suspension = 0.45; $0.spineFlex = 0.1; $0.pitchAmp = 0.06
        $0.neckLength = 2.3; $0.neckAngle = 0.72; $0.neckWidth = 1.45; $0.crest = 0.12
        $0.headRadius = 2.05; $0.eyeRadius = 0.4
        $0.ears = .pointed(size: 2.25, width: 1.05, tilt: 0.12)
        $0.tail = .pom(radius: 0.75)
        $0.bellyTuck = 0.08; $0.backLine = 0.96; $0.archAmount = 0.12
        $0.furTufts = 0.45; $0.innerEars = true
        $0.headShape = HeadShape.corgi; $0.eyeAt = CGPoint(x: 0.5, y: 0.32); $0.mouthAt = CGPoint(x: 1.25, y: -0.36)
        $0.tricks = [.zoomies, .spin, .playBow]; $0.napStyle = .sploot; $0.paceBoost = 1.15; $0.pantsWhenFast = true
        $0.quirk = "Tiny legs scramble faster. Frapping zoomies, tail chasing, play bows. Sleeps in a full sploot."
    }

    static let fox = Species(id: "fox", name: "Fox", emoji: "🦊", blurb: "Quick, brown, and very fluffy.") {
        $0.bodyLength = 8.0; $0.hipRadius = 2.05; $0.chestRadius = 2.35
        $0.frontUpper = 3.7; $0.frontLower = 3.4; $0.hindUpper = 3.9; $0.hindLower = 3.5
        $0.legTop = 0.85; $0.legBottom = 0.42; $0.paw = 0.48
        $0.neckLength = 2.6; $0.neckAngle = 0.6; $0.neckWidth = 1.15
        $0.headRadius = 2.1; $0.eyeRadius = 0.46
        $0.ears = .pointed(size: 3.1, width: 0.88, tilt: 0.12)
        $0.tail = .bushy(length: 8.5, width: 1.3, lift: 0.2)
        $0.bellyTuck = 0.36; $0.headShape = HeadShape.fox; $0.eyeAt = CGPoint(x: 0.6, y: 0.27)
        $0.mouthAt = CGPoint(x: 1.25, y: -0.28); $0.headTilt = -0.08
        $0.furTufts = 1; $0.ruff = 0.55; $0.innerEars = true; $0.eyeSlant = 0.5; $0.eyeAspect = 0.6
        $0.mouthLine = [CGPoint(x: 0.88, y: -0.3), CGPoint(x: 1.1, y: -0.2), CGPoint(x: 1.34, y: -0.15)]
        $0.tricks = [.pounce, .leap, .spin]; $0.napStyle = .curl
        $0.quirk = "Dives nose-first like it's hunting mice, leaps and twirls. Sleeps curled up in its tail."
    }

    static let bunny = Species(id: "bunny", name: "Bunny", emoji: "🐇", blurb: "Hops harder the more you compile.") {
        $0.gait = .hop
        $0.bodyLength = 5.5; $0.hipRadius = 3.0; $0.chestRadius = 2.2
        $0.frontUpper = 2.0; $0.frontLower = 1.6; $0.hindUpper = 2.4; $0.hindLower = 3.4
        $0.legTop = 1.1; $0.legBottom = 0.7; $0.paw = 0.7
        $0.frontSwing = 0.7; $0.hindSwing = 1.1; $0.hock = 0.6
        $0.suspension = 2.5; $0.spineFlex = 0.25; $0.pitchAmp = 0.3
        $0.neckLength = 1.2; $0.neckAngle = 0.8; $0.neckWidth = 1.4
        $0.headRadius = 2.2; $0.snoutLength = 0.8; $0.snoutRadius = 1.0
        $0.ears = .long(length: 5.0, width: 0.8)
        $0.tail = .pom(radius: 1.1)
        $0.crouch = 0.62
        $0.hindPaw = 1.9; $0.bellyTuck = 0; $0.backLine = 1.05; $0.archAmount = 0.35
        $0.headShape = HeadShape.bunny; $0.eyeAt = CGPoint(x: 0.42, y: 0.3); $0.mouthAt = CGPoint(x: 0.98, y: -0.32)
        $0.tricks = [.binky, .periscope, .zoomies]; $0.napStyle = .loaf; $0.paceBoost = 0.9
        $0.quirk = "Binkies (twisting jumps of joy), stands up tall to look around. Flicks an ear while napping."
    }

    /// A Thoroughbred: deep barrel, long legs with slim cannons and hard hooves, a long arched
    /// neck with a mane, and a long wedge-shaped head.
    static let horse = Species(id: "horse", name: "Horse", emoji: "🐎", blurb: "Full gallop when the fans spin up.") {
        $0.bodyLength = 9.2; $0.hipRadius = 3.15; $0.chestRadius = 3.5
        $0.frontUpper = 3.3; $0.frontLower = 3.9; $0.frontFoot = 2.6
        $0.hindUpper = 3.5; $0.hindLower = 3.8; $0.hindFoot = 3.1
        $0.legTop = 1.3; $0.legBottom = 0.48; $0.paw = 0.95
        $0.spineFlex = 0.06; $0.pitchAmp = 0.08; $0.archAmount = 0.12; $0.suspension = 1.2
        $0.neckLength = 5.4; $0.neckAngle = 0.88; $0.neckWidth = 2.3; $0.crest = 0.3
        $0.headRadius = 2.0; $0.eyeRadius = 0.38
        $0.ears = .pointed(size: 1.55, width: 0.5, tilt: -0.2)
        $0.tail = .flowing(length: 7.5, width: 1.15)
        $0.mane = true
        $0.bellyTuck = 0.1; $0.backLine = 0.84; $0.hooves = true
        $0.headShape = HeadShape.horse; $0.eyeAt = CGPoint(x: 0.38, y: 0.3); $0.mouthAt = CGPoint(x: 2.6, y: -0.72)
        $0.headTilt = -0.62
        $0.tricks = [.rear, .buck, .zoomies]; $0.napStyle = .standing; $0.paceBoost = 0.9
        $0.quirk = "Long, loping strides. Rears up, bucks, bolts. Dozes standing up."
    }

    /// Built for speed: a small head, very deep chest, wasp waist, long slender legs and a long
    /// tail that curls up at the tip, all covered in small spots.
    static let cheetah = Species(id: "cheetah", name: "Cheetah", emoji: "🐆", blurb: "For when your CPU hits 100%.") {
        $0.bodyLength = 8.0; $0.hipRadius = 1.95; $0.chestRadius = 2.85
        $0.frontUpper = 2.8; $0.frontLower = 3.9; $0.frontFoot = 1.0
        $0.hindUpper = 3.0; $0.hindLower = 3.6; $0.hindFoot = 2.0
        $0.legTop = 0.88; $0.legBottom = 0.38; $0.paw = 0.5
        $0.frontSwing = 1.05; $0.hindSwing = 1.08; $0.spineFlex = 0.3; $0.archAmount = 0.65; $0.suspension = 1.4
        $0.neckLength = 2.3; $0.neckAngle = 0.32; $0.neckWidth = 1.05; $0.crest = 0.08
        $0.headRadius = 1.5; $0.eyeRadius = 0.32
        $0.ears = .round(radius: 0.48)
        $0.tail = .whip(length: 9.5, width: 0.42, lift: -0.3, curl: 0.85)
        $0.bellyTuck = 0.78; $0.backLine = 0.82; $0.spots = true
        $0.headShape = HeadShape.cheetah; $0.eyeAt = CGPoint(x: 0.45, y: 0.26); $0.mouthAt = CGPoint(x: 0.85, y: -0.34)
        $0.tricks = [.zoomies, .leap, .stretch]; $0.napStyle = .loaf; $0.turboAt = 0.6; $0.paceBoost = 1.15
        $0.quirk = "The fastest: turbo from 60% load, sprint bursts, huge leaps and lazy stretches."
    }

    static let hamster = Species(id: "hamster", name: "Hamster", emoji: "🐹", blurb: "A wheel-certified athlete.") {
        $0.gait = .trot
        $0.bodyLength = 5.0; $0.hipRadius = 3.2; $0.chestRadius = 3.0
        $0.frontUpper = 1.0; $0.frontLower = 0.8; $0.hindUpper = 1.1; $0.hindLower = 0.8
        $0.legTop = 0.8; $0.legBottom = 0.6; $0.paw = 0.6; $0.legDrop = 2.2
        $0.frontSwing = 1.0; $0.hindSwing = 1.0; $0.suspension = 0.3; $0.spineFlex = 0.05
        $0.neckLength = 0.8; $0.neckAngle = 0.5; $0.neckWidth = 2.0
        $0.headRadius = 2.6; $0.snoutLength = 0.8; $0.snoutRadius = 1.2
        $0.ears = .round(radius: 0.9)
        $0.tail = .none
        $0.bellyTuck = 0; $0.backLine = 1.1; $0.archAmount = 0.1
        $0.headShape = HeadShape.hamster; $0.eyeAt = CGPoint(x: 0.42, y: 0.32); $0.mouthAt = CGPoint(x: 0.9, y: -0.35)
        $0.tricks = [.loop, .cheeks, .zoomies]; $0.napStyle = .ball; $0.wheelRadius = 7.4; $0.paceBoost = 1.25
        $0.quirk = "Runs in its wheel (sometimes all the way around), stuffs its cheeks. Naps in a ball."
    }

    /// A grey wolf: long legs, deep narrow chest, thick neck ruff, bushy low tail, and it howls.
    static let wolf = Species(id: "wolf", name: "Wolf", emoji: "🐺", blurb: "Leader of the pack.") {
        $0.bodyLength = 8.6; $0.hipRadius = 2.35; $0.chestRadius = 3.0
        $0.frontUpper = 4.5; $0.frontLower = 4.0; $0.hindUpper = 4.8; $0.hindLower = 3.9
        $0.legTop = 1.12; $0.legBottom = 0.58; $0.paw = 0.74; $0.hock = 0.45
        $0.neckLength = 2.9; $0.neckAngle = 0.5; $0.neckWidth = 1.75; $0.crest = 0.3
        $0.headRadius = 2.25; $0.eyeRadius = 0.38
        $0.ears = .pointed(size: 2.1, width: 1.0, tilt: 0.18)
        $0.tail = .bushy(length: 6.6, width: 0.95, lift: -0.12)
        $0.bellyTuck = 0.3; $0.backLine = 0.95; $0.headShape = HeadShape.wolf
        $0.eyeAt = CGPoint(x: 0.62, y: 0.32); $0.mouthAt = CGPoint(x: 1.35, y: -0.48); $0.headTilt = -0.14
        $0.furTufts = 0.85; $0.ruff = 1.1; $0.innerEars = true; $0.eyeSlant = 0.38; $0.eyeAspect = 0.66
        $0.mouthLine = [CGPoint(x: 1.05, y: -0.46), CGPoint(x: 1.32, y: -0.34), CGPoint(x: 1.62, y: -0.27)]
        $0.pantsWhenFast = true
        $0.tricks = [.howl, .leap, .spin]; $0.napStyle = .curl
        $0.quirk = "Howls at the moon, leaps, chases its tail. Sleeps curled up nose under tail."
    }

    /// An emperor-style penguin: upright, white-fronted, waddling with its flippers out.
    static let penguin = Species(id: "penguin", name: "Penguin", emoji: "🐧", blurb: "Waddles with purpose.") {
        $0.gait = .waddle
        $0.tricks = [.toboggan, .flap]; $0.napStyle = .standing; $0.paceBoost = 1.1
        $0.quirk = "Flops onto its belly and toboggans, flaps its flippers. Sleeps standing up, beak tucked in."
    }

    /// A T. rex: a body balanced over the hips by a long tail, a huge head, tiny arms.
    static let dino = Species(id: "dino", name: "Dinosaur", emoji: "🦖", blurb: "A T. rex, tiny arms and all.") {
        $0.gait = .stride
        $0.hindUpper = 3.9; $0.hindLower = 4.1; $0.hindFoot = 2.4
        $0.legTop = 1.75; $0.legBottom = 0.62; $0.paw = 0.82; $0.hindPaw = 1.45
        $0.headRadius = 1.6
        $0.tricks = [.roar, .spin]; $0.napStyle = .chinDown; $0.paceBoost = 0.9
        $0.quirk = "Roars with its jaws wide open and chases its own tail. Naps lying down, chin on the ground."
    }

    /// A barn swallow on the wing: long scythe wings and a forked tail. Lands to nap.
    static let bird = Species(id: "bird", name: "Bird", emoji: "🐦", blurb: "A swallow on the wing.") {
        $0.gait = .flight
        $0.tricks = [.barrelRoll, .swoop]; $0.napStyle = .loaf; $0.paceBoost = 1.2
        $0.quirk = "Loops the loop and dives. Lands for a nap, head sunk into its feathers."
    }

    /// Every runner, in picker order.
    static let all: [Species] = [.cat, .dog, .corgi, .fox, .wolf, .bunny, .horse, .cheetah, .hamster, .penguin, .dino, .bird]

    static func named(_ id: String) -> Species { all.first { $0.id == id } ?? .cat }
}

/// Head profiles, drawn like an illustrator would: a closed outline in head-radius units with the
/// skull at the origin, nose pointing +x. Traced as a smooth curve.
public enum HeadShape {
    private static func pts(_ p: [(CGFloat, CGFloat)]) -> [CGPoint] { p.map { CGPoint(x: $0.0, y: $0.1) } }

    /// Round skull, short nose, soft cheeks.
    public static let cat = pts([(-0.92, 0.15), (-0.7, 0.68), (-0.15, 0.96), (0.45, 0.84), (0.85, 0.5), (1.06, 0.2),
                                 (1.17, -0.02), (1.08, -0.24), (0.9, -0.42), (0.62, -0.64), (0.2, -0.86),
                                 (-0.35, -0.84), (-0.8, -0.46)])
    /// German Shepherd: broad skull, a modest stop, a long wedge-shaped muzzle and a clean jaw.
    public static let dog = pts([(-0.95, 0.15), (-0.7, 0.68), (-0.15, 0.92), (0.45, 0.82), (0.85, 0.58), (1.3, 0.46),
                                 (1.8, 0.34), (2.12, 0.22), (2.24, 0.04), (2.14, -0.14), (1.86, -0.3), (1.42, -0.44),
                                 (1.12, -0.58), (0.6, -0.8), (0.0, -0.9), (-0.5, -0.82), (-0.88, -0.45)])
    /// Foxy wedge, shorter than a fox's.
    public static let corgi = pts([(-0.92, 0.18), (-0.62, 0.72), (0.0, 0.92), (0.55, 0.76), (0.95, 0.44), (1.42, 0.24),
                                   (1.62, 0.1), (1.6, -0.1), (1.32, -0.26), (0.95, -0.44), (0.5, -0.72), (-0.1, -0.86),
                                   (-0.6, -0.74), (-0.9, -0.36)])
    /// Long pointed muzzle and a ruff of cheek fur.
    public static let fox = pts([(-0.9, 0.15), (-0.6, 0.66), (0.0, 0.86), (0.6, 0.68), (1.2, 0.32), (1.72, 0.1),
                                 (1.95, 0.02), (1.99, -0.07), (1.82, -0.16), (1.3, -0.28), (0.85, -0.44), (0.45, -0.74),
                                 (0.22, -1.02), (-0.12, -0.84), (-0.42, -1.06), (-0.7, -0.72), (-0.95, -0.3)])
    /// Broad skull, little stop, long strong muzzle, blunt nose, a ruff under the jaw.
    public static let wolf = pts([(-0.95, 0.18), (-0.68, 0.7), (-0.1, 0.9), (0.5, 0.78), (0.95, 0.54), (1.5, 0.42),
                                  (2.05, 0.3), (2.3, 0.14), (2.33, -0.08), (2.16, -0.23), (1.8, -0.35), (1.35, -0.48),
                                  (1.0, -0.66), (0.5, -0.9), (0.15, -1.1), (-0.25, -0.93), (-0.55, -1.1), (-0.85, -0.6)])
    /// Round head, blunt nose.
    public static let bunny = pts([(-0.92, 0.25), (-0.6, 0.78), (0.0, 0.96), (0.55, 0.8), (0.92, 0.46), (1.12, 0.12),
                                   (1.15, -0.08), (1.02, -0.3), (0.78, -0.56), (0.3, -0.84), (-0.3, -0.86), (-0.8, -0.5)])
    /// Horse: flat forehead, long straight nasal bone, soft muzzle with nostril and lips, a chin
    /// groove, and a big round jowl sweeping up to the throatlatch.
    public static let horse = pts([(-0.82, 0.3), (-0.45, 0.66), (0.2, 0.7), (0.9, 0.52), (1.7, 0.28), (2.35, 0.06),
                                   (2.72, -0.12), (2.9, -0.36), (2.86, -0.6), (2.66, -0.74), (2.42, -0.78), (2.3, -0.9),
                                   (2.05, -0.86), (1.6, -0.84), (1.05, -0.98), (0.55, -1.3), (0.0, -1.32), (-0.48, -0.95),
                                   (-0.8, -0.3)])
    /// Cheetah: small and round, flat forehead, short blunt muzzle, light jaw.
    public static let cheetah = pts([(-0.9, 0.1), (-0.62, 0.6), (-0.05, 0.82), (0.5, 0.7), (0.86, 0.44), (1.05, 0.16),
                                     (1.1, -0.04), (1.02, -0.22), (0.84, -0.34), (0.62, -0.52), (0.2, -0.7), (-0.32, -0.7),
                                     (-0.76, -0.38)])
    /// All cheeks.
    public static let hamster = pts([(-0.85, 0.3), (-0.45, 0.82), (0.15, 0.96), (0.62, 0.74), (0.95, 0.36), (1.08, 0.08),
                                     (1.05, -0.15), (0.92, -0.35), (0.78, -0.7), (0.3, -1.0), (-0.25, -0.96), (-0.7, -0.6)])
}
