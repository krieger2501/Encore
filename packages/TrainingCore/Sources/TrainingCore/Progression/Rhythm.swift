/// Where somebody is in a plan whose days follow each other, whatever the weekday.
///
/// A missed day is never lost: the next training day waits, and everything behind it moves along.
public struct Rhythm: Equatable, Sendable {
    /// A finished training day of the plan.
    public struct Trained: Equatable, Sendable {
        /// Position in the plan.
        public var day: Int
        public var daysAgo: Int
        /// It was done instead of the day that was up, and that day still comes.
        public var keepsDue: Bool

        public init(day: Int, daysAgo: Int, keepsDue: Bool = false) {
            self.day = day
            self.daysAgo = daysAgo
            self.keepsDue = keepsDue
        }
    }

    private let isRest: [Bool]
    // Days are counted through all rounds: with six days, 7 is the second day of the second round.
    private var position = -1
    /// Days behind the position that are done already.
    private var ahead: Set<Int> = []
    /// Before the first workout nobody has to rest.
    private var daysSince = Int.max

    /// - Parameters:
    ///   - isRest: One value per plan day.
    ///   - trained: The latest training days, oldest first.
    public init(isRest: [Bool], trained: [Trained]) {
        self.isRest = isRest
        for entry in trained where isRest.indices.contains(entry.day) {
            train(entry.day, keepsDue: entry.keepsDue)
            daysSince = entry.daysAgo
        }
    }

    /// The day that is up today, rest days included. `nil` for an empty plan.
    public var today: Int? { isRest.isEmpty ? nil : upToday % isRest.count }

    /// Counts the rounds. A rest day at the end still belongs to the round before it.
    public var round: Int { isRest.isEmpty ? 0 : upToday / isRest.count }

    /// Training days that are still to come in this round, in their order.
    public var left: [Int] {
        guard !isRest.isEmpty else { return [] }
        return (upToday..<(round + 1) * isRest.count).filter { !ahead.contains($0) && !isRest[$0 % isRest.count] }.map { $0 % isRest.count }
    }

    /// The training day that is up, today or after a rest.
    public var due: Int? {
        isRest.contains(false) ? next(restDaysPassed: .max) % isRest.count : nil
    }

    /// Plays through a workout of today.
    /// - Parameter keepsDue: Whether the day that was up comes afterwards. Otherwise it is skipped.
    public mutating func train(_ day: Int, keepsDue: Bool = false) {
        guard isRest.indices.contains(day) else { return }
        let count = isRest.count
        daysSince = 0
        let due = next(restDaysPassed: .max)
        if keepsDue, day != due % count {
            // A rest day in between is over now.
            position = due - 1
            // In the same round it does not come a second time. A day of the round before is simply done once more.
            let early = due - due % count + day
            if early > due { ahead.insert(early) }
            return
        }
        position += (day - position % count + count - 1) % count + 1
        ahead = ahead.filter { $0 > position }
    }

    /// The days after today, one per calendar day, if every workout is done when it is up.
    /// - Parameters:
    ///   - hasTrained: Whether today is over already.
    ///   - last: Stops after this round, because another plan follows.
    public func coming(_ count: Int, hasTrained: Bool, until last: Int = .max) -> [Int] {
        var rhythm = self
        var days: [Int] = []
        if !hasTrained { rhythm.finishDay() }
        for _ in 0..<count {
            if rhythm.daysSince < .max { rhythm.daysSince += 1 }
            guard let day = rhythm.today, rhythm.round <= last else { break }
            days.append(day)
            rhythm.finishDay()
        }
        return days
    }

    /// Today's day, counted through all rounds.
    private var upToday: Int { next(restDaysPassed: daysSince == .max ? .max : daysSince - 1) }

    private mutating func finishDay() {
        if let today, !isRest[today] { train(today) }
    }

    /// The first day behind the position that is neither done nor a rest that is over.
    private func next(restDaysPassed: Int) -> Int {
        var day = position + 1
        var restDaysPassed = restDaysPassed
        // Two rounds are enough: a round of the plan can be done ahead at most once.
        for _ in 0..<(2 * isRest.count) {
            if ahead.contains(day) {
                day += 1
            } else if isRest[day % isRest.count], restDaysPassed > 0 {
                // A rest day takes one calendar day. After that the next training day waits, however long it takes.
                day += 1
                if restDaysPassed < .max { restDaysPassed -= 1 }
            } else {
                break
            }
        }
        return day
    }
}
