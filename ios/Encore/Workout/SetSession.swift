import Observation
import SwiftUI
import TrainingCore
import TrainingStore

/// One exercise of the running workout: what is picked, what was done, and what the screen has to show now. It knows
/// nothing about how that looks, see `SetView`.
@Observable
final class SetSession {
    /// What the user has to do. Exactly one thing at a time.
    enum Phase: Equatable {
        /// This gym has no machine for the exercise yet.
        case needsMachine
        /// Imported sets of this exercise that nobody assigned to a machine yet.
        case claimsHistory(PastSession)
        /// Nobody has confirmed the weights of the machine.
        case checksEquipment
        /// The first training after a long break. Asked once, for all exercises.
        case returns(Comeback)
        /// A light set, counted from 0.
        case warmsUp(Int)
        case lifts
        case holds(Hold)
        /// Corrects a saved set.
        case edits(SetEntry)
        case finished
    }

    let id: WorkoutLog.Exercise.ID
    let definition: ExerciseDefinition
    let model: AppModel
    private let atStart: (exercise: WorkoutLog.Exercise, gym: Gym)

    // What is picked right now.
    /// Load without the add-on weight.
    private(set) var plate = Weight.zero
    private(set) var hasAddOn = false
    private(set) var reps = 8
    /// The load that the repetitions belong to.
    private var matchedLoad = Weight.zero

    // What was read when the exercise came up.
    private(set) var plan: SessionPlanner.Session?
    private(set) var lastSession: PastSession?
    /// What today is compared with, set by set.
    private(set) var setsBefore: [SetRecord] = []
    /// Never done before, on no machine and in no import.
    private var isNew = false
    /// Plates that fit the history better than the ones the machine has.
    private(set) var stackSuggestion: StackPattern?
    private var openHistory: PastSession?
    /// The strongest set on this machine before today.
    private var bestBefore: Double?

    /// Light sets before the first one. They stay visible afterwards.
    private(set) var warmUps: [WarmUp.Stage] = []
    private var warmUpStage: Int?
    /// Whether the light sets were really done, so a bar has their plates on it already.
    private(set) var isWarm = false

    private var edited: SetEntry?
    private var beforeEdit = SetRecord(load: .zero, reps: 8)
    private var startedEncore = false
    /// The repetitions of the test were entered. Until then there is no number, because it would look like a goal.
    private var hasCounted = false
    /// The test is over, but nobody has said how many it was.
    private(set) var asksForCount = false
    private var asksAboutLargeStep = false
    /// The last set was stronger than everything before it on this machine.
    private(set) var isBest = false

    init(_ exercise: WorkoutLog.Exercise, _ definition: ExerciseDefinition, in gym: Gym, model: AppModel) {
        id = exercise.id
        self.definition = definition
        self.model = model
        atStart = (exercise, gym)
    }

    // MARK: - Where things stand

    var exercise: WorkoutLog.Exercise { model.setup.activeWorkout?.exercises.first { $0.id == id } ?? atStart.exercise }
    var gym: Gym { model.setup.gyms.first { $0.id == atStart.gym.id } ?? atStart.gym }
    var machine: Machine? { model.machine(of: exercise) }
    var loading: Loading { Loading(exercise: definition, machine: machine, equipment: gym.equipment) }

    var phase: Phase {
        if definition.needsMachine, machine == nil { return .needsMachine }
        if let edited { return .edits(edited) }
        if exercise.sets.isEmpty {
            if let openHistory, machine != nil { return .claimsHistory(openHistory) }
            if needsCheck { return .checksEquipment }
            if let comeback { return .returns(comeback) }
        }
        if let hold = model.hold, hold.slotID == id { return .holds(hold) }
        if let warmUpStage, warmUps.indices.contains(warmUpStage) { return .warmsUp(warmUpStage) }
        return exercise.isDone && !isEncore ? .finished : .lifts
    }

    /// One more set than planned. If the plan of today grew in the meantime, it is just the next one.
    var isEncore: Bool { startedEncore && exercise.isDone }

