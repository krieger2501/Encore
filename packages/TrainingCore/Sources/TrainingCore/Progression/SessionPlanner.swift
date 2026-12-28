/// Turns the history on one machine into the starting point of today's session.
public struct SessionPlanner: Sendable {
    public struct PastSession: Sendable {
        public var daysAgo: Int
        public var sets: [SetRecord]
        /// How it felt at the end, if somebody was asked.
        public var effort: Effort?

        public init(daysAgo: Int, sets: [SetRecord], effort: Effort? = nil) {
            self.daysAgo = daysAgo
            self.sets = sets
            self.effort = effort
        }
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
    public func session(after history: [PastSession], firstLoad: Weight) -> Session {
        let history = history.filter { !$0.sets.isEmpty }
        let low = advisor.range.lowerBound

        guard let last = history.first, let lastLoad = last.sets.map(\.load).max() else {
            return Session(load: available(firstLoad), reps: targets([], fill: low), reason: .firstTime)
        }
        if last.daysAgo >= StallDetector.longBreakInDays {
            let load = StallDetector.restartLoad(after: last.daysAgo, lastLoad: lastLoad, ladder: advisor.ladder)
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
            return Session(load: load, reps: targets([], fill: low), reason: .heavier)
        case .addReps where last.effort == .easy, .completeSets where last.effort == .easy:
            // The numbers say wait, the user says it was light.
            let load = advisor.ladder.next(after: lastLoad) ?? lastLoad
            return Session(load: load, reps: targets([], fill: low), reason: load > lastLoad ? .heavier : .allSets)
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

    /// The machine may have been changed since the last session.
    private func available(_ load: Weight) -> Weight {
        advisor.ladder.closest(notAbove: load) ?? load
    }

    private func targets(_ reps: [Int], fill: Int) -> [Int] {
        (0..<advisor.plannedSets).map { reps.indices.contains($0) ? reps[$0] : fill }
    }
}
