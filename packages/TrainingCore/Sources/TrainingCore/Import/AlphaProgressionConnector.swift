/// Reads the German exports of Alpha Progression: workouts, plans and measurements.
///
/// The files look like a CSV but are lists of blocks. See `docs/import.md`.
public struct AlphaProgressionConnector: HistoryConnector {
    public let id = "alpha-progression"
    public let displayName = "Alpha Progression"

    public init() {}

    public func recognizes(_ text: String) -> Bool {
        guard let line = Self.lines(of: text).first(where: { !$0.text.isEmpty }) else { return false }
        return Self.workoutHeader(line.text) != nil || Self.planHeader(line.text) != nil
            || Self.measurementHeaders.contains(line.text)
    }

    public func read(_ text: String) throws(ImportError) -> ImportedHistory {
        guard let first = Self.lines(of: text).first(where: { !$0.text.isEmpty })?.text else { throw .unknownFormat }
        if Self.workoutHeader(first) != nil { return Self.workouts(in: text) }
        if Self.planHeader(first) != nil { return Self.plans(in: text) }
        if Self.measurementHeaders.contains(first) { return Self.measurements(in: text) }
        throw .unknownFormat
    }

    private static func workouts(in text: String) -> ImportedHistory {
        var workouts: [ImportedWorkout] = []
        var unread: [ImportedHistory.UnreadLine] = []
        var columns: [Substring] = []

        for line in Self.lines(of: text) where !line.text.isEmpty {
            if let workout = Self.workoutHeader(line.text) {
                workouts.append(workout)
                columns = []
            } else if let exercise = Self.exerciseHeader(line.text), !workouts.isEmpty {
                workouts[workouts.count - 1].exercises.append(exercise)
                columns = []
            } else if line.text.hasPrefix("#;") {
                columns = Self.fields(of: line.text)
            } else if let row = Self.setRow(line.text, columns: columns), workouts.last?.exercises.isEmpty == false {
                guard case .finished(let set) = row else { continue }
                let last = workouts.count - 1
                workouts[last].exercises[workouts[last].exercises.count - 1].sets.append(set)
            } else {
                unread.append(.init(number: line.number, text: String(line.text)))
            }
        }

        for index in workouts.indices {
            workouts[index].exercises.removeAll { $0.sets.isEmpty }
        }
        workouts.removeAll { $0.exercises.isEmpty }
        workouts.sort { $0.start < $1.start }
        return ImportedHistory(workouts: workouts, unreadLines: unread)
    }

    // MARK: - Plans

    private static func plans(in text: String) -> ImportedHistory {
        var plans: [ImportedPlan] = []
        var unread: [ImportedHistory.UnreadLine] = []
        for line in lines(of: text) where !line.text.isEmpty {
            if let plan = planHeader(line.text) {
                plans.append(plan)
            } else if let name = planDay(line.text), !plans.isEmpty {
                plans[plans.count - 1].days.append(.init(name: name, slots: []))
            } else if let slot = planSlot(line.text), let day = plans.last?.days.indices.last {
                plans[plans.count - 1].days[day].slots.append(slot)
            } else {
                unread.append(.init(number: line.number, text: String(line.text)))
            }
        }
        return ImportedHistory(unreadLines: unread, plans: plans)
    }

    /// `"Sample Plan";2026-01-01`
    private static func planHeader(_ line: Substring) -> ImportedPlan? {
        let fields = fields(of: line)
        guard fields.count == 2, let created = timestamp(fields[1] + " 0:00 Uhr") else { return nil }
        return ImportedPlan(name: String(fields[0]), created: created, days: [])
    }

    /// `"Tag 1 · Torso A"`
    private static func planDay(_ line: Substring) -> String? {
        let fields = fields(of: line)
        guard fields.count == 1, fields[0].hasPrefix("Tag ") else { return nil }
        guard let dot = fields[0].firstIndex(of: "·") else { return String(fields[0]) }
        return String(trimmed(fields[0][fields[0].index(after: dot)...]))
    }

    /// `"6. Seitheben · Kabelzug · Superset 1";"2 Sätze";"8 Wdh"`
    private static func planSlot(_ line: Substring) -> ImportedPlan.Slot? {
        let fields = fields(of: line)
        func number(_ unit: String) -> Int? {
            fields.dropFirst().lazy.compactMap { field in
                let words = field.split(separator: " ")
                return words.count == 2 && words[1].hasPrefix(unit) ? Int(words[0]) : nil
            }.first
        }
        guard fields.count >= 2, let exercise = exerciseHeader(fields[0]), let sets = number("S"), sets > 0 else {
            return nil
        }
        return ImportedPlan.Slot(key: exercise.key, sets: sets, reps: number("Wdh"), superset: exercise.superset)
    }

    // MARK: - Measurements

    private static let weightHeader: Substring = "Körpergewicht"
    private static let measurementHeaders: Set<Substring> = [weightHeader, "Körperfettanteil"]

    /// Only the body weight. Everything else in the file is not used anywhere.
    private static func measurements(in text: String) -> ImportedHistory {
        var weights: [ImportedWeight] = []
        var unread: [ImportedHistory.UnreadLine] = []
        var isWeight = false
        for line in lines(of: text) where !line.text.isEmpty {
            let fields = fields(of: line.text)
            if fields.count == 1 {
                isWeight = fields[0] == weightHeader
            } else if isWeight, fields[0] != "DATUM" {
                if fields.count == 2, let date = timestamp(fields[0]), let weight = Weight(parsing: String(fields[1])),
                    weight > .zero {
                    weights.append(ImportedWeight(date: date, weight: weight))
                } else {
                    unread.append(.init(number: line.number, text: String(line.text)))
                }
            }
        }
        return ImportedHistory(unreadLines: unread, weights: weights.sorted { $0.date < $1.date })
    }

