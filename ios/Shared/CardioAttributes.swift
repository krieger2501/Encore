import ActivityKit
import Foundation

/// Cardio with the clock on, shown on the Lock Screen. Texts are already in the language of the app.
nonisolated struct CardioAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var start: Date
        var end: Date
        /// "Treadmill"
        var name: String
        /// "6 km/h, 4 %"
        var detail: String
    }

    /// "Cardio"
    var title: String
    /// "Cardio done"
    var overTitle: String
}
