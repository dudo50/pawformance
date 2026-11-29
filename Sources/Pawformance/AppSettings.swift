import Foundation
import PawKit
import ServiceManagement

/// User preferences, persisted to UserDefaults on every change.
final class AppSettings: ObservableObject {
    static let shared = AppSettings()
    private let defaults = UserDefaults.standard

    @Published var speciesID: String { didSet { defaults.set(speciesID, forKey: Keys.species) } }
    @Published var metric: Metric { didSet { defaults.set(metric.rawValue, forKey: Keys.metric) } }
    @Published var pace: Pace { didSet { defaults.set(pace.rawValue, forKey: Keys.pace) } }
    @Published var energy: EnergyMode { didSet { defaults.set(energy.rawValue, forKey: Keys.energy) } }
    @Published var showLabel: Bool { didSet { defaults.set(showLabel, forKey: Keys.showLabel) } }
    @Published var napWhenIdle: Bool { didSet { defaults.set(napWhenIdle, forKey: Keys.nap) } }
    @Published var heatColors: Bool { didSet { defaults.set(heatColors, forKey: Keys.heat) } }
    @Published var faceLeft: Bool { didSet { defaults.set(faceLeft, forKey: Keys.faceLeft) } }
    /// Random tricks (zoomies, pounces, binkies...) while running.
    @Published var quirks: Bool { didSet { defaults.set(quirks, forKey: Keys.quirks) } }

    var species: Species { Species.named(speciesID) }

    private enum Keys {
        static let species = "species", metric = "metric", pace = "pace", energy = "energy"
        static let showLabel = "showLabel", nap = "napWhenIdle", heat = "heatColors", faceLeft = "faceLeft"
        static let quirks = "quirks"
    }

    private init() {
        defaults.register(defaults: [
            Keys.species: Species.cat.id, Keys.metric: Metric.cpu.rawValue, Keys.pace: Pace.normal.rawValue,
            Keys.energy: EnergyMode.balanced.rawValue, Keys.showLabel: true, Keys.nap: true,
            Keys.heat: false, Keys.faceLeft: false, Keys.quirks: true,
        ])
        speciesID = defaults.string(forKey: Keys.species) ?? Species.cat.id
        metric = Metric(rawValue: defaults.string(forKey: Keys.metric) ?? "") ?? .cpu
        pace = Pace(rawValue: defaults.string(forKey: Keys.pace) ?? "") ?? .normal
        energy = EnergyMode(rawValue: defaults.string(forKey: Keys.energy) ?? "") ?? .balanced
        showLabel = defaults.bool(forKey: Keys.showLabel)
        napWhenIdle = defaults.bool(forKey: Keys.nap)
        heatColors = defaults.bool(forKey: Keys.heat)
        faceLeft = defaults.bool(forKey: Keys.faceLeft)
        quirks = defaults.bool(forKey: Keys.quirks)
    }
}

/// Launch at login via the modern ServiceManagement API (macOS 13+).
enum LoginItem {
    static var isEnabled: Bool { SMAppService.mainApp.status == .enabled }

    static func set(_ enabled: Bool) {
        do {
            if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {
            NSLog("Pawformance: launch at login change failed: \(error.localizedDescription)")
        }
    }
}

extension Species.Trick {
    /// Name for menus and buttons.
    var title: String {
        switch self {
        case .zoomies: return "Zoomies"
        case .playBow: return "Play Bow"
        case .pounce: return "Pounce"
        case .binky: return "Binky"
        case .rear: return "Rear Up"
        case .loop: return "Loop the Loop"
        case .stretch: return "Stretch"
        case .leap: return "Leap"
        case .spin: return "Chase Tail"
        case .buck: return "Buck"
        case .periscope: return "Periscope"
        case .cheeks: return "Stuff Cheeks"
        case .howl: return "Howl"
        case .toboggan: return "Toboggan"
        case .flap: return "Flap"
        case .roar: return "Roar"
        case .barrelRoll: return "Loop the Loop"
        case .swoop: return "Swoop"
        }
    }

    /// One line describing the move, for hovers and tooltips.
    var detail: String {
        switch self {
        case .zoomies: return "A sudden sprint at top speed, speed lines and all."
        case .playBow: return "Front down, rump up, tail wagging: let's play!"
        case .pounce: return "Crouches, leaps high and dives nose-first, like a fox hunting mice."
        case .binky: return "A happy jump with a mid-air twist and kick."
        case .rear: return "Up on the hind legs, front hooves pawing the air."
        case .loop: return "Runs so fast the wheel carries it all the way around."
        case .stretch: return "A long front stretch with a yawn, then a back-leg stretch."
        case .leap: return "A big flying leap, legs reaching fore and aft."
        case .spin: return "Turns around in circles chasing its own tail."
        case .buck: return "Weight on the front, hind hooves kicked up high."
        case .periscope: return "Stands up tall on its hind legs to look around."
        case .cheeks: return "Sits up and stuffs its cheeks."
        case .howl: return "Sits back, muzzle to the sky, and howls."
        case .toboggan: return "Flops onto its belly and slides along."
        case .flap: return "Stands tall and flaps its flippers."
        case .roar: return "Head up, jaws wide, a mighty roar."
        case .barrelRoll: return "A loop-the-loop in mid-air."
        case .swoop: return "Folds its wings, dives, and pulls out."
        }
    }
}

extension Species.NapStyle {
    /// How the pet sleeps, for hovers and tooltips.
    var detail: String {
        switch self {
        case .loaf: return "Naps in a loaf, breathing slowly."
        case .tailWrap: return "Naps in a loaf with its tail wrapped around its paws."
        case .curl: return "Sleeps curled up in its fluffy tail."
        case .sploot: return "Sleeps in a full sploot, hind legs stretched out behind."
        case .chinDown: return "Sleeps chin on paws, thumping its tail now and then."
        case .standing: return "Dozes standing up, tail swishing."
        case .ball: return "Curls up into a ball inside its wheel."
        }
    }
}
