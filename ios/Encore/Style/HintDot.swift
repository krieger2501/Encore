import SwiftUI
import UIKit

/// Encore has an idea. The dot sits on the way there and goes away with the idea.
struct HintDot: View {
    /// A badge without a word in it.
    static let onTab = Text(verbatim: " ")

    /// Badges of iOS are red, and red means deleting.
    static func prepareTabBar() {
        UITabBarItem.appearance().badgeColor = UIColor(Palette.pin)
    }

    var body: some View {
        Circle().fill(Palette.pin).frame(width: 12, height: 12).accessibilityHidden(true)
    }
}
