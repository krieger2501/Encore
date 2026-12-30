import Foundation
import Observation
import TrainingCore
import TrainingStore

/// Everything the history knows about one exercise: its sessions, the machines, the next step and the trend.
@Observable
final class ExerciseProgress {
    struct Point: Identifiable {
        let id: Int
        let date: Date
        /// Percent compared with the first session shown.
        let change: Double
        let machineID: UUID?
    }

    struct MachineRow: Identifiable {
        let id: UUID?
        let name: String
        let gym: String
        let best: String
    }

    enum Period: Int, CaseIterable {
        case quarter = 3, year = 12, all = 0

        var name: String {
            switch self {
            case .quarter: localized("3 months")
            case .year: localized("1 year")
            case .all: localized("All")
            }
        }
    }

    let exerciseID: String
    /// The staircase, the goal and the totals belong to one machine.
    var machineID: UUID?
    var period = Period.quarter

    private(set) var sessions: [ExerciseSession] = []
    /// All machines that were ever used, the last one first.
    private(set) var machineRows: [MachineRow] = []
    private(set) var goal: Goal?
    private(set) var points: [Point] = []
    /// The machines of the trend.
    private(set) var machines: [MachineRow] = []
    private(set) var isReady = false

    private let model: AppModel

    /// - Parameter machineID: Where to start. Without it the machine that was used last.
    init(_ exerciseID: String, on machineID: UUID?, model: AppModel) {
        self.exerciseID = exerciseID
        self.machineID = machineID
        self.model = model
    }

    var definition: ExerciseDefinition? { ExerciseCatalog.definition(id: exerciseID) }
    var machine: Machine? { model.setup.machines.first { $0.id == machineID } }
    var here: [ExerciseSession] { sessions.filter { $0.machineID == machineID } }

    var stairs: [StairsChart.Step] {
        here.suffix(9).compactMap { session in
            session.sets.map(\.load).max().map { StairsChart.Step(date: session.date, load: $0) }
        }
    }

    /// The plan knows the repetitions. Without a plan, common ones do.
    private var range: (sets: Int, reps: ClosedRange<Int>) {
        let slot = model.setup.days.flatMap(\.slots).first { $0.exerciseID == exerciseID }
        return slot.map { ($0.sets, $0.minReps...$0.maxReps) } ?? (2, definition.map { RepLevel.usual(for: $0).range } ?? 8...12)
    }

    var ladder: LoadLadder? {
        guard let definition, let equipment = gym?.equipment, !definition.needsMachine || machine != nil else { return nil }
        return Loading(exercise: definition, machine: machine, equipment: equipment).ladder
    }

    private var gym: Gym? {
        model.setup.gyms.first { $0.id == machine?.gymID } ?? model.currentGym
    }

    var step: Weight {
        guard let last = stairs.last?.load, let next = ladder?.next(after: last) else { return .kilograms(2.5) }
        return next - last
    }

    var nextStep: SessionPlanner.Session? {
        guard model.settings.showsSuggestions, let definition, let gym, !here.isEmpty, !definition.needsMachine || machine != nil else { return nil }
        return model.nextSession(of: definition, on: machine, in: gym, sets: range.sets, reps: range.reps)
    }

    var stepAfter: Weight? { stairs.last.flatMap { ladder?.next(after: $0.load) } }

    /// The first set unlocks the next load. How far it is, and how far it has to go.
    func firstSet(at load: Weight) -> (reps: Int, goal: Int) {
        let reps = here.last?.sets.first { $0.load == load }?.reps ?? 0
        guard let definition, let gym else { return (reps, range.reps.upperBound) }
        let loading = Loading(exercise: definition, machine: machine, equipment: gym.equipment)
        let advisor = model.planner(for: definition, loading, sets: range.sets, reps: range.reps).advisor
        return (reps, advisor.goal(at: load) ?? range.reps.upperBound)
    }

    func label(_ load: Weight) -> String { definition?.label(for: load) ?? load.formatted }

    func summary(_ sets: [SetRecord]) -> String {
        guard let load = sets.map(\.load).max() else { return "" }
        return setLabel(load, counts: sets.filter { $0.load == load }.map(\.reps), of: definition)
    }

