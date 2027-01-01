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
    /// An import during the setup can bring a plan before there is a gym. The setup stays until it is through.
    var isSettingUp = false
    /// A plan from somebody else that was opened and not decided about yet.
    var receivedPlan: ReceivedPlan?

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
            UserDefaults.standard.encode(dayChoice, forKey: Keys.dayChoice)
            refreshLockScreen()
        }
    }
    /// Weekdays before this one were not missed, because nobody had planned them yet.
    var fixedDaysSince: Date? {
        didSet { UserDefaults.standard.set(fixedDaysSince, forKey: Keys.fixedDays) }
    }
    let settings = AppSettings()

    enum Tab: Hashable {
        case today, plan, history, crew
    }

    enum HistoryPage: Hashable {
        case week, exercises, year, aim
    }

    var tab = Tab.today
    var historyPage = HistoryPage.week
    /// The plan or the day that is open on the plan page. Today leads there as long as a day has no exercises.
    var planPath: [UUID] = []
    /// A change that would fit the goal for the body, until the user has decided.
    var suggestion: AimSuggestion?
    /// What another app says about eating, if there is one.
    var eaten: Eaten?
    /// Newer values from the scale have not been read yet.
    var weightsReadUntil: Date? {
        didSet { UserDefaults.standard.set(weightsReadUntil, forKey: Keys.weightsRead) }
    }
    /// The gym around the user, as far as the location says.
    var detectedGymID: UUID?
    var cardioPlan: CardioPlan? {
        didSet { UserDefaults.standard.encode(cardioPlan, forKey: Keys.cardioPlan) }
    }
    var runningCardio: RunningCardio? {
        didSet {
            UserDefaults.standard.encode(runningCardio, forKey: Keys.runningCardio)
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
            UserDefaults.standard.encode(restChange, forKey: Keys.restChange)
            refreshLockScreen()
        }
    }
    /// The minute after the light sets. They are not saved, so it does not belong to a set.
    var warmUpRest: WarmUpRest? {
        didSet {
            UserDefaults.standard.encode(warmUpRest, forKey: Keys.warmUpRest)
            refreshLockScreen()
        }
    }
    /// How somebody came back from the last long break.
    var comeback: Comeback? {
        didSet { UserDefaults.standard.encode(comeback, forKey: Keys.comeback) }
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
        static let restChange = "restChange"
        static let warmUpRest = "warmUpRest"
        static let comeback = "comeback"
        static let dayChoice = "dayChoice"
        static let fixedDays = "fixedDaysSince"
        static let light = "lightSlotIDs"
        static let weightsRead = "weightsReadUntil"
        static let cardioPlan = "cardioPlan"
        static let runningCardio = "runningCardio"
    }

    init(store: TrainingStore) {
        self.store = store
        let defaults = UserDefaults.standard
        let latest = (try? store.latestBodyWeight()) ?? nil
        (bodyWeight, knowsBodyWeight) = (latest?.weight ?? SessionPlanner.assumedBodyWeight, latest != nil)
        currentGymID = defaults.string(forKey: Keys.gym).flatMap(UUID.init)
        restChange = defaults.decoded(forKey: Keys.restChange)
        warmUpRest = defaults.decoded(forKey: Keys.warmUpRest)
        comeback = defaults.decoded(forKey: Keys.comeback)
        weightsReadUntil = defaults.object(forKey: Keys.weightsRead) as? Date
        cardioPlan = defaults.decoded(forKey: Keys.cardioPlan)
        runningCardio = defaults.decoded(forKey: Keys.runningCardio)
        lightSlotIDs = Set((defaults.stringArray(forKey: Keys.light) ?? []).compactMap(UUID.init))
        dayChoice = defaults.decoded(forKey: Keys.dayChoice)
        fixedDaysSince = defaults.object(forKey: Keys.fixedDays) as? Date
        crew.ownNumbers = { [unowned self] in crewNumbers() }
        LockScreen.perform = { [weak self] in await self?.perform($0) }
        StartWorkoutIntent.perform = { [weak self] in self?.startWhatIsUp() }
        watch = WatchBridge { [unowned self] in await perform($0) }
    }

    var needsSetup: Bool {
        isLoaded && setup.gyms.isEmpty && (setup.days.isEmpty || isSettingUp)
    }

    var currentGym: Gym? {
        setup.gyms.first { $0.id == currentGymID } ?? setup.gyms.first
    }

    func observe() async {
        do {
            try store.changePlanIfDue()
            try store.notePlanTarget()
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
            try store.changePlanIfDue()
            try store.notePlanTarget()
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

    // MARK: - History

    /// Sessions that were read since the last change. Lists ask for the same ones with every update.
    @ObservationIgnored private var sessions: (revision: Int, known: [String: [PastSession]]) = (-1, [:])

    /// All sessions with an exercise on one machine, the last one first.
    func history(of exerciseID: String, on machine: Machine?) -> [PastSession] {
        // Reading `revision` also makes a screen load again when something was saved.
        if sessions.revision != revision { sessions = (revision, [:]) }
        let key = "\(exerciseID) \(machine?.id.uuidString ?? "")"
        if let known = sessions.known[key] { return known }
        let result = (try? store.history(of: exerciseID, machineID: machine?.id)) ?? []
        sessions.known[key] = result
        return result
    }

    /// Worked out once for each change and each day, because several screens ask for it.
    @ObservationIgnored private var knownStreak: (key: String, streak: WeekStreak)?

    /// Weeks in a row with as many training days as planned.
    var streak: WeekStreak {
        let key = "\(revision) \(isLoaded) \(Calendar.current.startOfDay(for: .now))"
        if let knownStreak, knownStreak.key == key { return knownStreak.streak }
        let streak = streak(at: .now)
        knownStreak = (key, streak)
        return streak
    }

    /// Screens that read the history load again.
    func historyChanged() { revision += 1 }

    // MARK: - Training

    @discardableResult
    func start(_ day: TrainingSetup.Day, in gym: Gym) -> Bool {
        let sets = Dictionary(uniqueKeysWithValues: day.slots.map { ($0.id, setsToday(of: $0)) })
        let keepsDue = !setup.hasFixedDays && choice?.dayID == day.id && choice?.keepsDue == true
        guard save({ try $0.startWorkout(on: day.day, in: gym, sets: sets, keepsDue: keepsDue) }) else { return false }
        lightSlotIDs.subtract(day.slots.map(\.id))
        (focusID, draft, restChange, warmUpRest, firstEfforts, warmedUp) = (nil, nil, nil, nil, [:], [])
        learnPlace(of: gym)
        isTraining = true
        watch?.openOnWatch(isCardio: false)
        return true
    }

    static func days(since date: Date) -> Int {
        let calendar = Calendar.current
        let days = calendar.dateComponents(
            [.day], from: calendar.startOfDay(for: date), to: calendar.startOfDay(for: .now)).day
        return max(0, days ?? 0)
    }
}
