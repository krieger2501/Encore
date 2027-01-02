import Foundation
import TrainingCore
import TrainingStore

/// The files that were read, and what the user decided about them so far.
struct ImportDraft {
    struct UnknownExercise: Identifiable {
        let key: ExerciseKey
        let count: Int
        var id: ExerciseKey { key }
    }

    /// Rarer exercises are not worth a question. They keep their name.
    static let askFrom = 5

    let history: ImportedHistory
    let assignments: [GymSuggester.Assignment?]
    /// Names that are frequent but not in the catalog, most frequent first.
    let unknown: [UnknownExercise]
    let matchedShare: Double
    private let matched: [ExerciseKey: ExerciseChoice]

    var gyms: [GymSuggester.Clue: UUID] = [:]
    var answers: [ExerciseKey: ExerciseChoice] = [:]
    var takesHistory: Bool
    var takesPlan: Bool
    var takesWeights: Bool

    /// - Parameters:
    ///   - hasPlan: The user trains by a plan already. It stays the active one, unless the files contain nothing but a plan.
    ///   - knowsWeights: The body weight already comes from somewhere else, so it is not offered as a default.
    init(texts: [String], gyms available: [Gym], hasPlan: Bool, knowsWeights: Bool) throws {
        var history = ImportedHistory()
        // Files without anything useful, like the list of own exercises, do not hurt.
        for text in texts { if let connector = HistoryConnectors.matching(text, unit: .current) { history.add(try connector.read(text)) } }
        guard !history.workouts.isEmpty || history.currentPlan != nil || !history.weights.isEmpty else {
            throw ImportError.unknownFormat
        }
        let mapper = ExerciseMapper()
        var counts: [ExerciseKey: Int] = [:]
        for exercise in history.workouts.flatMap(\.exercises) { counts[exercise.key, default: 0] += 1 }
        let planned = Set(history.currentPlan?.days.flatMap(\.slots).map(\.key) ?? [])
        for key in planned where counts[key] == nil { counts[key] = 0 }
        var matched: [ExerciseKey: ExerciseChoice] = [:]
        for key in counts.keys {
            if let definition = mapper.definition(for: key) { matched[key] = .catalog(definition.id) }
        }

        takesHistory = !history.workouts.isEmpty
        takesPlan = history.currentPlan != nil && (!hasPlan || (history.workouts.isEmpty && history.weights.isEmpty))
        takesWeights = !history.weights.isEmpty && !knowsWeights
        self.history = history
        self.matched = matched
        assignments = GymSuggester().assignments(for: history.workouts)
        unknown = counts.filter { matched[$0.key] == nil && ($0.value >= Self.askFrom || planned.contains($0.key)) }
            .map { UnknownExercise(key: $0.key, count: $0.value) }
            .sorted { ($0.count, $1.key.name) > ($1.count, $0.key.name) }
        let total = counts.values.reduce(0, +)
        let found = counts.filter { matched[$0.key] != nil }.values.reduce(0, +)
        matchedShare = total == 0 ? 0 : Double(found) / Double(total)

        // With a single gym nobody is asked, so nothing may be guessed either. The question comes at the machine.
        guard available.count > 1 else { return }
        // A rack in steps of 2 kg fits the gym that has such a rack, if there is only one.
        for (clue, step) in [(GymSuggester.Clue.twoKilogramSteps, 2.0), (.twoAndAHalfKilogramSteps, 2.5)] {
            let fitting = available.filter { $0.equipment.dumbbellStep == .kilograms(step) }
            if fitting.count == 1, count(of: clue) > 0 { self.gyms[clue] = fitting[0].id }
        }
    }

    var takesSomething: Bool { takesHistory || takesPlan || takesWeights }

    var setCount: Int {
        history.workouts.flatMap(\.exercises).reduce(0) { $0 + $1.sets.count }
    }

    var clues: [GymSuggester.Clue] {
        GymSuggester.Clue.allCases.filter { count(of: $0) > 0 }
    }

    /// Workouts per group. `nil` counts the ones without any hint.
    func count(of clue: GymSuggester.Clue?) -> Int {
        assignments.count { $0?.clue == clue }
    }

    /// The current plan with the exercises that Encore knows by now.
    var plan: PlanTemplate? {
        history.currentPlan?.template { key in
            guard case .catalog(let id) = answers[key] ?? matched[key] else { return nil }
            return id
        }
    }

    /// Names worth a question, given what comes along.
    var asked: [UnknownExercise] {
        let planned = Set(takesPlan ? history.currentPlan?.days.flatMap(\.slots).map(\.key) ?? [] : [])
        return unknown.filter { (takesHistory && $0.count >= Self.askFrom) || planned.contains($0.key) }
    }

    /// Exercises of the plan that nobody matched, so they are missing in it.
    var missingInPlan: [String] {
        let keys = history.currentPlan?.days.flatMap(\.slots).map(\.key) ?? []
        var seen: Set<ExerciseKey> = []
        return keys.filter { key in
            if case .catalog = answers[key] ?? matched[key] { return false }
            return seen.insert(key).inserted
        }
        .map(\.name)
    }

    /// Whole years between the first and the last workout.
    var years: Int {
        guard let first = history.workouts.first?.start, let last = history.workouts.last?.start else { return 0 }
        return last.year - first.year - ((last.month, last.day) < (first.month, first.day) ? 1 : 0)
    }

    var request: ImportRequest {
        var chosen = history
        if !takesHistory { chosen.workouts = [] }
        if !takesWeights { chosen.weights = [] }
        return ImportRequest(
            history: chosen, assignments: takesHistory ? assignments : [], gyms: gyms,
            choices: matched.merging(answers) { _, answer in answer }, plan: takesPlan ? plan : nil)
    }

    /// Everything lifted so far, in tonnes. Dumbbells count once.
    var tonnes: Double {
        history.workouts.flatMap(\.exercises).flatMap(\.sets).reduce(0) { sum, set in
            guard case .lifted(let record) = set else { return sum }
            return sum + record.load.kilograms * Double(record.reps) / 1000
        }
    }
}
