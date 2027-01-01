import CrewKit
import Foundation
import OSLog
import TrainingCore
import TrainingStore

/// Nobody can see what happens behind a locked screen, so it leaves a trace. No loads and no names.
private let trace = Logger(subsystem: "com.krieger2501.encore", category: "LockScreen")

/// What the user has picked for a set that is not saved yet.
struct SetDraft: Equatable {
    var slotID: WorkoutSlot.ID
    var record: SetRecord
    /// A test without a result yet, so it cannot be saved like this.
    var needsCount = false
}

/// Changes to the rest after one set. Saved, because a button on the Lock Screen may start the app again.
struct RestChange: Codable, Equatable {
    var setID: SetEntry.ID
    var extra = 0
    var isOver = false
}

/// The rest between the light sets and the first real one.
struct WarmUpRest: Codable, Equatable {
    var slotID: WorkoutSlot.ID
    var startedAt: Date
    var extra = 0

    var range: ClosedRange<Date> { startedAt...startedAt.addingTimeInterval(TimeInterval(Rest.afterWarmUp + extra)) }
}

/// A workout that was just finished and not looked at yet.
struct FinishedWorkout {
    let summary: WorkoutSummary
    let goals: [Goal]
    let planDayID: UUID?
    let log: WorkoutLog
    /// What it brought in the weekly duel.
    let duel: DuelGain?
    /// Set if it was the one that made the week full.
    let week: FullWeek?
}

/// The set that comes next in the running workout.
struct NextSet {
    let exercise: WorkoutLog.Exercise
    let machine: Machine?
    /// Counted from 1.
    let number: Int
    /// `nil` while the machine is missing.
    let record: SetRecord?
    /// The repetitions are only a start for counting, see `FirstTest`.
    let needsCount: Bool
    let unit: WeightUnit

    /// "45 × 7", or "20 × ?" for a test
    var label: String? {
        record.map {
            needsCount ? testLabel($0.load, of: exercise.slot.exercise, in: unit) : setLabel($0, of: exercise.slot.exercise, in: unit)
        }
    }
}

extension WorkoutLog {
    /// Started without a plan.
    var isFree: Bool { workout.planDayID == nil }

    func nextOpen(after id: Exercise.ID) -> Exercise? {
        guard let index = exercises.firstIndex(where: { $0.id == id }) else { return nil }
        return (exercises[(index + 1)...] + exercises[..<index]).first { !$0.isDone }
    }
}

extension AppModel {
    // MARK: - Rest

    var restInTurns: Int { settings.restFitsExercise ? Rest.inTurns : settings.restSeconds }

    func rest(of exerciseID: String, isInTurns: Bool = false) -> Int {
        if isInTurns { return restInTurns }
        guard settings.restFitsExercise else { return settings.restSeconds }
        return ExerciseCatalog.definition(id: exerciseID).map(Rest.seconds) ?? Rest.medium
    }

    /// The rest after the last set or the last light one, also if it is over already. `nil` if there is none or the user
    /// ended it.
    func rest(in log: WorkoutLog) -> ClosedRange<Date>? {
        if let warmUpRest, isRunning(warmUpRest, in: log) { return warmUpRest.range }
        guard let last = log.lastSet, let slot = log.exercises.first(where: { $0.id == last.workoutSlotID })?.slot,
            log.turn(after: slot.id)?.isAfterRest != false
        else { return nil }
        let change = restChange?.setID == last.id ? restChange : nil
        guard change?.isOver != true else { return nil }
        let seconds = rest(of: slot.exerciseID, isInTurns: log.group(of: slot.id).count > 1)
        return last.completedAt...last.completedAt.addingTimeInterval(TimeInterval(seconds + (change?.extra ?? 0)))
    }

    /// It ends with the first set, and whoever does something else in the meantime does not need it.
    private func isRunning(_ rest: WarmUpRest, in log: WorkoutLog) -> Bool {
        guard let exercise = log.exercises.first(where: { $0.id == rest.slotID }), exercise.sets.isEmpty else { return false }
        return log.lastSet.map { $0.completedAt < rest.startedAt } ?? true
    }

    /// How long a day takes, in minutes. Exercises that Encore does not know are left out.
    func minutes(for slots: [PlanSlot]) -> Int {
        let exercises = slots.compactMap { slot in
            slot.exercise.map {
                WorkoutTime.Exercise(
                    definition: $0, sets: slot.sets, pairsWithNext: slot.pairsWithNext, rest: rest(of: slot.exerciseID))
            }
        }
        return WorkoutTime.total(WorkoutTime.blocks(of: exercises, restInTurns: restInTurns))
    }

    func startWarmUpRest(of slotID: WorkoutSlot.ID) {
        warmUpRest = WarmUpRest(slotID: slotID, startedAt: .now)
    }

