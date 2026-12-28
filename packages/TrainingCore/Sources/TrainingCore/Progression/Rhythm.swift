/// Finds the day of the plan that is up next.
public enum Rhythm {
    /// - Parameters:
    ///   - isRest: One value per plan day.
    ///   - lastTrained: Position of the last finished training day, `nil` before the first one.
    ///   - daysSince: Calendar days since then.
    /// - Returns: `nil` for an empty plan.
    public static func nextDay(isRest: [Bool], lastTrained: Int?, daysSince: Int) -> Int? {
        guard !isRest.isEmpty else { return nil }
        guard let lastTrained, isRest.indices.contains(lastTrained) else {
            return isRest.firstIndex(of: false) ?? 0
        }
        var day = (lastTrained + 1) % isRest.count
        // A rest day takes one calendar day. After that the next training day waits, however long it takes.
        var restDaysPassed = daysSince - 1
        for _ in isRest where isRest[day] && restDaysPassed > 0 {
            day = (day + 1) % isRest.count
            restDaysPassed -= 1
        }
        return day
    }

    /// The days that are already done in the current round of the plan.
    /// - Parameters:
    ///   - next: The day that is up next, from `nextDay`.
    ///   - trained: Positions of the finished training days, newest first.
    public static func doneDays(next: Int, trained: [Int]) -> Set<Int> {
        var done: Set<Int> = []
        // Going back in time the position falls. Where it rises again, the round before ends.
        for day in trained {
            guard day < (done.min() ?? next) else { break }
            done.insert(day)
        }
        return done
    }
}
