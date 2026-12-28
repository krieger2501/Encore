/// Estimates how long a day takes, and picks what matters most when there is not enough time for all of it.
public enum ShortWorkout {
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
    /// Exercises for more muscles are too tiring to do in turns.
    static let mostMusclesInPair = 2

    /// Whole minutes for exercises done in turns. Pass the sets of each.
    public static func minutes(sets: [Int], restSeconds: Int) -> Int {
        let work = sets.reduce(0) { $0 + setupSeconds + $1 * setSeconds }
        return (work + (sets.max() ?? 0) * restSeconds + 59) / 60
    }

    /// The whole day as planned.
    public static func blocks(of exercises: [Exercise], restInTurns: Int = Rest.inTurns) -> [Block] {
        blocks(of: Array(exercises.indices), links: plannedLinks(exercises.indices.map { $0 }, exercises), exercises, restInTurns)
    }

    /// What fits into the time, in training order.
    ///
    /// First come exercises for muscles that nothing chosen has trained yet, exercises for many muscles before
    /// those for few. What still fits after that is filled up in the same order. If one does not fit, small exercises
    /// for different muscles are done in turns, as long as that makes room for it.
    public static func selection(from exercises: [Exercise], minutes: Int, restInTurns: Int = Rest.inTurns) -> [Block] {
        func muscles(_ index: Int) -> Int {
            exercises[index].definition.direct.count + exercises[index].definition.indirect.count
        }
        let order = exercises.indices.sorted { (-muscles($0), $0) < (-muscles($1), $1) }
        var best: [Block] = []
        var trained: Set<Muscle> = []

        func take(_ index: Int) {
            let chosen = (best.flatMap(\.indices) + [index]).sorted()
            var links = plannedLinks(chosen, exercises)
            var blocks = Self.blocks(of: chosen, links: links, exercises, restInTurns)
            for position in chosen.indices.dropLast().reversed() where total(blocks) > minutes {
                let (first, second) = (chosen[position], chosen[position + 1])
                let isFree = !links.contains(first) && !links.contains(second)
                    && (position == 0 || !links.contains(chosen[position - 1]))
                guard isFree, max(muscles(first), muscles(second)) <= mostMusclesInPair,
                    exercises[first].definition.direct.isDisjoint(with: exercises[second].definition.direct)
                else { continue }
                links.insert(first)
                blocks = Self.blocks(of: chosen, links: links, exercises, restInTurns)
            }
            guard total(blocks) <= minutes else { return }
            best = blocks
            trained.formUnion(exercises[index].definition.direct)
        }

        for index in order where trained.isDisjoint(with: exercises[index].definition.direct) { take(index) }
        for index in order where !best.contains(where: { $0.indices.contains(index) }) { take(index) }
        return best
    }

    public static func total(_ blocks: [Block]) -> Int {
        blocks.reduce(0) { $0 + $1.minutes }
    }

    /// Exercises that the plan does in turns with the next one, if both are chosen.
    private static func plannedLinks(_ chosen: [Int], _ exercises: [Exercise]) -> Set<Int> {
        Set(chosen.filter { exercises[$0].pairsWithNext && chosen.contains($0 + 1) })
    }

    /// - Parameter links: Exercises that are done in turns with the next chosen one.
    private static func blocks(
        of chosen: [Int], links: Set<Int>, _ exercises: [Exercise], _ restInTurns: Int
    ) -> [Block] {
        var groups: [[Int]] = []
        for index in chosen {
            if let last = groups.last?.last, links.contains(last) {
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
}