    func extendRest() {
        if let warmUpRest, let log = setup.activeWorkout, isRunning(warmUpRest, in: log) {
            self.warmUpRest?.extra += Rest.extra
        } else {
            changeRest { $0.extra += Rest.extra }
        }
    }

    func endRest() {
        warmUpRest = nil
        changeRest { $0.isOver = true }
    }

    private func changeRest(_ change: (inout RestChange) -> Void) {
        guard let last = setup.activeWorkout?.lastSet else { return }
        var new = restChange.flatMap { $0.setID == last.id ? $0 : nil } ?? RestChange(setID: last.id)
        change(&new)
        restChange = new
    }

    // MARK: - Sets

    /// Saves a set and moves on to the partner if the exercises are done in turns.
    @discardableResult
    func logSet(_ record: SetRecord, in slot: WorkoutSlot) -> Bool {
        guard save({ try $0.logSet(record, in: slot) }) else { return false }
        focusID = setup.activeWorkout?.turn(after: slot.id)?.exercise.id ?? slot.id
        return true
    }

    /// From the Lock Screen or the Watch. A second tap on the same button must not count twice.
    func finishSet(_ number: Int, _ record: SetRecord, in slotID: WorkoutSlot.ID) {
        guard let exercise = setup.activeWorkout?.exercises.first(where: { $0.id == slotID }), exercise.sets.count == number - 1 else {
            return
        }
        logSet(record, in: exercise.slot)
    }

    /// Ends the workout and keeps the summary until somebody has seen it.
    func finish(_ log: WorkoutLog) {
        func machine(of exercise: WorkoutLog.Exercise) -> Machine? {
            setup.machines.first { $0.id == exercise.sets.first?.machineID }
        }
        // Read before saving: afterwards today is part of the history.
        var before: [WorkoutLog.Exercise.ID: SessionMark] = [:]
        for exercise in log.exercises {
            guard let id = exercise.sets.first?.exerciseID else { continue }
            let earlier = history(of: id, on: machine(of: exercise))
            before[exercise.id] = earlier.first { $0.range.fits(exercise.slot.range) }
                .flatMap { SessionMark(settled($0.sets, isFirst: $0 == earlier.last, like: exercise)) }
        }
        let gym = gym(of: log)
        let platesBefore = duelPlates()
        let streakBefore = streak
        var goals: [Goal] = []
        guard save({ goals = try $0.finish(log.workout) }) else { return }
        dayChoice = nil
        if log.lastSet != nil { finished(log.workout) }
        let change = phase.countsHeldAsWin ? aim.flatMap { result(of: $0).weightChange } : nil
        let lighterBy = change.flatMap { $0.grams <= -500 ? Weight(grams: -$0.grams) : nil }
        let summary = WorkoutSummary(
            log: log, minutes: max(1, Int(Date.now.timeIntervalSince(log.workout.startedAt) / 60)),
            bodyWeight: bodyWeight, history: before, countsHeld: phase.countsHeldAsWin, lighterBy: lighterBy
        ) { exercise in
            guard let gym, let definition = exercise.slot.exercise else { return nil }
            return nextSession(
                of: definition, on: machine(of: exercise), in: gym, sets: exercise.slot.sets,
                reps: exercise.slot.minReps...exercise.slot.maxReps)
        }
        guard !summary.isEmpty else { return }
        let duel = timeOff == nil ? crew.gain(before: platesBefore, after: duelPlates()) : nil
        finishedWorkout = FinishedWorkout(
            summary: summary, goals: goals, planDayID: log.workout.planDayID, log: log, duel: settings.showsCrew ? duel : nil,
            week: fullWeek(since: streakBefore))
        // Finished on the Watch: the summary waits on the iPhone.
        isTraining = true
    }

    func machine(of exercise: WorkoutLog.Exercise) -> Machine? {
        setup.machines.first { $0.id == exercise.slot.machineID }
    }

    func gym(of log: WorkoutLog) -> Gym? {
        setup.gyms.first { $0.id == log.workout.gymID }
    }

    /// The exercise on the screen, or the one after it if that is done.
    func nextSet(in log: WorkoutLog) -> NextSet? {
        let focus = log.exercises.first { $0.id == focusID } ?? log.exercises.first { !$0.isDone }
        guard let focus, let exercise = focus.isDone ? log.nextOpen(after: focus.id) : focus,
            let definition = exercise.slot.exercise, let gym = gym(of: log)
        else { return nil }
        let machine = machine(of: exercise)
        let done = exercise.sets.count
        var record: SetRecord?
        var needsCount = false
        if let draft, draft.slotID == exercise.id {
            (record, needsCount) = (draft.record, draft.needsCount)
        } else if !definition.needsMachine || machine != nil {
            let session = nextSession(
                of: definition, on: machine, in: gym, sets: exercise.slot.sets, reps: exercise.slot.minReps...exercise.slot.maxReps)
            let reps = session.reps.indices.contains(done) ? session.reps[done] : session.reps.last
            let ladder = Loading(exercise: definition, machine: machine, equipment: gym.equipment).ladder
            let tested = done == 1 ? nextSet(afterTest: exercise, of: definition, on: ladder, planned: session) : nil
            record = tested ?? SetRecord(load: exercise.sets.last?.load ?? session.load, reps: reps ?? exercise.slot.minReps)
            needsCount = done == 0 && session.reason == .firstTime && FirstTest.isPossible(for: definition, with: session.load)
        }
        return NextSet(
            exercise: exercise, machine: machine, number: done + 1, record: record, needsCount: needsCount,
            unit: Loading(exercise: definition, machine: machine, equipment: gym.equipment).unit)
    }