    /// How hard was it? Decides about a large step next time.
    var asksEffort: Bool { edited == nil && phase == .finished && asksAboutLargeStep }

    /// Nobody knows how much is possible here, so the first set finds out. Whoever picks a weight of their own knows it.
    var test: FirstTest? {
        guard let plan, plan.reason == .firstTime, phase == .lifts, exercise.sets.isEmpty, currentLoad == plan.load,
            FirstTest.isPossible(for: definition, with: plan.load)
        else { return nil }
        return model.firstTest(of: definition, range: exercise.slot.minReps...exercise.slot.maxReps)
    }

    /// A number that nobody entered must not be saved.
    var needsCount: Bool { test != nil && !hasCounted }

    /// What the first set says about the next one.
    var afterTest: SetRecord? {
        plan.flatMap { model.nextSet(afterTest: exercise, of: definition, on: loading.ladder, planned: $0) }
    }

    /// The very first set of this exercise is up, so how to do it has to be easy to find.
    var isFirstEver: Bool { isNew && phase == .lifts && exercise.sets.isEmpty }

    /// Before the first set. Whoever has a history here knows the weights.
    private var needsCheck: Bool {
        stackSuggestion != nil || plan?.reason == .firstTime && EquipmentCheck.isNeeded(for: definition, on: machine, in: gym)
    }

    /// Only where it makes a difference and suggestions are on.
    private var comeback: Comeback? {
        guard plan?.reason == .afterBreak, let last = model.openBreak else { return nil }
        return Comeback(lastTrainedAt: last, startsLighter: true)
    }

    /// What this exercise would be like without the break.
    var sessionAsBefore: SessionPlanner.Session {
        let slot = exercise.slot
        return model.nextSession(
            of: definition, on: machine, in: gym, sets: slot.sets, reps: slot.minReps...slot.maxReps, ignoresBreak: true)
    }

    var currentLoad: Weight {
        guard hasAddOn, let addOn = machine?.addOn else { return plate }
        return plate + addOn
    }

    var record: SetRecord { SetRecord(load: currentLoad, reps: reps) }

    /// The light set on the screen.
    var warmUp: WarmUp.Stage? {
        guard case .warmsUp(let stage) = phase else { return nil }
        return warmUps[stage]
    }

    /// The load that everything planned counts with, also while an old set is on the screen.
    var plannedLoad: Weight { edited == nil ? currentLoad : beforeEdit.load }

    /// Shown on the Lock Screen and the Watch. Not while a saved set is on the screen.
    var draft: SetDraft? {
        guard plan != nil, edited == nil, !exercise.isDone || isEncore else { return nil }
        return SetDraft(slotID: id, record: record, needsCount: needsCount)
    }

    func target(for index: Int) -> Int {
        guard let plan, !plan.reps.isEmpty else { return exercise.slot.minReps }
        if plan.reason == .firstTime, index > 0, let afterTest {
            return Strength.equalReps(
                at: plannedLoad, as: afterTest.reps, with: afterTest.load, baseLoad: definition.bodyLoad(of: model.bodyWeight))
        }
        // The long first set is only for the load that Encore picked.
        if plan.reason == .firstTime, plannedLoad != plan.load { return exercise.slot.minReps }
        let planned = plan.reps[min(index, plan.reps.count - 1)]
        // Whoever picks another load gets the repetitions that fit it.
        guard !definition.isTimed, plan.reason != .firstTime, plan.reason != .lastTime else { return planned }
        return Strength.equalReps(
            at: plannedLoad, as: planned, with: plan.load, baseLoad: definition.bodyLoad(of: model.bodyWeight))
    }

    func number(of set: SetEntry) -> Int { (exercise.sets.firstIndex { $0.id == set.id } ?? 0) + 1 }

    // MARK: - Preparing

