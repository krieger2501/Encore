/// Weeks in a row with as many training days as the plan asks for.
///
/// It is played through from the first workout to today and never stored, so a deleted or imported workout needs no repair.
/// A rest day costs nothing, and the running week cannot end a run.
public struct WeekStreak: Equatable, Sendable {
    public enum State: Equatable, Sendable {
        case full
        /// Missed, but a joker kept the run alive. It does not count as a week.
        case saved
        /// Time off. It counts for nothing and ends nothing.
        case paused
        case missed
        /// The current week, as long as it is not full.
        case running
    }

    public struct Week: Equatable, Sendable {
        public var number: Int
        /// Days with a workout.
        public var trained: Int
        public var target: Int
        public var state: State
    }

    /// Full weeks it takes to earn a joker. There is never more than one.
    public static let weeksPerJoker = 4

    /// Full weeks of the current run.
    public private(set) var count = 0
    public private(set) var best = 0
    /// The last full week of the best run.
    public private(set) var bestEnd: Int?
    public private(set) var hasJoker = false
    /// Every week since the first workout, oldest first. The last one is the current week.
    public private(set) var weeks: [Week] = []

    private var towardsJoker = 0

    /// - Parameters:
    ///   - trained: Training days per week, by the number of the week.
    ///   - target: How many it takes for a week to be full.
    ///   - paused: Weeks with time off.
    ///   - current: The number of the running week. Later ones are ignored.
    public init(trained: [Int: Int], paused: Set<Int> = [], current: Int, target: (Int) -> Int) {
        let first = trained.filter { $0.value > 0 }.keys.min() ?? current
        for number in min(first, current)...current {
            add(number, trained: trained[number] ?? 0, target: max(1, target(number)), isPaused: paused.contains(number), isCurrent: number == current)
        }
    }

    /// Full weeks until the next joker. `nil` if there is one already.
    public var weeksToJoker: Int? { hasJoker ? nil : Self.weeksPerJoker - towardsJoker }

    public var current: Week? { weeks.last }

    /// A joker saved the run last week.
    public var wasJustSaved: Bool { count > 0 && weeks.dropLast().last?.state == .saved }

    private mutating func add(_ number: Int, trained: Int, target: Int, isPaused: Bool, isCurrent: Bool) {
        let state: State
        if trained >= target {
            state = .full
            count += 1
            if count > best { (best, bestEnd) = (count, number) }
            if !hasJoker {
                towardsJoker += 1
                if towardsJoker == Self.weeksPerJoker { (hasJoker, towardsJoker) = (true, 0) }
            }
        } else if isCurrent {
            state = .running
        } else if isPaused {
            state = .paused
        } else if hasJoker {
            state = .saved
            hasJoker = false
        } else {
            state = .missed
            (count, towardsJoker) = (0, 0)
        }
        weeks.append(Week(number: number, trained: trained, target: target, state: state))
    }
}
