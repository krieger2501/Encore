import SwiftUI

/// The only colors of the app, taken from the gym floor. See `docs/design.md` before adding one.
nonisolated enum Palette {
    /// Behind everything on light screens.
    static let ground = Color(hex: 0xE4E7EA)
    static let card = Color.white
    /// Text, plates, selected controls, and the background of training screens.
    static let ink = Color(hex: 0x15181C)
    /// Secondary text on light surfaces.
    static let quiet = Color(hex: 0x4A525B)
    /// Free plates and tracks. Secondary text on dark surfaces.
    static let steel = Color(hex: 0xC3CBD3)
    /// Outlines, switched-off controls and older bars. Never text.
    static let darkSteel = Color(hex: 0x7F8B97)
    /// Controls and cards on dark screens.
    static let raised = Color(hex: 0x2A3038)
    /// The yellow pin: the next action or the current position. Nothing else.
    static let pin = Color(hex: 0xFFC81F)
    /// The range a value should be in, in charts.
    static let target = Color(hex: 0xFFE9A3)
    /// Cardio and working muscles.
    static let work = Color(hex: 0x3F5BFF)
    /// A muscle that got some work, but not enough yet.
    static let workLight = Color(hex: 0xA9B6FF)
    /// `work` for text on light surfaces.
    static let workText = Color(hex: 0x2340E0)
    /// Only the words of an action that deletes something.
    static let danger = Color(hex: 0xB3261E)
    /// Only the heart next to a pulse.
    static let heart = Color(hex: 0xFF5A4F)
}

extension Color {
    nonisolated fileprivate init(hex: UInt32) {
        self.init(
            red: Double(hex >> 16 & 0xFF) / 255,
            green: Double(hex >> 8 & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}
