/// What one workout brought in the weekly duel of a crew.
public struct DuelGain: Hashable, Sendable {
    /// One sentence about the others, the nicest one that is true.
    public enum Standing: Hashable, Sendable {
        /// This person was ahead or level before.
        case passed(String)
        case level(String)
        /// The next one up, and how many plates are missing.
        case behind(String, by: Int)
        case stillAhead
    }

    public var crew: String
    public var plates: Int
    /// `nil` if nobody else has plates to compare with.
    public var standing: Standing?

    /// - Parameters:
    ///   - before: Own plates of this week without the workout.
    ///   - after: The same with it.
    ///   - knowsOthers: Off if the plates of the others are from an older week.
    /// - Returns: `nil` if the workout changed nothing in this crew, or the crew does not see it.
    public init?(in crew: Crew, before: Int, after: Int, knowsOthers: Bool = true) {
        guard crew.hasDuel, crew.members.count > 1, after > before, let me = crew.myself, me.shares?.plates == true else { return nil }
        self.crew = crew.name
        plates = after - before
        guard knowsOthers else { return }
        let others = crew.members.filter { $0.id != crew.me && !$0.isAway }
            .compactMap { member in member.plates.map { (name: member.name, plates: $0) } }
            .filter { $0.plates > 0 }
        // The first one wins if two have the same number, as in the columns.
        func highest(_ isIncluded: (Int) -> Bool) -> (name: String, plates: Int)? {
            others.filter { isIncluded($0.plates) }.reduce(nil) { best, next in
                if let best, best.plates >= next.plates { best } else { next }
            }
        }
        if let passed = highest({ before <= $0 && $0 < after }) {
            standing = .passed(passed.name)
        } else if let level = highest({ $0 == after }) {
            standing = .level(level.name)
        } else if let next = others.filter({ $0.plates > after }).min(by: { $0.plates < $1.plates }) {
            standing = .behind(next.name, by: next.plates - after)
        } else if !others.isEmpty {
            standing = .stillAhead
        }
    }

    /// One is enough after a workout, even with several crews: the one where the most happened.
    public static func best(of gains: [DuelGain]) -> DuelGain? {
        gains.enumerated().min { ($0.element.rank, $0.offset) < ($1.element.rank, $1.offset) }?.element
    }

    private var rank: Int {
        switch standing {
        case .passed: 0
        case .level: 1
        case .behind(_, let plates): 1 + plates
        case .stillAhead: 20
        case nil: 21
        }
    }
}
