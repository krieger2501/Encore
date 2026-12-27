// Reads an export on your own machine and prints a summary. Nothing is stored or sent.
//
//     swift run import-check ~/Downloads/Workouts.csv
import Foundation
import TrainingCore

guard CommandLine.arguments.count == 2 else {
    print("Usage: import-check <export file>")
    exit(64)
}

do {
    let text = try String(contentsOfFile: CommandLine.arguments[1], encoding: .utf8)
    guard let connector = HistoryConnectors.matching(text) else {
        print("No connector recognises this file.")
        exit(65)
    }
    let history = try connector.read(text)
    let exercises = history.workouts.flatMap(\.exercises)

    print("Source:    \(connector.displayName)")
    print("Workouts:  \(history.workouts.count)")
    print("Exercises: \(exercises.count)")
    print("Sets:      \(exercises.reduce(0) { $0 + $1.sets.count })")
    print("Unread:    \(history.unreadLines.count)")
    for line in history.unreadLines.prefix(10) { print("  line \(line.number): \(line.text)") }

    let mapper = ExerciseMapper()
    let keys = Set(exercises.map(\.key))
    let matched = keys.filter { mapper.definition(for: $0) != nil }
    let matchedEntries = exercises.filter { matched.contains($0.key) }.count
    print("Matched:   \(matched.count) of \(keys.count) exercises, \(matchedEntries) of \(exercises.count) entries")

    print("Gym hints:")
    let assignments = GymSuggester().assignments(for: history.workouts)
    for clue in GymSuggester.Clue.allCases {
        let found = assignments.compactMap(\.self).filter { $0.clue == clue }
        let direct = found.filter { $0.confidence == .directClue }.count
        print("  \(clue.rawValue): \(found.count) workouts, \(direct) with a direct clue")
    }
    print("  no hint: \(assignments.filter { $0 == nil }.count)")
} catch {
    print("Could not read the file: \(error)")
    exit(1)
}
