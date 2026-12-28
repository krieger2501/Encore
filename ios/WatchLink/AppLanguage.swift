import Foundation

/// The language of the app. It can differ from the language of the iPhone and changes without a restart.
nonisolated enum AppLanguage: String, CaseIterable, Codable, Identifiable {
    case german = "de"
    case english = "en"

    static let storageKey = "appLanguage"

    /// Used by `localized(_:)`. `AppModel.language` keeps it up to date.
    @MainActor static var current = initial

    static var initial: AppLanguage {
        let stored = UserDefaults.standard.string(forKey: storageKey).flatMap(AppLanguage.init)
        return stored ?? Bundle.main.preferredLocalizations.first.flatMap(AppLanguage.init) ?? .english
    }

    var id: String { rawValue }

    /// In its own language, so everyone finds theirs.
    var name: String {
        switch self {
        case .german: "Deutsch"
        case .english: "English"
        }
    }

    /// Words from the chosen language, numbers and dates from the region of the iPhone.
    var locale: Locale {
        Locale(identifier: "\(rawValue)_\(Locale.current.region?.identifier ?? "DE")")
    }

    fileprivate var bundle: Bundle {
        Bundle.main.path(forResource: rawValue, ofType: "lproj").flatMap(Bundle.init(path:)) ?? .main
    }
}

/// A translated text as a `String`, for places where `Text("…")` does not work.
///
/// `String(localized:)` would use the language of the iPhone instead of the one chosen in the app.
func localized(_ key: String.LocalizationValue, table: String? = nil) -> String {
    let language = AppLanguage.current
    return String(localized: key, table: table, bundle: language.bundle, locale: language.locale)
}
