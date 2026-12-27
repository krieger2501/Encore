/// Suggests what to do next on one machine.
///
/// The rule is double progression: add repetitions first, then load. A heavier load is only suggested
/// once it is likely to still allow the lower end of the repetition range.
public struct ProgressionAdvisor: Sendable {
    public enum Suggestion: Equatable, Sendable {
        /// No history on this machine yet: find a suitable load.
        case calibrate
        /// Move up and start again at the lower end of the range.
        case increaseLoad(to: Weight)
        /// Keep the load. `targets` is the next small step, `goal` the repetitions per set that unlock the next load.
        case addReps(load: Weight, targets: [Int], goal: Int?)
        /// The top load was not used for all planned sets yet: use it for every set.
        case completeSets(load: Weight)
        /// Two sessions in a row stayed below the range.
        case stepBack(to: Weight)
    }

    public var range: ClosedRange<Int>
    public var plannedSets: Int
    public var ladder: LoadLadder
    public var baseLoad: Weight

    public init(range: ClosedRange<Int>, plannedSets: Int, ladder: LoadLadder, baseLoad: Weight = .zero) {
        self.range = range
        self.plannedSets = plannedSets
        self.ladder = ladder
        self.baseLoad = baseLoad
    }

    /// - Parameter sessions: Working sets per session on this machine, newest first.
    public func suggestion(for sessions: [[SetRecord]]) -> Suggestion {
        let sessions = sessions.filter { !$0.isEmpty }
        guard let latest = sessions.first, let load = latest.map(\.load).max() else { return .calibrate }

        if sessions.count > 1, isBelowRange(latest), isBelowRange(sessions[1]),
            let lighter = ladder.previous(before: load) {
            return .stepBack(to: lighter)
        }

        let reps = latest.filter { $0.load == load }.map(\.reps)
        guard reps.count >= plannedSets, let weakest = reps.min() else { return .completeSets(load: load) }

        let nextLoad = ladder.next(after: load)
        let goal = nextLoad.map { nextLoad in
            let needed = Strength.repsNeeded(
                at: load, toReach: nextLoad, minimumReps: range.lowerBound, baseLoad: baseLoad)
            return max(range.upperBound, needed ?? range.upperBound)
        }
        if let nextLoad, let goal, weakest >= goal {
            return .increaseLoad(to: nextLoad)
        }

        var targets = reps
        if let index = reps.firstIndex(of: weakest) { targets[index] += 1 }
        return .addReps(load: load, targets: targets, goal: goal)
    }

    private func isBelowRange(_ session: [SetRecord]) -> Bool {
        session.allSatisfy { $0.reps < range.lowerBound }
    }
}
