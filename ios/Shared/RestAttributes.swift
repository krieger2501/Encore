import ActivityKit
import Foundation

/// The running rest between two sets, or cardio with the clock on, shown on the Lock Screen. Texts are already in the language of the app.
nonisolated struct RestAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var start: Date
        var end: Date
        /// What comes after the rest: "Pec Deck"
        var next: String
        /// "Set 2, 45 kg"
        var detail: String
    }

    /// "Rest"
    var title: String
    /// "Rest is over"
    var overTitle: String
    var symbol = "dumbbell.fill"
}