    /// Reads the history once and fills in what fits today.
    func prepare() {
        guard plan == nil else { return }
        let exercise = exercise
        let session = model.nextSession(
            of: definition, on: machine, in: gym, sets: exercise.slot.sets, reps: exercise.slot.minReps...exercise.slot.maxReps)
        plan = session
        stackSuggestion = machine.flatMap(model.stackSuggestion)
        let history = model.history(of: definition.id, on: machine)
        lastSession = model.lastSession(of: definition.id, on: machine, reps: exercise.slot.range)
        setsBefore = model.settled(lastSession?.sets ?? [], isFirst: lastSession == history.last, like: exercise)
        let earlier = model.read { try $0.sessions(of: definition.id) } ?? []
        isNew = earlier.isEmpty
        bestBefore = earlier.filter { $0.machineID == machine?.id }.flatMap(\.sets).map { model.strength(of: definition.id, $0) }.max()
        // Coming back to a started exercise continues with the load that was used.
        use((exercise.sets.count == 1 ? afterTest?.load : nil) ?? exercise.sets.last?.load ?? session.load)
        nextSet()
        planWarmUp()
        // Whoever starts with a bar or is warm already can still tap a light set.
        let needsWarmUp = session.reason != .firstTime && model.needsWarmUp(exercise)
        warmUpStage = needsWarmUp && !warmUps.isEmpty ? 0 : nil
        asksAboutLargeStep = model.isLargeStepAhead(after: exercise, in: gym)
        if session.reason == .firstTime, definition.needsMachine, exercise.sets.isEmpty {
            openHistory = model.history(of: definition.id, on: nil).first
        }
    }

    /// The machine or its weights are different now.
    func prepareAgain() {
        plan = nil
        prepare()
    }

    /// Sets can also come from the Lock Screen or the Watch.
    func setsChanged(from old: Int, to new: Int) {
        isBest = false
        if new > old {
            model.hold = nil
            isBest = isLastSetTheBest
            if new == 1, let afterTest { use(afterTest.load) }
            nextSet()
        }
        warmUpStage = nil
        asksAboutLargeStep = model.isLargeStepAhead(after: exercise, in: gym)
    }

    private var isLastSetTheBest: Bool {
        guard let bestBefore, let last = exercise.sets.last?.record else { return false }
        let today = exercise.sets.dropLast().map { model.strength(of: definition.id, $0.record) }.max() ?? 0
        return model.strength(of: definition.id, last) > max(bestBefore, today)
    }

    // MARK: - Picking

    func pick(plate: Weight) { self.plate = plate }
    func toggleAddOn() { hasAddOn.toggle() }
    func heavier() { use(loading.ladder.next(after: currentLoad) ?? currentLoad) }
    func lighter() { use(loading.ladder.previous(before: currentLoad) ?? currentLoad) }
    func moreReps() { count(definition.count(after: reps)) }
    func fewerReps() { count(definition.count(before: reps)) }

    /// The first tap of a test shows where counting starts, the next ones change it.
    private func count(_ new: Int) {
        if needsCount { hasCounted = true } else { reps = new }
    }

    func use(_ load: Weight) {
        let loading = loading
        if case .stack(let addOn?) = loading.kind, !loading.plates.loads.contains(load), loading.plates.loads.contains(load - addOn) {
            (plate, hasAddOn) = (load - addOn, true)
        } else {
            (plate, hasAddOn) = (loading.plates.closest(notAbove: load) ?? load, false)
        }
    }

    /// Another load needs other repetitions and other plates, also for the light sets.
    func loadChanged() {
        if edited == nil, plan != nil, currentLoad != matchedLoad { nextSet() }
        guard definition.usesBar || machine?.usesPlates == true, exercise.sets.isEmpty, warmUpStage == nil else { return }
        isWarm = false
        planWarmUp()
    }

    private func nextSet() {
        reps = target(for: exercise.sets.count)
        matchedLoad = currentLoad
        (hasCounted, asksForCount) = (false, false)
    }

    // MARK: - Doing sets

    func log() {
        guard !needsCount else { return asksForCount = true }
        animate {
            if model.logSet(record, in: exercise.slot) { startedEncore = false }
        }
    }

    func startHold() { model.hold = Hold(slotID: id, startedAt: .now) }

