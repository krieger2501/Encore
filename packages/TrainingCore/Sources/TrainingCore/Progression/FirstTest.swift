/// The first set of an exercise without any history is a test: as many clean repetitions as possible, up to a limit. Its
/// result finds the load of the next set, so nobody has to guess how many more were possible.
public struct FirstTest: Sendable {
    public let range: ClosedRange<Int>
    /// Nobody should go to the limit the first time with a bar above them or with free weights on their legs.
    public let isCareful: Bool
    /// What of the body moves as well.
    public let baseLoad: Weight

    /// From here on the load is clearly too light, and more repetitions would say nothing new.
    static let mostReps = 15
    static let mostCarefulReps = 10
    /// A step up is never larger than this share of what was moved.
    static let largestStep = 1.35

    public init(range: ClosedRange<Int>, isCareful: Bool = false, baseLoad: Weight = .zero) {
        (self.range, self.isCareful, self.baseLoad) = (range, isCareful, baseLoad)
    }

    public init(_ exercise: ExerciseDefinition, range: ClosedRange<Int>, baseLoad: Weight = .zero) {
        let isFreeOnLegs = exercise.equipment == .dumbbell && exercise.region == .legs
        let isSquat = ["hack-squat", "pendulum-squat"].contains(exercise.id)
        self.init(range: range, isCareful: exercise.usesBar || isFreeOnLegs || isSquat, baseLoad: baseLoad)
    }

    /// Time is no test, and the body alone cannot be made lighter.
    public static func isPossible(for exercise: ExerciseDefinition, with firstLoad: Weight) -> Bool {
        !exercise.isTimed && firstLoad != .zero
    }

    /// Where the test ends, even if more would be possible.
    public var limit: Int { max(range.upperBound, isCareful ? Self.mostCarefulReps : Self.mostReps) }

    /// What the screen starts with. Whoever leaves it there keeps about the same load.
    public var usualReps: Int { max(range.lowerBound, isCareful ? 8 : 10) }

    /// The load for the next set.
    public func nextLoad(after set: SetRecord, on ladder: LoadLadder) -> Weight {
        let isAtLimit = set.reps >= limit
        if set.reps < range.lowerBound {
            let lighter = ladder.previous(before: set.load) ?? set.load
            return min(lighter, ladder.closest(notAbove: load(for: range.upperBound, after: set)) ?? lighter)
        }
        guard set.reps > range.upperBound || isAtLimit else { return set.load }
        // At the limit the result is only a minimum. Somebody who had nothing left then still gets into the range.
        let wanted = load(for: isAtLimit ? range.lowerBound : range.upperBound, after: set)
        if let heavier = ladder.closest(notAbove: wanted), heavier > set.load { return heavier }
        guard let next = ladder.next(after: set.load) else { return set.load }
        let isSmallStep = Double((next + baseLoad).grams) <= Double((set.load + baseLoad).grams) * Self.largestStep
        return isSmallStep && (isAtLimit || reps(at: next, after: set) >= range.lowerBound) ? next : set.load
    }

    /// What to expect in the next set. The first one was hard, so it is one repetition less. At the limit there was more in it.
    public func nextReps(at load: Weight, after set: SetRecord) -> Int {
        min(range.upperBound, max(set.reps >= limit ? range.lowerBound : 1, reps(at: load, after: set) - 1))
    }

    private func reps(at load: Weight, after set: SetRecord) -> Int {
        Strength.equalReps(at: load, as: set.reps, with: set.load, baseLoad: baseLoad)
    }

    private func load(for reps: Int, after set: SetRecord) -> Weight {
        let total = Double((set.load + baseLoad).grams) * (1 + Double(set.reps) / 30) / (1 + Double(reps) / 30)
        return Weight(grams: Int(total + 1e-6)) - baseLoad
    }

    /// The very first session without the test in it, for everything that compares or builds on it. If the test led to
    /// another load, the set after it stands in for it. Otherwise a load that was far too heavy would stay the one to beat.
    public static func settled(_ sets: [SetRecord], range: ClosedRange<Int>) -> [SetRecord] {
        guard sets.count > 1 else { return sets }
        let (test, second) = (sets[0], sets[1])
        let wasTooLight = test.reps >= range.upperBound && second.load > test.load
        let wasTooHeavy = test.reps < range.lowerBound && second.load < test.load
        return wasTooLight || wasTooHeavy ? [second] + sets.dropFirst() : sets
    }
}
