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
