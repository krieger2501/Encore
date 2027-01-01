import SwiftUI

/// The only colors of the app, named after what they are for. Each one has a value for light and one for dark, so a screen
/// never asks which of the two it is in. See `docs/design.md` before adding one.
///
/// The Watch and the Lock Screen are always dark and only know the dark values, see `ALWAYS_DARK` in the project.
nonisolated enum Palette {
    // MARK: Surfaces, from the back to the front

    /// Behind everything. Also a control that lies on a card.
    static let ground = Color(light: Swatch.fog, dark: Swatch.coal)
    /// Cards, chips and the controls that lie on `ground`.
    static let card = Color(light: Swatch.white, dark: Swatch.slate)
    /// The one card that counts. Only through `.featureCard()`, because everything on it takes its dark value.
    static let feature = Color(light: Swatch.coal, dark: Swatch.graphite)
    /// Behind the summary of a workout and the week of a crew. Only through `.celebration()`.
    static let celebration = Color(light: Swatch.yellow, dark: Swatch.yellow)

    // MARK: Words

    /// Text. As a fill it is whatever is full or selected, with `onInk` on it.
    static let ink = Color(light: Swatch.coal, dark: Swatch.white)
    /// The second line.
    static let quiet = Color(light: Swatch.iron, dark: Swatch.silver)
    /// On `ink`.
    static let onInk = Color(light: Swatch.white, dark: Swatch.coal)
    /// The second line on `ink`.
    static let onInkQuiet = Color(light: Swatch.silver, dark: Swatch.iron)
    /// On `pin`, which is as bright in the dark.
    static let onPin = Color(light: Swatch.coal, dark: Swatch.coal)
    /// Words that belong to something yellow. Yellow itself cannot be read on a light surface.
    static let pinText = Color(light: Swatch.coal, dark: Swatch.yellow)
    /// `work` for text.
    static let workText = Color(light: Swatch.deepBlue, dark: Swatch.paleBlue)
    /// Only the words of an action that deletes something.
    static let danger = Color(light: Swatch.red, dark: Swatch.paleRed)

    // MARK: Things

    /// A weight plate that is loaded, with `onPlate` on it. A little calmer than `ink` in the dark.
    static let plate = Color(light: Swatch.coal, dark: Swatch.silver)
    static let onPlate = Color(light: Swatch.white, dark: Swatch.coal)
    /// What is still free: open plates, tracks, bars without a value.
    static let track = Color(light: Swatch.silver, dark: Swatch.zinc)
    /// What is left of the rest, behind words.
    static let rest = Color(light: Swatch.silver, dark: Swatch.iron)
    /// Outlines, bars of others, arrows. Never text.
    static let line = Color(light: Swatch.steel, dark: Swatch.steel)
    /// What moves in the picture of an exercise.
    static let equipment = Color(light: Swatch.steel, dark: Swatch.silver)
    /// A switch that is on. Its knob is always white.
    static let switchOn = Color(light: Swatch.coal, dark: Swatch.steel)
    /// Behind the white words of a swipe, which the system draws.
    static let swipeDelete = Color(light: Swatch.red, dark: Swatch.brightRed)
    static let swipeEnd = Color(light: Swatch.coal, dark: Swatch.lead)
    /// The yellow pin: the next action or the current position. Nothing else.
    static let pin = Color(light: Swatch.yellow, dark: Swatch.yellow)
    /// The range a value should be in, in charts.
    static let target = Color(light: Swatch.paleYellow, dark: Swatch.olive)
    /// Cardio and working muscles.
    static let work = Color(light: Swatch.blue, dark: Swatch.brightBlue)
    /// A muscle that got some work, but not enough yet.
    static let workLight = Color(light: Swatch.paleBlue, dark: Swatch.dimBlue)
    /// Only the heart next to a pulse.
    static let heart = Color(light: Swatch.coral, dark: Swatch.coral)
}

#if !os(watchOS)
/// The roles for the Home Screen. It follows the iPhone, while everything else a widget can be is always dark.
nonisolated enum HomePalette {
    static let card = Color(following: Swatch.white, Swatch.slate)
    static let ink = Color(following: Swatch.coal, Swatch.white)
    static let quiet = Color(following: Swatch.iron, Swatch.silver)
    static let track = Color(following: Swatch.silver, Swatch.zinc)
    static let pin = Color(following: Swatch.yellow, Swatch.yellow)
}
#endif

/// The paint itself. Nothing outside of this file knows it.
nonisolated private enum Swatch {
    static let white: UInt32 = 0xFFFFFF
    static let fog: UInt32 = 0xE4E7EA
    static let silver: UInt32 = 0xC3CBD3
    static let steel: UInt32 = 0x7F8B97
    static let lead: UInt32 = 0x66727F
    static let zinc: UInt32 = 0x5A646F
    static let iron: UInt32 = 0x4A525B
    static let graphite: UInt32 = 0x3A434D
    static let slate: UInt32 = 0x2A3038
    static let coal: UInt32 = 0x15181C

    static let yellow: UInt32 = 0xFFC81F
    static let paleYellow: UInt32 = 0xFFE9A3
    static let olive: UInt32 = 0x6B5A1C

    static let blue: UInt32 = 0x3F5BFF
    static let deepBlue: UInt32 = 0x2340E0
    static let brightBlue: UInt32 = 0x6B82FF
    static let paleBlue: UInt32 = 0xA9B6FF
    static let dimBlue: UInt32 = 0x4655B8

    static let red: UInt32 = 0xB3261E
    static let brightRed: UInt32 = 0xD03A30
    static let paleRed: UInt32 = 0xFF9A91
    static let coral: UInt32 = 0xFF5A4F
}

extension Color {
    nonisolated fileprivate init(light: UInt32, dark: UInt32) {
        #if os(watchOS) || ALWAYS_DARK
        self.init(hex: dark)
        #else
        self.init(following: light, dark)
        #endif
    }

    #if !os(watchOS)
    /// The first one in light, the second one in dark.
    nonisolated fileprivate init(following light: UInt32, _ dark: UInt32) {
        self.init(uiColor: UIColor { UIColor(hex: $0.userInterfaceStyle == .dark ? dark : light) })
    }
    #endif

    #if os(watchOS) || ALWAYS_DARK
    nonisolated private init(hex: UInt32) {
        self.init(
            red: Double(hex >> 16 & 0xFF) / 255,
            green: Double(hex >> 8 & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
    #endif
}

#if !os(watchOS)
extension UIColor {
    nonisolated fileprivate convenience init(hex: UInt32) {
        self.init(
            red: Double(hex >> 16 & 0xFF) / 255,
            green: Double(hex >> 8 & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            alpha: 1
        )
    }
}
#endif