    var changeSinceStart: (value: String, title: String)? {
        guard here.count > 2, let first = here.first else { return nil }
        let index = model.strengthIndex(of: exerciseID, in: here)
        guard let last = index.last else { return nil }
        let change = Int(((last - 1) * 100).rounded())
        let format = Date.FormatStyle.dateTime.locale(AppLanguage.current.locale)
        let isThisYear = Calendar.current.isDate(first.date, equalTo: .now, toGranularity: .year)
        let since = first.date.formatted(isThisYear ? format.month(.wide) : format.month(.abbreviated).year())
        return ("\(change < 0 ? "−" : "+")\(abs(change)) %", localized("since \(since)"))
    }

    private func strength(_ sets: [SetRecord]) -> Double {
        sets.map { model.strength(of: exerciseID, $0) }.max() ?? 0
    }

    func progress(of goal: Goal) -> Double {
        let best = here.map { strength($0.sets) }.max() ?? goal.startStrength
        return GoalForecast.progress(
            start: goal.startStrength * 0.8, now: best,
            goal: model.strength(of: exerciseID, SetRecord(load: goal.load, reps: goal.reps)))
    }

    func forecast(_ load: Weight, _ reps: Int) -> Int? {
        GoalForecast.weeks(
            points: here.map { .init(daysAgo: AppModel.days(since: $0.date), strength: strength($0.sets)) },
            goal: model.strength(of: exerciseID, SetRecord(load: load, reps: reps)))
    }

    func goalDetail(_ goal: Goal) -> String {
        if let reached = goal.reachedAt { return localized("On \(reached.shortDay). Tap for the next one.") }
        return goalForecastLabel(forecast(goal.load, goal.reps))
    }

    func load() {
        let isFirst = !isReady
        sessions = model.read { try $0.sessions(of: exerciseID) } ?? []
        machineRows = rows(for: sessions)
        if isFirst && machineID == nil || !machineRows.contains(where: { $0.id == machineID }) {
            machineID = machineRows.first { row in model.setup.machines.contains { $0.id == row.id } }?.id ?? machineRows.first?.id
        }
        let goals = (model.read { try $0.goals() } ?? []).filter { $0.exerciseID == exerciseID && $0.machineID == machineID }
        goal = goals.first
        var shown = sessions
        if period != .all, let start = Calendar.current.date(byAdding: .month, value: -period.rawValue, to: .now) {
            let recent = sessions.filter { $0.date >= start }
            // A long pause should not end in an empty chart.
            if recent.count > 1 { shown = recent }
        }
        points = zip(shown, model.strengthIndex(of: exerciseID, in: shown)).enumerated().map { index, pair in
            Point(id: index, date: pair.0.date, change: (pair.1 - 1) * 100, machineID: pair.0.machineID)
        }
        machines = rows(for: shown)
        isReady = true
    }

    /// The best set on the chosen machine, and what was moved there.
    var best: SetRecord? { here.flatMap(\.sets).max { ($0.load, $0.reps) < ($1.load, $1.reps) } }
    var moved: Double { here.flatMap(\.sets).reduce(0) { $0 + model.moved(exerciseID, $1.load, $1.reps) } }

    /// Machines of the shown sessions, last used first, each with its best set.
    private func rows(for sessions: [ExerciseSession]) -> [MachineRow] {
        let known = model.read { try $0.everyMachine() } ?? []
        let gyms = model.read { try $0.everyGym() } ?? []
        let exercise = ExerciseCatalog.definition(id: exerciseID)
        var seen: [UUID?] = []
        for session in sessions.reversed() where !seen.contains(session.machineID) { seen.append(session.machineID) }
        return seen.map { machineID in
            let sets = sessions.filter { $0.machineID == machineID }.flatMap(\.sets)
            let best = sets.max { ($0.load, $0.reps) < ($1.load, $1.reps) }
            let machine = known.first { $0.id == machineID }
            let isOpen = machine == nil && exercise?.needsMachine != false
            return MachineRow(
                id: machineID,
                name: machine?.name ?? (isOpen ? localized("Machine not assigned") : exercise?.equipment.name ?? ""),
                gym: gyms.first { $0.id == machine?.gymID }?.name ?? (isOpen ? localized("From the import") : localized("In every gym")),
                best: best.map { setLabel($0, of: exercise) } ?? "")
        }
    }
}
