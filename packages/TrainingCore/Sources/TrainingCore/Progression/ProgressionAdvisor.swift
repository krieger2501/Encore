/// Suggests what to do next on one machine.
///
/// The rule is double progression: add repetitions first, then load. The first set leads, because whoever trains to
/// failure is tired in the ones after it. A heavier load is only suggested once the first set is likely to still reach
/// the lower end of the repetition range. Sets beyond the planned ones never hold anything back.
public struct ProgressionAdvisor: Sendable {
    public enum Suggestion: Equatable, Sendable {
        /// No history on this machine yet: find a suitable load.
        case calibrate
        /// Move up and start again at the lower end of the range.
        case increaseLoad(to: Weight)
        /// Keep the load. `targets` is the next small step, `goal` the repetitions of the first set that unlock the next load.
        case addReps(load: Weight, targets: [Int], goal: Int?)
        /// The top load was not used for all sets yet: use it for every set.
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
        guard let latest = sessions.first, let load = topLoad(of: latest) else { return .calibrate }

        if sessions.count > 1, isBelowRange(latest), isBelowRange(sessions[1]),
            let lighter = ladder.previous(before: load) {
            return .stepBack(to: lighter)
        }

        var targets = Array(latest.filter { $0.load == load }.map(\.reps).prefix(plannedSets))
        // Whoever stops early has still done the set that leads.
        let stoppedEarly = latest.count < plannedSets && targets.count == latest.count
        guard targets.count >= plannedSets || stoppedEarly, let first = targets.first else { return .completeSets(load: load) }
        for index in targets.count..<max(targets.count, plannedSets) {
            targets.append(earlierReps(of: index, at: load, in: sessions) ?? targets[index - 1])
        }

        let goal = goal(at: load)
        if let nextLoad = ladder.next(after: load), let goal, first >= goal {
            return .increaseLoad(to: nextLoad)
        }
        targets[0] += 1
        return .addReps(load: load, targets: targets, goal: goal)
    }

    /// The repetitions of the first set that unlock the load after this one. `nil` on the last plate.
    public func goal(at load: Weight) -> Int? {
        ladder.next(after: load).map { nextLoad in
            let needed = Strength.repsNeeded(
                at: load, toReach: nextLoad, minimumReps: range.lowerBound, baseLoad: baseLoad)
            return max(range.upperBound, needed ?? range.upperBound)
        }
    }

    /// The heaviest load of the planned sets. A heavier one afterwards was an extra.
    func topLoad(of session: [SetRecord]) -> Weight? {
        session.prefix(plannedSets).map(\.load).max()
    }

    /// What a set that was left out had the last time it was done.
    private func earlierReps(of index: Int, at load: Weight, in sessions: [[SetRecord]]) -> Int? {
        sessions.lazy.map { $0.filter { $0.load == load } }.first { $0.count > index }?[index].reps
    }

    private func isBelowRange(_ session: [SetRecord]) -> Bool {
        session.prefix(plannedSets).allSatisfy { $0.reps < range.lowerBound }
    }
}
