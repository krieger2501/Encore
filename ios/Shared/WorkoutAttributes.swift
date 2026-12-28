import ActivityKit
import Foundation

/// The running workout on the Lock Screen: the set that comes next, or the rest before it. Texts are already in the language of the app.
nonisolated struct WorkoutAttributes: ActivityAttributes {
    /// Everything the button needs, so it also works if iOS closed the app in between.
    struct NextSet: Codable, Hashable {
        var slotID: UUID
        var number: Int
        /// In grams
        var load: Int
        var reps: Int
        /// "Set 2 done"
        var button: String
    }

    struct ContentState: Codable, Hashable {
        /// "Pec Deck"
        var name: String
        /// "Set 2 of 2, seat 4"
        var detail: String
        /// "45 × 7"
        var value: String
        /// `nil` if there is nothing to finish without the app.
        var set: NextSet?
        var rest: ClosedRange<Date>?
        /// "Up next, 45 × 7"
        var restDetail: String
    }

    /// "End rest"
    var endRest: String
}
