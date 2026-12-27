/// Training history in a neutral form, before gyms and exercises are mapped.
///
/// Every connector produces this type, so the guided import works the same for all sources.
public struct ImportedHistory: Equatable, Sendable {
    /// Workouts in chronological order.
    public var workouts: [ImportedWorkout]
    /// Lines the connector did not understand. They are shown to the user instead of being dropped silently.
    public var unreadLines: [UnreadLine]

    public init(workouts: [ImportedWorkout], unreadLines: [UnreadLine] = []) {
        self.workouts = workouts
        self.unreadLines = unreadLines
    }

    public struct UnreadLine: Equatable, Sendable {
        public var number: Int
        public var text: String

        public init(number: Int, text: String) {
            self.number = number
            self.text = text
        }
    }
}

public struct ImportedWorkout: Equatable, Sendable {
    public var title: String
    public var start: LocalTimestamp
    public var durationInMinutes: Int?
    public var exercises: [ImportedExercise]

    public init(title: String, start: LocalTimestamp, durationInMinutes: Int?, exercises: [ImportedExercise]) {
        self.title = title
        self.start = start
        self.durationInMinutes = durationInMinutes
        self.exercises = exercises
    }
}

public struct ImportedExercise: Equatable, Sendable {
    public var key: ExerciseKey
    public var targetReps: Int?
    /// Exercises of one workout that share a number were done as a superset.
    public var superset: Int?
    /// How many of the last sets were drop sets.
    public var dropSets: Int
    public var sets: [ImportedSet]

    public init(key: ExerciseKey, targetReps: Int?, superset: Int?, dropSets: Int, sets: [ImportedSet]) {
        self.key = key
        self.targetReps = targetReps
        self.superset = superset
        self.dropSets = dropSets
        self.sets = sets
    }
}

/// Name and equipment exactly as written in the source.
public struct ExerciseKey: Hashable, Codable, Sendable {
    public var name: String
    public var equipment: String

    public init(name: String, equipment: String) {
        self.name = name
        self.equipment = equipment
    }
}

public enum ImportedSet: Equatable, Sendable {
    case lifted(SetRecord)
    /// Load relative to body weight. Negative means assistance.
    case bodyWeight(SetRecord)
    case timed(seconds: Int)

    public var record: SetRecord? {
        switch self {
        case .lifted(let record), .bodyWeight(let record): record
        case .timed: nil
        }
    }
}
