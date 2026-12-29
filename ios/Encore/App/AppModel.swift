import Foundation
import Observation
import TrainingCore
import TrainingStore

/// Keeps the screens in step with the database and holds the settings.
@Observable
final class AppModel {
    private(set) var setup = TrainingSetup()
    private(set) var isLoaded = false
    /// Goes up with every saved change. Screens that read the history reload with it.
    private(set) var revision = 0
    /// Set when saving failed. The root view shows it.
    var failure: String?
    var isTraining = false
    /// A held exercise whose clock runs.
    var hold: Hold?
    /// Waits here until its summary was closed.
    var finishedWorkout: FinishedWorkout?
    /// Opens the import from anywhere, for example at the end of the setup guide.
    var isImporting = false

    /// Where the user trains right now.
    var currentGymID: UUID? {
        didSet {
            UserDefaults.standard.set(currentGymID?.uuidString, forKey: Keys.gym)
            refreshLockScreen()
        }
    }
    /// Today's training as picked by hand. Without it the plan decides, see `choice`.
    var dayChoice: DayChoice? {
        didSet {
            UserDefaults.standard.set(dayChoice.flatMap { try? JSONEncoder().encode($0) }, forKey: Keys.dayChoice)
            refreshLockScreen()
        }
    }
    /// Weekdays before this one were not missed, because nobody had planned them yet.
    var fixedDaysSince: Date? {
        didSet { UserDefaults.standard.set(fixedDaysSince, forKey: Keys.fixedDays) }
    }
    var language: AppLanguage {
        didSet {
            AppLanguage.current = language
            UserDefaults.standard.set(language.rawValue, forKey: AppLanguage.storageKey)
            // Texts that come from iOS itself follow after the next launch.
            UserDefaults.standard.set([language.rawValue], forKey: "AppleLanguages")
        }
    }
    /// What free weights, body weight and everything without a machine is shown in.
    var unit: WeightUnit {
        didSet {
            WeightUnit.current = unit
            UserDefaults.standard.set(unit.rawValue, forKey: Keys.unit)
        }
    }
    /// Whether large exercises rest longer than small ones. Otherwise `restSeconds` counts for all.
    var restFitsExercise: Bool {
        didSet { UserDefaults.standard.set(restFitsExercise, forKey: Keys.restFits) }
    }
    var restSeconds: Int {
        didSet { UserDefaults.standard.set(restSeconds, forKey: Keys.rest) }
    }

    enum Tab: Hashable {
        case today, plan, history, crew
    }

    enum HistoryPage: Hashable {
        case week, exercises, year, aim
    }

