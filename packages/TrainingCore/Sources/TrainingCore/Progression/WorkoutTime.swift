/// Estimates how long a day takes.
public enum WorkoutTime {
    public struct Exercise: Sendable {
        public var definition: ExerciseDefinition
        public var sets: Int
        /// The plan already does it in turns with the one behind it.
        public var pairsWithNext: Bool
        /// Rest after a set, in seconds.
        public var rest: Int

        public init(definition: ExerciseDefinition, sets: Int, pairsWithNext: Bool = false, rest: Int = Rest.medium) {
            self.rest = rest
            self.definition = definition
            self.sets = sets
            self.pairsWithNext = pairsWithNext
        }
    }

    /// One exercise, or several that are done in turns with a rest only after each round.
    public struct Block: Equatable, Sendable {
        public var indices: [Int]
        public var minutes: Int
    }

    /// Finding the machine and setting it up.
    static let setupSeconds = 90
    static let setSeconds = 45

    /// Whole minutes for exercises done in turns. Pass the sets of each.
    public static func minutes(sets: [Int], restSeconds: Int) -> Int {
        let work = sets.reduce(0) { $0 + setupSeconds + $1 * setSeconds }
        return (work + (sets.max() ?? 0) * restSeconds + 59) / 60
    }

    /// The whole day as planned.
    public static func blocks(of exercises: [Exercise], restInTurns: Int = Rest.inTurns) -> [Block] {
        var groups: [[Int]] = []
        for index in exercises.indices {
            if index > 0, exercises[index - 1].pairsWithNext {
                groups[groups.count - 1].append(index)
            } else {
                groups.append([index])
            }
        }
        return groups.map { group in
            let rest = group.count > 1 ? restInTurns : exercises[group[0]].rest
            return Block(indices: group, minutes: minutes(sets: group.map { exercises[$0].sets }, restSeconds: rest))
        }
    }

    public static func total(_ blocks: [Block]) -> Int {
        blocks.reduce(0) { $0 + $1.minutes }
    }
}
