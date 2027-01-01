import Foundation
import TrainingCore
import TrainingStore

/// The answer after a time without any training. It counts for every exercise that was not done since.
struct Comeback: Codable, Equatable {
    /// When the last workout before the break ended.
    var lastTrainedAt: Date
    var startsLighter: Bool
}

// What the history says: the next load, plateaus, strength and wins.
extension AppModel {
    private static let stallsKey = "snoozedStalls"

    /// The end of the training before a long break, as long as nobody has said how to come back from it.
    var openBreak: Date? {
        guard settings.showsSuggestions, let last = setup.lastWorkout?.finishedAt, TrainingBreak.isLong(days: Self.days(since: last)),
            comeback?.lastTrainedAt != last
        else { return nil }
        return last
    }

    /// Whether this is the first time since a long break and the user starts lighter. Without an answer that is the way.
    private func isRestarting(after last: Date?) -> Bool {
        guard let last else { return false }
        if let openBreak { return last <= openBreak }
        return comeback.map { $0.startsLighter && last <= $0.lastTrainedAt } ?? false
    }

    /// What to do next with this exercise, based on the sessions on the same machine.
    /// - Parameter ignoresBreak: As if there had been no break.
    func nextSession(
        of exercise: ExerciseDefinition, on machine: Machine?, in gym: Gym, sets: Int, reps: ClosedRange<Int>, ignoresBreak: Bool = false
    ) -> SessionPlanner.Session {
        let loading = Loading(exercise: exercise, machine: machine, equipment: gym.equipment)
        let past = pastSessions(of: exercise, on: machine)
        let isRestarting = !ignoresBreak && isRestarting(after: history(of: exercise.id, on: machine).first?.date)
        if exercise.isTimed {
            return HoldAdvisor.session(
                after: past, sets: sets, ladder: loading.ladder, isRestarting: isRestarting, isSuggesting: settings.showsSuggestions)
        }
        let planner = planner(for: exercise, loading, sets: sets, reps: reps)
        var session = settings.showsSuggestions
            ? planner.session(after: past, firstLoad: loading.firstLoad, isRestarting: isRestarting)
            : planner.repetition(of: past, firstLoad: loading.firstLoad)
        if session.reason == .firstTime, !session.reps.isEmpty, FirstTest.isPossible(for: exercise, with: session.load) {
            session.reps[0] = firstTest(of: exercise, range: reps).usualReps
        }
        return session
    }

    func firstTest(of exercise: ExerciseDefinition, range: ClosedRange<Int>) -> FirstTest {
        FirstTest(exercise, range: range, baseLoad: exercise.bodyLoad(of: bodyWeight))
    }

    /// What the first set ever says about the next one. `nil` if it was no test, for example because the user knows the load
    /// and picked it.
    func nextSet(
        afterTest exercise: WorkoutLog.Exercise, of definition: ExerciseDefinition, on ladder: LoadLadder, planned: SessionPlanner.Session
    ) -> SetRecord? {
        guard planned.reason == .firstTime, let set = exercise.sets.first?.record, set.load == planned.load,
            FirstTest.isPossible(for: definition, with: planned.load)
        else { return nil }
        let test = firstTest(of: definition, range: exercise.slot.minReps...exercise.slot.maxReps)
        let load = test.nextLoad(after: set, on: ladder)
        return SetRecord(load: load, reps: test.nextReps(at: load, after: set))
    }

    /// The last session at this level, or at any other if there was none.
    func lastSession(of exerciseID: String, on machine: Machine?, reps: ClosedRange<Int>) -> PastSession? {
        let sessions = history(of: exerciseID, on: machine)
        return sessions.first { $0.range.fits(reps) } ?? sessions.first
    }

    func pastSessions(of exercise: ExerciseDefinition, on machine: Machine?) -> [SessionPlanner.PastSession] {
        history(of: exercise.id, on: machine).map {
            SessionPlanner.PastSession(sets: $0.sets, effort: $0.effort, range: $0.range)
        }
    }

