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

    var species: Species { Species.named(speciesID) }

    private enum Keys {
        static let species = "species", metric = "metric", pace = "pace", energy = "energy"
        static let showLabel = "showLabel", nap = "napWhenIdle", heat = "heatColors", faceLeft = "faceLeft"
    }

    private init() {
        defaults.register(defaults: [
            Keys.species: Species.cat.id, Keys.metric: Metric.cpu.rawValue, Keys.pace: Pace.normal.rawValue,
            Keys.energy: EnergyMode.balanced.rawValue, Keys.showLabel: true, Keys.nap: true,
            Keys.heat: false, Keys.faceLeft: false,
        ])
        speciesID = defaults.string(forKey: Keys.species) ?? Species.cat.id
        metric = Metric(rawValue: defaults.string(forKey: Keys.metric) ?? "") ?? .cpu
        pace = Pace(rawValue: defaults.string(forKey: Keys.pace) ?? "") ?? .normal
        energy = EnergyMode(rawValue: defaults.string(forKey: Keys.energy) ?? "") ?? .balanced
        showLabel = defaults.bool(forKey: Keys.showLabel)
        napWhenIdle = defaults.bool(forKey: Keys.nap)
        heatColors = defaults.bool(forKey: Keys.heat)
        faceLeft = defaults.bool(forKey: Keys.faceLeft)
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
