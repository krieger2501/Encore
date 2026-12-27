import Foundation
import TrainingCore
import TrainingStore

/// A file that was read, and what the user decided about it so far.
struct ImportDraft {
    struct UnknownExercise: Identifiable {
        let key: ExerciseKey
        let count: Int
        var id: ExerciseKey { key }
    }

    /// Rarer exercises are not worth a question. They keep their name.
    static let askFrom = 5

    let sourceName: String
    let history: ImportedHistory
    let assignments: [GymSuggester.Assignment?]
    /// Names that are frequent but not in the catalog, most frequent first.
    let unknown: [UnknownExercise]
    let matchedShare: Double
    private let matched: [ExerciseKey: ExerciseChoice]

    var gyms: [GymSuggester.Clue: UUID] = [:]
    var answers: [ExerciseKey: ExerciseChoice] = [:]

    init(text: String, gyms available: [Gym]) throws {
        guard let connector = HistoryConnectors.matching(text) else { throw ImportError.unknownFormat }
        let history = try connector.read(text)
        let mapper = ExerciseMapper()
        var counts: [ExerciseKey: Int] = [:]
        for exercise in history.workouts.flatMap(\.exercises) { counts[exercise.key, default: 0] += 1 }
        var matched: [ExerciseKey: ExerciseChoice] = [:]
        for key in counts.keys {
            if let definition = mapper.definition(for: key) { matched[key] = .catalog(definition.id) }
        }

        sourceName = connector.displayName
        self.history = history
        self.matched = matched
        assignments = GymSuggester().assignments(for: history.workouts)
        unknown = counts.filter { matched[$0.key] == nil && $0.value >= Self.askFrom }
            .map { UnknownExercise(key: $0.key, count: $0.value) }
            .sorted { ($0.count, $1.key.name) > ($1.count, $0.key.name) }
        let total = counts.values.reduce(0, +)
        let found = counts.filter { matched[$0.key] != nil }.values.reduce(0, +)
        matchedShare = total == 0 ? 0 : Double(found) / Double(total)

        // A rack in steps of 2 kg fits the gym that has such a rack, if there is only one.
        for (clue, step) in [(GymSuggester.Clue.twoKilogramSteps, 2.0), (.twoAndAHalfKilogramSteps, 2.5)] {
            let fitting = available.filter { $0.equipment.dumbbellStep == .kilograms(step) }
            if fitting.count == 1, count(of: clue) > 0 { self.gyms[clue] = fitting[0].id }
        }
    }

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

    var request: ImportRequest {
        ImportRequest(
            history: history, assignments: assignments, gyms: gyms,
            choices: matched.merging(answers) { _, answer in answer })
    }

    /// Everything lifted so far, in tonnes. Dumbbells count once.
    var tonnes: Double {
        history.workouts.flatMap(\.exercises).flatMap(\.sets).reduce(0) { sum, set in
            guard case .lifted(let record) = set else { return sum }
            return sum + record.load.kilograms * Double(record.reps) / 1000
        }
    }
}
