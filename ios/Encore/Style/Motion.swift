import SwiftUI

/// The two speeds of the app. Movement shows a change and is off with Reduce Motion.
enum Motion {
    /// A selection, or a number that changes.
    static let quick = Animation.snappy(duration: 0.2)
    /// A pin that slides, a card that comes or goes.
    static let move = Animation.snappy(duration: 0.3)
}

/// Changes something with a movement, or without one if the iPhone asks for that.
func animate<Result>(_ animation: Animation = Motion.move, _ change: () throws -> Result) rethrows -> Result {
    try withAnimation(UIAccessibility.isReduceMotionEnabled ? nil : animation, change)
}