    var tab = Tab.today
    var historyPage = HistoryPage.week
    /// A change that would fit the goal for the body, until the user has decided.
    var suggestion: AimSuggestion?
    /// What another app says about eating, if there is one.
    var eaten: Eaten?
    var showsCardio: Bool {
        didSet { UserDefaults.standard.set(showsCardio, forKey: Keys.cardio) }
    }
    var showsBody: Bool {
        didSet { UserDefaults.standard.set(showsBody, forKey: Keys.body) }
    }
    /// A daily tick for protein. Off until somebody wants it.
    var showsProtein: Bool {
        didSet { UserDefaults.standard.set(showsProtein, forKey: Keys.protein) }
    }
    /// How much energy the weight trend stands for. Off until somebody wants it.
    var showsEnergy: Bool {
        didSet { UserDefaults.standard.set(showsEnergy, forKey: Keys.energy) }
    }
    /// Whether to show what another app says about eating. `nil` until the user was asked.
    var showsEaten: Bool? {
        didSet { UserDefaults.standard.set(showsEaten, forKey: Keys.eaten) }
    }
    var showsWaist: Bool {
        didSet { UserDefaults.standard.set(showsWaist, forKey: Keys.waist) }
    }
    var showsSuggestions: Bool {
        didSet { UserDefaults.standard.set(showsSuggestions, forKey: Keys.suggestions) }
    }
    var showsMuscles: Bool {
        didSet { UserDefaults.standard.set(showsMuscles, forKey: Keys.muscles) }
    }
    var showsCrew: Bool {
        didSet { UserDefaults.standard.set(showsCrew, forKey: Keys.crew) }
    }
    /// Whether workouts, weight, steps and pulse are exchanged with Apple Health.
    var usesHealth: Bool {
        didSet { UserDefaults.standard.set(usesHealth, forKey: Keys.health) }
    }
    /// Newer values from the scale have not been read yet.
    var weightsReadUntil: Date? {
        didSet { UserDefaults.standard.set(weightsReadUntil, forKey: Keys.weightsRead) }
    }
    var detectsGym: Bool {
        didSet { UserDefaults.standard.set(detectsGym, forKey: Keys.detectsGym) }
    }
    /// The gym around the user, as far as the location says.
    var detectedGymID: UUID?
    var cardioPlan: CardioPlan? {
        didSet { UserDefaults.standard.set(cardioPlan.flatMap { try? JSONEncoder().encode($0) }, forKey: Keys.cardioPlan) }
    }
    var runningCardio: RunningCardio? {
        didSet {
            UserDefaults.standard.set(runningCardio.flatMap { try? JSONEncoder().encode($0) }, forKey: Keys.runningCardio)
            refreshLockScreen()
        }
    }
    /// Plan slots that get only one set in the next workout.
    var lightSlotIDs: Set<UUID> {
        didSet { UserDefaults.standard.set(lightSlotIDs.map(\.uuidString), forKey: Keys.light) }
    }
    /// The exercise on the screen of the running workout.
    var focusID: WorkoutSlot.ID? {
        didSet { if focusID != oldValue { refreshLockScreen() } }
    }
    /// Load and repetitions that are picked for the set being done now.
    var draft: SetDraft? {
        didSet { if draft != oldValue { refreshLockScreen() } }
    }
    /// What the user changed about the running rest.
    var restChange: RestChange? {
        didSet {
            UserDefaults.standard.set(restChange.flatMap { try? JSONEncoder().encode($0) }, forKey: Keys.restChange)
            refreshLockScreen()
        }
    }
    /// How the first set on a new machine felt.
    var firstEfforts: [WorkoutSlot.ID: Effort] = [:]
    /// Exercises of this workout that need no warm-up any more.
    var warmedUp: Set<WorkoutSlot.ID> = []
    @ObservationIgnored var lockScreenTask: Task<Void, Never>?

    /// The latest value from the scale, or an average person.
    private(set) var bodyWeight = SessionPlanner.assumedBodyWeight
    /// Whether that is really the user and not the average.
    private(set) var knowsBodyWeight = false

    @ObservationIgnored var watch: WatchBridge?
    let crew = CrewModel(connection: .forApp())

    @ObservationIgnored private let store: TrainingStore

    private enum Keys {
        static let gym = "currentGymID"
        static let rest = "restSeconds"
        static let unit = "weightUnit"
        static let restFits = "restFitsExercise"
        static let restChange = "restChange"
        static let protein = "showsProtein"
        static let energy = "showsEnergy"
        static let eaten = "showsEaten"
        static let cardio = "showsCardio"
        static let body = "showsBody"
        static let suggestions = "showsSuggestions"
        static let muscles = "showsMuscles"
        static let waist = "showsWaist"
        static let crew = "showsCrew"
        static let dayChoice = "dayChoice"
        static let fixedDays = "fixedDaysSince"
        static let light = "lightSlotIDs"
        static let stalls = "snoozedStalls"
        static let health = "usesHealth"
        static let weightsRead = "weightsReadUntil"
        static let detectsGym = "detectsGym"
        static let cardioPlan = "cardioPlan"
        static let runningCardio = "runningCardio"
    }

