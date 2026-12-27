/// Picks what matters most when there is not enough time for the whole day.
public enum ShortWorkout {
    public struct Exercise: Sendable {
        public var definition: ExerciseDefinition
        public var sets: Int

        public init(definition: ExerciseDefinition, sets: Int) {
            self.definition = definition
            self.sets = sets
        }
    }

    /// Finding the machine and setting it up.
    static let setupSeconds = 90
    static let setSeconds = 45

    /// Whole minutes for one exercise, with a rest after every set.
    public static func minutes(sets: Int, restSeconds: Int) -> Int {
        (setupSeconds + sets * (setSeconds + restSeconds) + 59) / 60
    }

    /// Indices of the exercises that fit, in training order.
    ///
    /// First come exercises for muscles that nothing chosen has trained yet, exercises for many muscles before
    /// those for few. What still fits after that is filled up in the same order.
    public static func selection(from exercises: [Exercise], minutes: Int, restSeconds: Int) -> [Int] {
        func muscles(_ index: Int) -> Int {
            exercises[index].definition.direct.count + exercises[index].definition.indirect.count
        }
        let order = exercises.indices.sorted { (-muscles($0), $0) < (-muscles($1), $1) }
        var left = minutes
        var chosen: Set<Int> = []
        var trained: Set<Muscle> = []

        func take(_ index: Int) {
            let needed = Self.minutes(sets: exercises[index].sets, restSeconds: restSeconds)
            guard needed <= left else { return }
            left -= needed
            chosen.insert(index)
            trained.formUnion(exercises[index].definition.direct)
        }

        for index in order where trained.isDisjoint(with: exercises[index].definition.direct) { take(index) }
        for index in order where !chosen.contains(index) { take(index) }
        return chosen.sorted()
    }
}
