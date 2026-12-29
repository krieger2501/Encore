/// How far a muscle is in the current week.
public enum MuscleWork: Int, Comparable, Sendable {
    case open, started, enough

    public static func < (lhs: Self, rhs: Self) -> Bool { lhs.rawValue < rhs.rawValue }
}

/// Compares the sets of a week with what the plan has in mind for it.
public enum WeekBalance {
    /// Good days and bad days differ, so a little less than planned still counts.
    static let enoughShare = 0.8
    /// Sets for a muscle that is not in the plan.
    static let enoughWithoutPlan = 6.0

    /// About four sets a week are the least that reliably builds muscle. Less than one is an accident.
    static let enoughInPlan = 4.0
    static let littleInPlan = 1.0
    /// Muscles that hardly anybody trains on their own. They work along in the large exercises.
    static let helpers: Set<Muscle> = [.lowerBack, .abductors, .adductors, .forearms, .frontDelts]

    /// Whether a week without this muscle is worth a word.
    public static func isWorthNaming(_ muscle: Muscle) -> Bool {
        ![.adductors, .forearms].contains(muscle)
    }

    static let upper: Set<Muscle> = [.chest, .frontDelts, .sideDelts, .rearDelts, .lats, .upperBack, .biceps, .triceps]
    static let lower: Set<Muscle> = [.quads, .hamstrings, .glutes, .calves]

    /// - Parameters:
    ///   - done: Sets per muscle, from `MuscleVolume`.
    ///   - planned: Sets per muscle in seven days of the plan.
    public static func work(done: [Muscle: Double], planned: [Muscle: Double]) -> [Muscle: MuscleWork] {
        Dictionary(uniqueKeysWithValues: Muscle.allCases.map { muscle in
            let sets = done[muscle] ?? 0
            let goal = planned[muscle].map { $0 * enoughShare } ?? enoughWithoutPlan
            return (muscle, sets <= 0 ? .open : sets >= goal ? .enough : .started)
        })
    }

    /// What a plan does for each muscle in a week.
    public static func work(planned: [Muscle: Double]) -> [Muscle: MuscleWork] {
        Dictionary(uniqueKeysWithValues: Muscle.allCases.map { muscle in
            let sets = planned[muscle] ?? 0
            return (muscle, sets < littleInPlan ? .open : sets < enoughInPlan ? .started : .enough)
        })
    }

    /// Muscles that a plan leaves out, and those that get little from it.
    public static func gaps(planned: [Muscle: Double]) -> (missing: [Muscle], little: [Muscle]) {
        let work = work(planned: planned)
        let own = Muscle.allCases.filter { !helpers.contains($0) }
        return (own.filter { work[$0] == .open }, own.filter { work[$0] == .started })
    }

    public enum Verdict: Equatable, Sendable {
        case nothing, started, upperDone, lowerDone, full
    }

    public static func verdict(_ work: [Muscle: MuscleWork]) -> Verdict {
        func share(_ muscles: Set<Muscle>) -> Double {
            Double(muscles.count { work[$0] == .enough }) / Double(muscles.count)
        }
        let (up, low) = (share(upper), share(lower))
        if work.values.allSatisfy({ $0 == .open }) { return .nothing }
        if up >= 0.75, low >= 0.75 { return .full }
        if up >= 0.6, low < 0.5 { return .upperDone }
        if low >= 0.6, up < 0.5 { return .lowerDone }
        return .started
    }
}