    // MARK: - Lines

    private static func lines(of text: String) -> [(number: Int, text: Substring)] {
        let content = text.hasPrefix("\u{FEFF}") ? text.dropFirst() : Substring(text)
        // Swift treats "\r\n" as one character, and `isNewline` covers it.
        return content.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline)
            .enumerated()
            .map { ($0.offset + 1, trimmed($0.element)) }
    }

    /// Splits at semicolons outside of quotes and removes the quotes.
    private static func fields(of line: Substring) -> [Substring] {
        var isQuoted = false
        return line.split(omittingEmptySubsequences: false) { character in
            if character == "\"" { isQuoted.toggle() }
            return character == ";" && !isQuoted
        }
        .map { field in
            field.count >= 2 && field.first == "\"" && field.last == "\"" ? field.dropFirst().dropLast() : field
        }
    }

    private static func trimmed(_ text: Substring) -> Substring {
        var text = text
        while text.first?.isWhitespace == true { text.removeFirst() }
        while text.last?.isWhitespace == true { text.removeLast() }
        return text
    }

    // MARK: - Headers

    /// `"Torso B · Tag 3";"2026-03-05 18:10 Uhr";"1:07 Std."`
    private static func workoutHeader(_ line: Substring) -> ImportedWorkout? {
        let fields = fields(of: line)
        guard fields.count == 3, let start = timestamp(fields[1]) else { return nil }
        return ImportedWorkout(
            title: String(fields[0]), start: start, durationInMinutes: duration(fields[2]), exercises: [])
    }

    /// `"1. Brustpresse · Maschine · 6 Wdh · Superset 1"`
    private static func exerciseHeader(_ line: Substring) -> ImportedExercise? {
        let fields = fields(of: line)
        guard fields.count == 1, let dot = fields[0].firstIndex(of: "."), Int(fields[0][..<dot]) != nil else {
            return nil
        }
        let parts = fields[0][fields[0].index(after: dot)...]
            .split(separator: "·", omittingEmptySubsequences: false)
            .map(trimmed)
        guard parts.count >= 2, !parts[0].isEmpty else { return nil }

        var exercise = ImportedExercise(
            key: ExerciseKey(name: String(parts[0]), equipment: String(parts[1])),
            targetReps: nil, superset: nil, dropSets: 0, sets: [])
        for part in parts.dropFirst(2) {
            let words = part.split(separator: " ")
            guard words.count == 2 else { continue }
            if words[1] == "Wdh" {
                exercise.targetReps = Int(words[0])
            } else if words[0] == "Superset" {
                exercise.superset = Int(words[1])
            } else if words[1].hasPrefix("Dropset") {
                exercise.dropSets = Int(words[0]) ?? 0
            }
        }
        return exercise
    }

    /// `2026-03-05 18:10 Uhr`. The hour can have one digit.
    private static func timestamp(_ text: Substring) -> LocalTimestamp? {
        let words = text.split(separator: " ")
        guard words.count == 3, words[2] == "Uhr" else { return nil }
        let date = words[0].split(separator: "-").compactMap { Int($0) }
        let time = words[1].split(separator: ":").compactMap { Int($0) }
        guard date.count == 3, time.count == 2,
            (1...12).contains(date[1]), (1...31).contains(date[2]),
            (0...23).contains(time[0]), (0...59).contains(time[1])
        else { return nil }
        return LocalTimestamp(year: date[0], month: date[1], day: date[2], hour: time[0], minute: time[1])
    }

    /// `58 Min.`, `1 Std.` or `1:07 Std.`
    private static func duration(_ text: Substring) -> Int? {
        let words = text.split(separator: " ")
        guard words.count == 2 else { return nil }
        let numbers = words[0].split(separator: ":").compactMap { Int($0) }
        switch (words[1], numbers.count) {
        case ("Min.", 1): return numbers[0]
        case ("Std.", 1): return numbers[0] * 60
        case ("Std.", 2): return numbers[0] * 60 + numbers[1]
        default: return nil
        }
    }

    // MARK: - Sets

    private enum Row {
        case finished(ImportedSet)
        /// A planned set that was never done.
        case empty
    }

    private static func setRow(_ line: Substring, columns: [Substring]) -> Row? {
        let values = fields(of: line)
        guard columns.count >= 2, values.count == columns.count, Int(values[0]) != nil else { return nil }
        let row = Dictionary(zip(columns, values)) { first, _ in first }
        if values.dropFirst().contains("-") { return .empty }

        if let time = row["MIN."] {
            let parts = time.split(separator: ":").compactMap { Int($0) }
            guard parts.count == 2 else { return nil }
            return .finished(.timed(seconds: parts[0] * 60 + parts[1]))
        }

        guard let loadText = row["KG"], let load = Weight(parsing: String(loadText)),
            let reps = row["WDH"].flatMap({ Int($0) })
        else { return nil }
        let reserve = row["RIR"].flatMap { Weight(parsing: String($0))?.kilograms }
        let record = SetRecord(load: load, reps: reps, reserve: reserve)
        let isRelative = loadText.hasPrefix("+") || loadText.hasPrefix("-")
        return .finished(isRelative ? .bodyWeight(record) : .lifted(record))
    }
}