    func planner(for exercise: ExerciseDefinition, _ loading: Loading, sets: Int, reps: ClosedRange<Int>) -> SessionPlanner {
        SessionPlanner(
            advisor: ProgressionAdvisor(
                range: reps, plannedSets: sets, ladder: loading.ladder,
                baseLoad: exercise.bodyLoad(of: bodyWeight)))
    }

    /// Three sessions without progress, not counting those before the user said to leave it.
    func isStalled(_ exerciseID: String, on machine: Machine?) -> Bool {
        guard settings.showsSuggestions else { return false }
        let snoozed = UserDefaults.standard.dictionary(forKey: Self.stallsKey)?[stallKey(exerciseID, machine)] as? Date
        let known = history(of: exerciseID, on: machine)
        // Another level is another weight, and no step back.
        let sessions = known.filter { $0.date > snoozed ?? .distantPast && $0.range.fits(known.first?.range) }
        var sets = sessions.map(\.sets)
        if let first = sessions.last, first == known.last, let exercise = ExerciseCatalog.definition(id: exerciseID) {
            sets[sets.count - 1] = FirstTest.settled(first.sets, range: first.range ?? RepLevel.usual(for: exercise).range)
        }
        return StallDetector.isStalled(sets, phase: phase)
    }

    func snoozeStall(of exerciseID: String, on machine: Machine?) {
        var stalls = UserDefaults.standard.dictionary(forKey: Self.stallsKey) ?? [:]
        stalls[stallKey(exerciseID, machine)] = Date.now
        UserDefaults.standard.set(stalls, forKey: Self.stallsKey)
        historyChanged()
    }

    private func stallKey(_ exerciseID: String, _ machine: Machine?) -> String {
        "\(exerciseID) \(machine?.id.uuidString ?? "")"
    }

    /// What the body adds to the load. Something that is held needs a base as well, or more seconds would not show.
    private func base(of exerciseID: String) -> Weight {
        guard let exercise = ExerciseCatalog.definition(id: exerciseID) else { return .zero }
        return exercise.isTimed && exercise.movesBodyWeight ? bodyWeight : exercise.bodyLoad(of: bodyWeight)
    }

    /// Estimated strength of a set, body weight included where it moves.
    func strength(of exerciseID: String, _ set: SetRecord) -> Double {
        Strength.estimatedOneRepMax(load: set.load + base(of: exerciseID), reps: set.reps)
    }

    /// Best strength per session, compared across machines. The first session is 1.
    func strengthIndex(of exerciseID: String, in sessions: [ExerciseSession]) -> [Double] {
        let body = base(of: exerciseID)
        return ExerciseTrend.index(
            for: sessions.map { session in
                ExerciseTrend.Entry(
                    machineID: session.machineID?.uuidString ?? "",
                    estimatedStrength: session.sets.map {
                        Strength.estimatedOneRepMax(load: $0.load + body, reps: $0.reps)
                    }.max() ?? 0)
            })
    }

    /// What is printed on the weights of an exercise.
    func unit(of exercise: ExerciseDefinition, on machine: Machine?, in gym: Gym?) -> WeightUnit {
        gym.map { Loading(exercise: exercise, machine: machine, equipment: $0.equipment).unit } ?? .current
    }

    /// The plates that the history of a machine speaks of, if they are not the ones it has.
    func stackSuggestion(for machine: Machine) -> StackPattern? {
        guard machine.checkedAt == nil, machine.loads == nil, !machine.usesPlates, machine.unit == .kilograms,
            ExerciseCatalog.definition(id: machine.exerciseID)?.isAssisted == false,
            let sessions = read({ try $0.sessions(of: machine.exerciseID) })
        else { return nil }
        let used = Set(sessions.filter { $0.machineID == machine.id }.flatMap(\.sets).map(\.load))
        return used.isSubset(of: machine.ladder.loads) ? nil : StackPattern.suggestion(from: used)
    }

    /// Best set of the latest session per exercise, like "45 × 7".
    func lastResults() -> [String: String] {
        var results: [String: String] = [:]
        for id in read({ try $0.trainedExerciseIDs() }) ?? [] {
            guard let exercise = ExerciseCatalog.definition(id: id), let sets = read({ try $0.sessions(of: id) })?.last?.sets,
                let best = sets.max(by: { ($0.load, $0.reps) < ($1.load, $1.reps) })
            else { continue }
            results[id] = setLabel(best, of: exercise)
        }
        return results
    }

