import SwiftUI
import UIKit

/// Encore has an idea. The dot sits on the way there and goes away with the idea.
struct HintDot: View {
    /// A badge without a word in it.
    static let onTab = Text(verbatim: " ")

    /// Badges of iOS are red, and red means deleting.
    static func prepareTabBar() {
        let look = UITabBarAppearance()
        for layout in [look.stackedLayoutAppearance, look.inlineLayoutAppearance, look.compactInlineLayoutAppearance] {
            for state in [layout.normal, layout.selected] { state.badgeBackgroundColor = UIColor(Palette.pin) }
        }
        UITabBar.appearance().standardAppearance = look
    }

    var body: some View {
        Circle().fill(Palette.pin).frame(width: 12, height: 12).accessibilityHidden(true)
    }
}