    /// The first exercise for its muscles needs lighter sets before.
    func needsWarmUp(_ exercise: WorkoutLog.Exercise) -> Bool {
        guard exercise.sets.isEmpty, !warmedUp.contains(exercise.id), let definition = exercise.slot.exercise, !definition.isTimed
        else { return false }
        let done = setup.activeWorkout?.exercises.compactMap(\.sets.first).compactMap {
            ExerciseCatalog.definition(id: $0.exerciseID)
        }
        return WarmUp.isUseful(for: definition, after: done ?? [])
    }

    /// Whether the next workout would bring such a large step that it is worth asking how this one felt.
    func isLargeStepAhead(after exercise: WorkoutLog.Exercise, in gym: Gym) -> Bool {
        guard exercise.isDone, exercise.slot.effort == nil, let definition = exercise.slot.exercise, !definition.isTimed,
            let load = exercise.sets.map(\.load).max()
        else { return false }
        let machine = machine(of: exercise)
        let loading = Loading(exercise: definition, machine: machine, equipment: gym.equipment)
        let reps = exercise.slot.minReps...exercise.slot.maxReps
        let past = pastSessions(of: definition, on: machine)
        // A test has just shown what is possible.
        if past.isEmpty, loading.firstLoad != .zero, exercise.sets.first?.load == loading.firstLoad { return false }
        let today = SessionPlanner.PastSession(sets: exercise.sets.map(\.record))
        let next = planner(for: definition, loading, sets: exercise.slot.sets, reps: reps)
            .session(after: [today] + past, firstLoad: loading.firstLoad)
        let base = definition.bodyLoad(of: bodyWeight)
        return next.reason == .heavier && Effort.isLargeStep(from: load, to: next.load, baseLoad: base)
    }

    // MARK: - Lock Screen and Watch

    /// Several changes in a row become one update.
    func refreshLockScreen() {
        guard isLoaded else { return }
        lockScreenTask?.cancel()
        lockScreenTask = Task {
            guard (try? await Task.sleep(for: .milliseconds(150))) != nil else { return }
            await updateLockScreen()
            watch?.show(watchState)
            showOnHomeScreen()
        }
    }

    private func updateLockScreen() async {
        guard let log = setup.activeWorkout else { return await WorkoutAlarm.end() }
        await WorkoutAlarm.show(WorkoutAttributes.ContentState(log, next: nextSet(in: log), rest: rest(in: log)))
    }

    func perform(_ action: LockScreen.Action) async {
        loadIfNeeded()
        trace.notice("Button pressed: \(action.name, privacy: .public)")
        switch action {
        case .finishSet(let slotID, let number, let grams, let reps):
            finishSet(number, SetRecord(load: Weight(grams: grams), reps: reps), in: slotID)
        case .extendRest: extendRest()
        case .endRest: endRest()
        }
        lockScreenTask?.cancel()
        await updateLockScreen()
        trace.notice("Button done: \(action.name, privacy: .public)")
    }
}

extension WorkoutAttributes.ContentState {
    fileprivate init(_ log: WorkoutLog, next: NextSet?, rest: ClosedRange<Date>?) {
        guard let next else {
            self.init(name: log.workout.name, detail: localized("All sets done"), value: "", set: nil, rest: nil, restDetail: "")
            return
        }
        let count = max(next.exercise.slot.sets, next.number)
        let detail = [localized("Set \(next.number) of \(count)"), next.machine?.setup ?? ""].filter { !$0.isEmpty }
        let isRunning = rest.map { $0.upperBound > .now } ?? false
        self.init(
            name: next.exercise.slot.name, detail: detail.joined(separator: ", "),
            value: next.label ?? "",
            // A test needs a number first, and that is entered in the app.
            set: next.needsCount ? nil : next.record.map {
                .init(
                    slotID: next.exercise.id, number: next.number, load: $0.load.grams, reps: $0.reps,
                    button: localized("Set \(next.number) done"))
            },
            rest: isRunning ? rest : nil,
            restDetail: [localized("Up next"), next.label].compactMap(\.self).joined(separator: ", "))
    }
}