    /// How many exercises of the last three weeks are as strong as before.
    func strengthHeld() -> (held: Int, total: Int) {
        let results = (read { try $0.trainedExerciseIDs() } ?? []).compactMap { id -> Bool? in
            let sessions = read { try $0.sessions(of: id) } ?? []
            return ExerciseTrend.isHeld(
                index: strengthIndex(of: id, in: sessions), daysAgo: sessions.map { Self.days(since: $0.date) })
        }
        return (results.count(where: \.self), results.count)
    }

    /// Training days that fit into seven days of the plan.
    var plannedPerWeek: Int { setup.plannedPerWeek }

    /// Sets per muscle in seven days of the plan.
    var plannedVolumePerWeek: [Muscle: Double] {
        guard !setup.days.isEmpty else { return [:] }
        let days = setup.hasFixedDays ? (0..<7).compactMap(setup.day(on:)) : setup.days
        let planned = days.flatMap(\.slots).compactMap { slot in slot.exercise.map { ($0, slot.sets) } }
        return MuscleVolume.sets(planned).mapValues { setup.hasFixedDays ? $0 : $0 * 7 / Double(setup.days.count) }
    }

    /// Kilograms moved with one set, body weight included where it counts.
    func moved(_ exerciseID: String, _ load: Weight, _ reps: Int) -> Double {
        guard let exercise = ExerciseCatalog.definition(id: exerciseID) else { return load.kilograms * Double(reps) }
        // Seconds are not repetitions.
        return exercise.isTimed ? 0 : (load + exercise.bodyLoad(of: bodyWeight)).kilograms * Double(reps)
    }

    func moved(in log: WorkoutLog) -> Double {
        log.exercises.flatMap(\.sets).reduce(0) { $0 + moved($1.exerciseID, $1.load, $1.reps) }
    }

    /// The last session with this exercise at the same level and on the same machine before a point in time. Less weight for
    /// more repetitions is no step back, and the other way round it is no win.
    func sets(before date: Date, like exercise: WorkoutLog.Exercise) -> [SetRecord] {
        guard let first = exercise.sets.first else { return [] }
        let earlier = (read { try $0.sessions(of: first.exerciseID) } ?? [])
            .filter { $0.date < date && $0.machineID == first.machineID }
        guard let last = earlier.last(where: { $0.range.fits(exercise.slot.range) }) else { return [] }
        return settled(last.sets, isFirst: last == earlier.first, like: exercise)
    }

    /// Without the test at the beginning, if this was the first session.
    func settled(_ sets: [SetRecord], isFirst: Bool, like exercise: WorkoutLog.Exercise) -> [SetRecord] {
        isFirst ? FirstTest.settled(sets, range: exercise.slot.range) : sets
    }

    /// Exercises that went better than the last time on the same machine.
    /// - Parameters:
    ///   - withFirstTimes: Whether a new machine counts too.
    ///   - countsHeld: Whether the same again counts too, as while getting leaner.
    func wins(in log: WorkoutLog, withFirstTimes: Bool = false, countsHeld: Bool = false) -> Int {
        log.exercises.count { exercise in
            guard let mark = SessionMark(exercise.sets.map(\.record)) else { return false }
            let result = SessionResult(today: mark, before: SessionMark(sets(before: log.workout.startedAt, like: exercise)))
            return result.isWin(countsHeld: countsHeld) || withFirstTimes && result == .first
        }
    }
}

extension WorkoutSlot {
    var range: ClosedRange<Int> { minReps...max(minReps, maxReps) }
}

extension ClosedRange<Int>? {
    /// Whether both are the same level. A workout from another app has no range and fits every level.
    func fits(_ range: ClosedRange<Int>?) -> Bool {
        guard let range, let own = self else { return true }
        return RepLevel(closestTo: own) == RepLevel(closestTo: range)
    }
}
