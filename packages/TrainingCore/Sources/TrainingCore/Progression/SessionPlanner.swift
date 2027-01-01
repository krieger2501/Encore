/// Turns the history on one machine into the starting point of today's session.
public struct SessionPlanner: Sendable {
    public struct PastSession: Sendable {
        public var sets: [SetRecord]
        /// How it felt at the end, if somebody was asked.
        public var effort: Effort?
        /// The repetitions it was planned with. `nil` if nobody knows.
        public var range: ClosedRange<Int>?

        public init(sets: [SetRecord], effort: Effort? = nil, range: ClosedRange<Int>? = nil) {
            self.sets = sets
            self.effort = effort
            self.range = range
        }

        /// Heavy and light sets say little about each other, so each level has its own history.
        public func fits(_ level: RepLevel) -> Bool { range.map { RepLevel(closestTo: $0) == level } ?? true }
    }

    public enum Reason: Equatable, Sendable {
        /// First time here. The load is only a careful guess.
        case firstTime
        case heavier
        case moreReps
        /// The load was not used for every set yet.
        case allSets
        /// The next step is large and the last session was hard, so the same once more.
        case onceMore
        /// Two weak sessions in a row.
        case lighter
        case afterBreak
        /// The first time at this level. The load is worked out from another one.
        case otherLevel
        /// No suggestion, only the numbers from last time.
        case lastTime
    }

    public struct Session: Equatable, Sendable {
        public var load: Weight
        /// One target per planned set.
        public var reps: [Int]
        public var reason: Reason
    }

    /// Stands in for the body weight until it is known. The needed repetitions hardly depend on it:
    /// between 60 and 100 kg they differ by one at most.
    public static let assumedBodyWeight = Weight.kilograms(75)

    public var advisor: ProgressionAdvisor

    public init(advisor: ProgressionAdvisor) {
        self.advisor = advisor
    }

    /// - Parameters:
    ///   - history: Past sessions on this machine, newest first.
    ///   - firstLoad: Where to begin without any history.
    ///   - isRestarting: The first time after a long break, and the user wants to start lighter.
    public func session(after history: [PastSession], firstLoad: Weight, isRestarting: Bool = false) -> Session {
        var all = history.filter { !$0.sets.isEmpty }
        // The first session ever began with a test.
        if let first = all.last { all[all.count - 1].sets = FirstTest.settled(first.sets, range: first.range ?? advisor.range) }
        let level = RepLevel(closestTo: advisor.range)
        let history = all.filter { $0.fits(level) }
        let isSecondTime = history.count == 1 && all.last?.fits(level) == true
        let low = advisor.range.lowerBound

        if history.isEmpty, let other = all.first, let load = load(after: other) {
            let restart = isRestarting ? TrainingBreak.restartLoad(after: load, on: advisor.ladder) : load
            return Session(load: available(restart), reps: targets([], fill: low), reason: isRestarting ? .afterBreak : .otherLevel)
        }

        guard let last = history.first, let lastLoad = advisor.topLoad(of: last.sets) else {
            return Session(load: available(firstLoad), reps: targets([], fill: low), reason: .firstTime)
        }
        if isRestarting {
            let load = TrainingBreak.restartLoad(after: lastLoad, on: advisor.ladder)
            return Session(load: available(load), reps: targets([], fill: low), reason: .afterBreak)
        }

        switch advisor.suggestion(for: history.map(\.sets)) {
        case .calibrate:
            return Session(load: available(firstLoad), reps: targets([], fill: low), reason: .firstTime)
        case .increaseLoad(let load)
        where last.effort == .hard && Effort.isLargeStep(from: lastLoad, to: load, baseLoad: advisor.baseLoad):
            let reps = last.sets.filter { $0.load == lastLoad }.map(\.reps)
            return Session(load: available(lastLoad), reps: targets(reps, fill: low), reason: .onceMore)
        case .increaseLoad(let load):
            // One session says little about a load that was still far too light, so the way up can be a longer one.
            let first = last.sets.first { $0.load == lastLoad }
            let found = isSecondTime && last.effort != .hard
                ? first.map { FirstTest(range: advisor.range, baseLoad: advisor.baseLoad).nextLoad(after: $0, on: advisor.ladder) } : nil
            return Session(load: max(load, found ?? load), reps: targets([], fill: low), reason: .heavier)
        case .addReps(let load, let reps, _):
            return Session(load: available(load), reps: targets(reps, fill: low), reason: .moreReps)
        case .completeSets(let load):
            return Session(load: available(load), reps: targets([], fill: low), reason: .allSets)
        case .stepBack(let load):
            return Session(load: load, reps: targets([], fill: low), reason: .lighter)
        }
    }

    /// The last session again, for users who do not want suggestions.
    public func repetition(of history: [PastSession], firstLoad: Weight) -> Session {
        guard let last = history.first(where: { !$0.sets.isEmpty }), let load = last.sets.map(\.load).max() else {
            return session(after: [], firstLoad: firstLoad)
        }
        let reps = last.sets.filter { $0.load == load }.map(\.reps)
        return Session(
            load: available(load), reps: targets(reps, fill: reps.last ?? advisor.range.lowerBound), reason: .lastTime)
    }

    /// The heaviest load that leaves one repetition more than the lower end, as hard as the first set of another level was.
    private func load(after session: PastSession) -> Weight? {
        guard let known = advisor.topLoad(of: session.sets), let reps = session.sets.first(where: { $0.load == known })?.reps else { return nil }
        guard (known + advisor.baseLoad) > .zero else { return known }
        let possible = advisor.ladder.loads.last { load in
            load + advisor.baseLoad > .zero
                && Strength.equalReps(at: load, as: reps, with: known, baseLoad: advisor.baseLoad) > advisor.range.lowerBound
        }
        return possible ?? advisor.ladder.loads.first ?? known
    }

    /// The machine may have been changed since the last session.
    private func available(_ load: Weight) -> Weight {
        advisor.ladder.closest(notAbove: load) ?? load
    }

    private func targets(_ reps: [Int], fill: Int) -> [Int] {
        (0..<advisor.plannedSets).map { reps.indices.contains($0) ? reps[$0] : fill }
    }
}