    /// Counts what was really held. Whoever stops while getting ready has not started yet.
    func finish(_ hold: Hold) {
        let seconds = hold.seconds(at: .now)
        model.hold = nil
        guard seconds > 0 else { return }
        let goal = reps
        reps = seconds
        log()
        if phase == .finished { reps = goal }
    }

    func startEncore() {
        startedEncore = true
        nextSet()
    }

    func answer(_ effort: Effort) {
        if model.save({ try $0.setEffort(effort, of: exercise.slot) }) { asksAboutLargeStep = false }
    }

    // MARK: - After a break

    /// One answer for all exercises, also for the ones that are up in the next days.
    func comeBack(_ comeback: Comeback, lighter: Bool) {
        animate {
            model.comeback = Comeback(lastTrainedAt: comeback.lastTrainedAt, startsLighter: lighter)
            prepareAgain()
        }
    }

    // MARK: - Warming up

    /// Light sets on machines and with dumbbells. A bar gets its plates step by step instead.
    private func planWarmUp() {
        guard let plan, exercise.sets.isEmpty, !definition.isTimed else { return warmUps = [] }
        let loading = loading
        switch loading.kind {
        case .bodyWeight:
            warmUps = []
        case .plates(let load):
            warmUps = zip(load.stages(for: plate).dropLast(), WarmUp.reps).map { WarmUp.Stage(load: $0.total, reps: $1) }
        case .stack, .dumbbells:
            // The first weight on a new machine is a light one anyway.
            guard plan.reason != .firstTime, model.needsWarmUp(exercise) else { return warmUps = [] }
            warmUps = WarmUp.stages(for: currentLoad, on: loading.plates)
        }
    }

    func warmUp(with stage: Int) { (warmUpStage, isWarm) = (stage, false) }

    func finishWarmUp(_ stage: Int) {
        animate {
            if stage + 1 < warmUps.count {
                warmUpStage = stage + 1
            } else {
                endWarmUp(isWarm: true)
                model.startWarmUpRest(of: id)
            }
        }
    }

    func endWarmUp(isWarm: Bool) {
        (warmUpStage, self.isWarm) = (nil, isWarm)
        model.warmedUp.insert(id)
    }

    // MARK: - Correcting a set

    func edit(_ set: SetEntry) {
        if edited == nil { beforeEdit = record }
        edited = set
        use(set.load)
        reps = set.reps
    }

    func stopEditing() {
        edited = nil
        use(beforeEdit.load)
        reps = beforeEdit.reps
    }

    func save(_ set: SetEntry) {
        // Another result of the test means another load, unless the user has picked one since.
        let followsTest = exercise.sets.count == 1 && afterTest?.load == beforeEdit.load
        var set = set
        (set.load, set.reps) = (currentLoad, reps)
        guard model.save({ try $0.update(set) }) else { return }
        stopEditing()
        if followsTest, let afterTest {
            use(afterTest.load)
            nextSet()
        }
    }

    /// The deleted set is next, with what it had.
    func delete(_ set: SetEntry) {
        if model.save({ try $0.delete(set) }) { edited = nil }
    }

    // MARK: - Machine and history

    func claimHistory(_ isMine: Bool) {
        if isMine {
            guard let machine, model.save({ try $0.assignOpenSets(of: definition.id, to: machine) }) else { return }
            openHistory = nil
            prepareAgain()
        } else {
            openHistory = nil
        }
    }

    func useNewMachine() {
        let slot = exercise.slot
        guard let machine = model.setup.machines(for: slot.exerciseID, in: gym.id).first else { return }
        model.save { try $0.swap(slot, to: slot.exerciseID, machineID: machine.id) }
    }
}

extension ExerciseDefinition {
    /// One repetition, or five seconds.
    func count(after count: Int) -> Int {
        isTimed ? min(HoldAdvisor.longest, (count / HoldAdvisor.step + 1) * HoldAdvisor.step) : min(99, count + 1)
    }

    func count(before count: Int) -> Int {
        isTimed ? max(HoldAdvisor.step, (count - 1) / HoldAdvisor.step * HoldAdvisor.step) : max(1, count - 1)
    }
}