    init(store: TrainingStore) {
        self.store = store
        let latest = (try? store.latestBodyWeight()) ?? nil
        (bodyWeight, knowsBodyWeight) = (latest?.weight ?? SessionPlanner.assumedBodyWeight, latest != nil)
        currentGymID = UserDefaults.standard.string(forKey: Keys.gym).flatMap(UUID.init)
        language = .initial
        unit = UserDefaults.standard.string(forKey: Keys.unit).flatMap(WeightUnit.init) ?? Self.usualUnit
        restSeconds = UserDefaults.standard.object(forKey: Keys.rest) as? Int ?? 150
        restFitsExercise = UserDefaults.standard.object(forKey: Keys.restFits) as? Bool ?? true
        restChange = UserDefaults.standard.data(forKey: Keys.restChange).flatMap {
            try? JSONDecoder().decode(RestChange.self, from: $0)
        }
        showsProtein = UserDefaults.standard.bool(forKey: Keys.protein)
        showsEnergy = UserDefaults.standard.bool(forKey: Keys.energy)
        showsEaten = UserDefaults.standard.object(forKey: Keys.eaten) as? Bool
        showsCardio = UserDefaults.standard.object(forKey: Keys.cardio) as? Bool ?? true
        showsBody = UserDefaults.standard.object(forKey: Keys.body) as? Bool ?? true
        showsSuggestions = UserDefaults.standard.object(forKey: Keys.suggestions) as? Bool ?? true
        showsWaist = UserDefaults.standard.bool(forKey: Keys.waist)
        showsMuscles = UserDefaults.standard.object(forKey: Keys.muscles) as? Bool ?? true
        usesHealth = UserDefaults.standard.bool(forKey: Keys.health)
        weightsReadUntil = UserDefaults.standard.object(forKey: Keys.weightsRead) as? Date
        detectsGym = UserDefaults.standard.bool(forKey: Keys.detectsGym)
        cardioPlan = UserDefaults.standard.data(forKey: Keys.cardioPlan).flatMap {
            try? JSONDecoder().decode(CardioPlan.self, from: $0)
        }
        runningCardio = UserDefaults.standard.data(forKey: Keys.runningCardio).flatMap {
            try? JSONDecoder().decode(RunningCardio.self, from: $0)
        }
        lightSlotIDs = Set((UserDefaults.standard.stringArray(forKey: Keys.light) ?? []).compactMap(UUID.init))
        dayChoice = UserDefaults.standard.data(forKey: Keys.dayChoice).flatMap {
            try? JSONDecoder().decode(DayChoice.self, from: $0)
        }
        fixedDaysSince = UserDefaults.standard.object(forKey: Keys.fixedDays) as? Date
        showsCrew = UserDefaults.standard.object(forKey: Keys.crew) as? Bool ?? true
        AppLanguage.current = language
        WeightUnit.current = unit
        crew.ownNumbers = { [unowned self] in crewNumbers() }
        LockScreen.perform = { [weak self] in await self?.perform($0) }
        watch = WatchBridge { [unowned self] in await perform($0) }
    }

    var needsSetup: Bool {
        isLoaded && setup.days.isEmpty && setup.gyms.isEmpty
    }

    var currentGym: Gym? {
        setup.gyms.first { $0.id == currentGymID } ?? setup.gyms.first
    }

    func observe() async {
        do {
            for try await setup in store.setupUpdates() {
                self.setup = setup
                guard !isLoaded else { continue }
                isLoaded = true
                refreshLockScreen()
            }
        } catch {
            failure = error.localizedDescription
        }
    }

    /// A button on the Lock Screen can start the app without any screen.
    func loadIfNeeded() {
        // A cable tower that somebody has already can do more since the last version.
        if !isLoaded { isLoaded = save { try $0.completeStations() } }
    }

    /// Runs a change and reports whether it was saved.
    @discardableResult
    func save(_ change: (TrainingStore) throws -> Void) -> Bool {
        do {
            try change(store)
            // The observation follows a moment later. Screens that open now already need the new state.
            setup = try store.setup()
            let latest = try store.latestBodyWeight()
            (bodyWeight, knowsBodyWeight) = (latest?.weight ?? SessionPlanner.assumedBodyWeight, latest != nil)
            revision += 1
            refreshLockScreen()
            return true
        } catch {
            failure = error.localizedDescription
            return false
        }
    }

    /// Replaces everything with a backup.
    func restore(from url: URL) {
        do {
            try store.restoreBackup(from: url)
            save { _ in }
        } catch TrainingStoreError.notABackup {
            failure = localized("This file is not a backup from Encore, or it comes from a newer version.")
        } catch {
            failure = error.localizedDescription
        }
    }

    /// Reads something that is not part of `setup`, or `nil` if that fails.
    func read<Value>(_ query: (TrainingStore) throws -> Value) -> Value? {
        try? query(store)
    }

    // MARK: - Training

    /// What to do next with this exercise, based on the sessions on the same machine.
    func nextSession(
        of exercise: ExerciseDefinition, on machine: Machine?, in gym: Gym, sets: Int, reps: ClosedRange<Int>
    ) -> SessionPlanner.Session {
        let loading = Loading(exercise: exercise, machine: machine, equipment: gym.equipment)
        let past = pastSessions(of: exercise, on: machine)
        if exercise.isTimed {
            return HoldAdvisor.session(after: past, sets: sets, ladder: loading.ladder, isSuggesting: showsSuggestions)
        }
        let planner = planner(for: exercise, loading, sets: sets, reps: reps)
        return showsSuggestions
            ? planner.session(after: past, firstLoad: loading.firstLoad)
            : planner.repetition(of: past, firstLoad: loading.firstLoad)
    }

