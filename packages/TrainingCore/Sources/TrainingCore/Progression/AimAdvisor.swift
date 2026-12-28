/// One change that would fit the goal. Encore only proposes it, the user decides.
public enum AimSuggestion: Equatable, Sendable {
    /// The weight drops too fast. This always comes first.
    case slower(cardio: Int?)
    /// Too many exercises lose strength, so hold for a while.
    case protectStrength
    case moreCardio(Int)
    case eatMore
    /// A muscle gets little work for building.
    case oneMoreSet(Muscle)

    /// The same for the same kind of suggestion, to remember a "no".
    public var id: String {
        switch self {
        case .slower: "slower"
        case .protectStrength: "protectStrength"
        case .moreCardio: "moreCardio"
        case .eatMore: "eatMore"
        case .oneMoreSet: "oneMoreSet"
        }
    }
}

public enum AimAdvisor {
    /// The trend looks back four weeks, so the first days still show the time before.
    static let quietDays = 14
    static let patientDays = 21
    static let mostCardio = 4
    /// Exercises needed before their strength says something.
    static let neededExercises = 4
    static let leastHeld = 0.6
    /// Weekly sets a muscle should get for building.
    static let setsForBuilding = 8.0
    static let mainMuscles: [Muscle] = [
        .chest, .lats, .upperBack, .quads, .hamstrings, .glutes, .sideDelts, .biceps, .triceps,
    ]

    /// - Parameters:
    ///   - days: Since the start of the phase.
    ///   - cardio: Planned sessions per week, `nil` without the module.
    ///   - planned: Sets per muscle in seven days of the plan.
    public static func suggestion(
        for phase: Phase, days: Int, verdict: BodyWeightTrend.Verdict, held: Int, exercises: Int, cardio: Int?,
        planned: [Muscle: Double]
    ) -> AimSuggestion? {
        guard days >= quietDays else { return nil }
        switch phase {
        case .hold:
            return nil
        case .leaner:
            if verdict == .tooLow { return .slower(cardio: cardio.flatMap { $0 > phase.cardioPerWeek ? $0 - 1 : nil }) }
            guard days >= patientDays else { return nil }
            if exercises >= neededExercises, Double(held) < Double(exercises) * leastHeld { return .protectStrength }
            if verdict == .tooHigh, let cardio, cardio < mostCardio { return .moreCardio(cardio + 1) }
            return nil
        case .build:
            if verdict == .tooLow, days >= patientDays { return .eatMore }
            return leastTrained(planned).map(AimSuggestion.oneMoreSet)
        }
    }

    /// The main muscle with the fewest sets. Muscles that are not in the plan at all were left out on purpose.
    static func leastTrained(_ planned: [Muscle: Double]) -> Muscle? {
        mainMuscles.filter { (planned[$0] ?? 0) > 0 && planned[$0]! < setsForBuilding }.min { planned[$0]! < planned[$1]! }
    }
}
