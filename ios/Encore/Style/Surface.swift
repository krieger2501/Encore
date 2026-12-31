import SwiftUI

/// What a view lies on. Only drawings ask for it, to leave a gap in the color behind them.
nonisolated enum Surface {
    case ground, card, feature, featureInTheDark, celebration

    var color: Color {
        switch self {
        case .ground: Palette.ground
        case .card: Palette.card
        // What lies on this card only sees dark values, whatever is around the card. This is what `feature` is in the light.
        case .feature: Palette.ground
        case .featureInTheDark: Palette.feature
        case .celebration: Palette.celebration
        }
    }
}

extension EnvironmentValues {
    @Entry var surface = Surface.card
}
