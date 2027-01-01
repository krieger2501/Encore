import Foundation
import TrainingCore

/// What the Watch shows. The iPhone decides everything and keeps the data, the Watch only sends back what was tapped.
nonisolated struct WatchState: Codable, Equatable, Sendable {
    enum Screen: Codable, Equatable, Sendable {
        /// There is no plan yet.
        case setup
        case start(Start)
        case set(NextSet)
        case allDone(name: String)
        /// Something only the iPhone can solve, like a machine that does not exist in this gym.
        case needsPhone(name: String, reason: String)
        case cardio(Cardio)
    }

    /// Texts are already in the language of the app.
    struct Start: Codable, Equatable, Sendable {
        /// "Up today"
        var caption: String
        /// "Torso B"
        var name: String
        /// "8 exercises, 45 min"
        var detail: String
        /// Whether there is a workout to start. Not on rest days, or without a gym.
        var canStart: Bool
        /// "Treadmill, 25 min"
        var cardio: String?
    }

    struct NextSet: Codable, Equatable, Sendable {
        var slotID: UUID
        var name: String
        /// "Seat 4"
        var detail: String
        /// Counted from 1.
        var number: Int
        /// The loads that exist here, lightest first.
        var loads: [Load]
        /// Position of the suggestion in `loads`.
        var load: Int
        /// "kg"
        var unit: String
        var reps: Int
        /// The repetitions are seconds.
        var isTimed = false
        /// A test: `reps` is only where the crown starts, and nothing is saved before it was turned.
        var needsCount = false
        /// The rest before this set.
        var rest: ClosedRange<Date>?
    }

    struct Load: Codable, Equatable, Sendable {
        var grams: Int
        /// "45", or "+15" with a belt
        var label: String
    }

    struct Cardio: Codable, Equatable, Sendable {
        /// "Treadmill"
        var name: String
        var clock: CardioClock
        /// "5.5 km/h, 3 %"
        var detail: String
    }

    var language: AppLanguage
    var screen: Screen
    /// Messages can overtake each other. Older ones are ignored.
    var sentAt = Date.now

    /// Whether the pulse is worth measuring.
    var isTraining: Bool {
        switch screen {
        case .setup, .start: false
        case .set, .allDone, .needsPhone, .cardio: true
        }
    }

    func hasSameContent(as other: WatchState?) -> Bool { language == other?.language && screen == other?.screen }
}

/// What can be tapped on the Watch.
nonisolated enum WatchAction: Codable, Equatable, Sendable {
    /// Only asks how things are.
    case refresh
    case startWorkout
    case finishSet(slotID: UUID, number: Int, grams: Int, reps: Int)
    case extendRest
    case endRest
    case finishWorkout
    case startCardio
    case toggleCardio
    /// - Parameter endedAt: When the clock was stopped. The question comes after that.
    case finishCardio(feeling: CardioFeeling, endedAt: Date)
}

/// Both sides speak the same small language: one value per message.
nonisolated enum WatchMessage {
    private static let key = "encore"

    static func encode(_ value: some Encodable) -> [String: Any] {
        [key: (try? JSONEncoder().encode(value)) ?? Data()]
    }

    /// `nil` if the other side has another version of the app.
    static func decode<Value: Decodable>(_ type: Value.Type, from message: [String: Any]) -> Value? {
        (message[key] as? Data).flatMap { try? JSONDecoder().decode(type, from: $0) }
    }
}
