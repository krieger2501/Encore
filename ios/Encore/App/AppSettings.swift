import Foundation
import Observation
import TrainingCore

/// Everything that can be chosen in the settings. Each change is saved right away.
@Observable
final class AppSettings {
    @ObservationIgnored private let defaults: UserDefaults

    var language: AppLanguage {
        didSet {
            AppLanguage.current = language
            defaults.set(language.rawValue, forKey: AppLanguage.storageKey)
            // Texts that come from iOS itself follow after the next launch.
            defaults.set([language.rawValue], forKey: "AppleLanguages")
        }
    }
    /// What free weights, body weight and everything without a machine is shown in.
    var unit: WeightUnit {
        didSet {
            WeightUnit.current = unit
            defaults.set(unit.rawValue, forKey: "weightUnit")
        }
    }

    // MARK: - Rest

    /// Whether large exercises rest longer than small ones. Otherwise `restSeconds` counts for all.
    var restFitsExercise: Bool { didSet { defaults.set(restFitsExercise, forKey: "restFitsExercise") } }
    var restSeconds: Int { didSet { defaults.set(restSeconds, forKey: "restSeconds") } }

    // MARK: - What Encore shows

    var showsSuggestions: Bool { didSet { defaults.set(showsSuggestions, forKey: "showsSuggestions") } }
    var showsCardio: Bool { didSet { defaults.set(showsCardio, forKey: "showsCardio") } }
    var showsMuscles: Bool { didSet { defaults.set(showsMuscles, forKey: "showsMuscles") } }
    var showsBody: Bool { didSet { defaults.set(showsBody, forKey: "showsBody") } }
    /// A daily tick for protein. Off until somebody wants it.
    var showsProtein: Bool { didSet { defaults.set(showsProtein, forKey: "showsProtein") } }
    var showsWaist: Bool { didSet { defaults.set(showsWaist, forKey: "showsWaist") } }
    /// How much energy the weight trend stands for. Off until somebody wants it.
    var showsEnergy: Bool { didSet { defaults.set(showsEnergy, forKey: "showsEnergy") } }
    /// Whether to show what another app says about eating. `nil` until the user was asked.
    var showsEaten: Bool? { didSet { defaults.set(showsEaten, forKey: "showsEaten") } }
    /// Without the goal nothing that belongs to it is left. Each of them remembers its own switch.
    var tracksProtein: Bool { showsBody && showsProtein }
    var tracksWaist: Bool { showsBody && showsWaist }
    var tracksEnergy: Bool { showsBody && showsEnergy }
    var showsCrew: Bool { didSet { defaults.set(showsCrew, forKey: "showsCrew") } }

    // MARK: - Surroundings

    /// Whether workouts, weight, steps and pulse are exchanged with Apple Health.
    var usesHealth: Bool { didSet { defaults.set(usesHealth, forKey: "usesHealth") } }
    var detectsGym: Bool { didSet { defaults.set(detectsGym, forKey: "detectsGym") } }
    /// Asked once, with the second gym.
    var wasOfferedDetection: Bool { didSet { defaults.set(wasOfferedDetection, forKey: "wasOfferedDetection") } }

    init(_ defaults: UserDefaults = .standard) {
        func isOn(_ key: String, atFirst: Bool) -> Bool { defaults.object(forKey: key) as? Bool ?? atFirst }
        self.defaults = defaults
        language = .initial
        // Only the United States train in pounds as a rule.
        unit = defaults.string(forKey: "weightUnit").flatMap(WeightUnit.init)
            ?? (Locale.current.measurementSystem == .us ? .pounds : .kilograms)
        restFitsExercise = isOn("restFitsExercise", atFirst: true)
        restSeconds = defaults.object(forKey: "restSeconds") as? Int ?? 150
        showsSuggestions = isOn("showsSuggestions", atFirst: true)
        showsCardio = isOn("showsCardio", atFirst: true)
        showsMuscles = isOn("showsMuscles", atFirst: true)
        showsBody = isOn("showsBody", atFirst: true)
        showsProtein = isOn("showsProtein", atFirst: false)
        showsWaist = isOn("showsWaist", atFirst: false)
        showsEnergy = isOn("showsEnergy", atFirst: false)
        showsEaten = defaults.object(forKey: "showsEaten") as? Bool
        showsCrew = isOn("showsCrew", atFirst: true)
        usesHealth = isOn("usesHealth", atFirst: false)
        detectsGym = isOn("detectsGym", atFirst: false)
        wasOfferedDetection = isOn("wasOfferedDetection", atFirst: false)
        AppLanguage.current = language
        WeightUnit.current = unit
    }
}

extension UserDefaults {
    func encode(_ value: (some Encodable)?, forKey key: String) {
        set(value.flatMap { try? JSONEncoder().encode($0) }, forKey: key)
    }

    func decoded<Value: Decodable>(forKey key: String) -> Value? {
        data(forKey: key).flatMap { try? JSONDecoder().decode(Value.self, from: $0) }
    }
}