    func pastSessions(of exercise: ExerciseDefinition, on machine: Machine?) -> [SessionPlanner.PastSession] {
        history(of: exercise.id, on: machine).map {
            SessionPlanner.PastSession(daysAgo: Self.days(since: $0.date), sets: $0.sets, effort: $0.effort)
        }
    }

    func planner(for exercise: ExerciseDefinition, _ loading: Loading, sets: Int, reps: ClosedRange<Int>) -> SessionPlanner {
        SessionPlanner(
            advisor: ProgressionAdvisor(
                range: reps, plannedSets: sets, ladder: loading.ladder,
                baseLoad: exercise.bodyLoad(of: bodyWeight)))
    }

    /// - Parameters:
    ///   - slots: Only these exercises, for a shorter workout.
    ///   - pairs: The ones of them that are done in turns with the next. `nil` keeps the pairs of the plan.
    @discardableResult
    func start(_ day: TrainingSetup.Day, in gym: Gym, only slots: [PlanSlot]? = nil, pairs: Set<PlanSlot.ID>? = nil) -> Bool {
        let slots = slots ?? day.slots
        let sets = Dictionary(uniqueKeysWithValues: slots.map { ($0.id, setsToday(of: $0)) })
        let keepsDue = !setup.hasFixedDays && choice?.dayID == day.id && choice?.keepsDue == true
        guard save({ try $0.startWorkout(on: day.day, in: gym, sets: sets, pairs: pairs, keepsDue: keepsDue) }) else { return false }
        lightSlotIDs.subtract(slots.map(\.id))
        (focusID, draft, restChange, firstEfforts, warmedUp) = (nil, nil, nil, [:], [])
        learnPlace(of: gym)
        isTraining = true
        watch?.openOnWatch(isCardio: false)
        return true
    }

    /// Three sessions without progress, not counting those before the user said to leave it.
    func isStalled(_ exerciseID: String, on machine: Machine?) -> Bool {
        guard showsSuggestions else { return false }
        let snoozed = UserDefaults.standard.dictionary(forKey: Keys.stalls)?[stallKey(exerciseID, machine)] as? Date
        let sessions = history(of: exerciseID, on: machine).filter { $0.date > snoozed ?? .distantPast }
        return StallDetector.isStalled(sessions.map(\.sets), phase: phase)
    }

    func snoozeStall(of exerciseID: String, on machine: Machine?) {
        var stalls = UserDefaults.standard.dictionary(forKey: Keys.stalls) ?? [:]
        stalls[stallKey(exerciseID, machine)] = Date.now
        UserDefaults.standard.set(stalls, forKey: Keys.stalls)
        revision += 1
    }

    private func stallKey(_ exerciseID: String, _ machine: Machine?) -> String {
        "\(exerciseID) \(machine?.id.uuidString ?? "")"
    }

    func history(of exerciseID: String, on machine: Machine?) -> [PastSession] {
        (try? store.history(of: exerciseID, machineID: machine?.id)) ?? []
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

    /// Only the United States train in pounds as a rule.
    private static var usualUnit: WeightUnit { Locale.current.measurementSystem == .us ? .pounds : .kilograms }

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
    var plannedPerWeek: Int {
        if setup.hasFixedDays { return max(1, (0..<7).count { setup.day(on: $0) != nil }) }
        guard !setup.days.isEmpty else { return 1 }
        return max(1, setup.days.count { !$0.day.isRest } * 7 / setup.days.count)
    }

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

    /// The last session with this exercise on the same machine before a point in time.
    func sets(before date: Date, like exercise: WorkoutLog.Exercise) -> [SetRecord] {
        guard let first = exercise.sets.first else { return [] }
        return (read { try $0.sessions(of: first.exerciseID) } ?? [])
            .last { $0.date < date && $0.machineID == first.machineID }?.sets ?? []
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

    static func days(since date: Date) -> Int {
        let calendar = Calendar.current
        let days = calendar.dateComponents(
            [.day], from: calendar.startOfDay(for: date), to: calendar.startOfDay(for: .now)).day
        return max(0, days ?? 0)
    }
}
