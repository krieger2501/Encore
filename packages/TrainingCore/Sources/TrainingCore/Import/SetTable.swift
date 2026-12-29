/// One line of an app that exports one set per line, like Hevy and Strong.
struct SetRow {
    enum Kind {
        case working, warmUp, dropSet
    }

    var workout: String
    var start: LocalTimestamp
    var durationInMinutes: Int?
    var exercise: ExerciseKey
    var superset: Int?
    var kind: Kind
    /// Position within the exercise, if the file has one. It starts again when the same exercise is done twice.
    var order: Int?
    var load: Weight?
    var reps: Int?
    var seconds: Int?
    var hasDistance: Bool
    var reserve: Double?
}

/// Puts the lines back together to workouts and exercises.
struct SetTable {
    private var workouts: [ImportedWorkout] = []
    private var unread: [ImportedHistory.UnreadLine] = []
    private var lastOrder: Int?
    private let mapper = ExerciseMapper()

    /// - Parameter parse: Reads one row. `nil` for rows that are not sets, an error for rows nobody understands.
    static func history(in table: CSVTable, parse: (CSVTable.Row) throws -> SetRow?) -> ImportedHistory {
        var sets = SetTable()
        for row in table {
            do {
                guard !row.isBroken else { throw UnreadableRow() }
                if let set = try parse(row) { try sets.add(set) }
            } catch {
                sets.unread.append(.init(number: row.number, text: row.text))
            }
        }
        return sets.history
    }

    private var history: ImportedHistory {
        var workouts = self.workouts
        for index in workouts.indices {
            workouts[index].exercises.removeAll { $0.sets.isEmpty }
        }
        workouts.removeAll { $0.exercises.isEmpty }
        workouts.sort { $0.start < $1.start }
        return ImportedHistory(workouts: workouts, unreadLines: unread)
    }

    private mutating func add(_ row: SetRow) throws {
        if workouts.last?.start != row.start || workouts.last?.title != row.workout {
            workouts.append(.init(
                title: row.workout, start: row.start, durationInMinutes: row.durationInMinutes, exercises: []))
        }
        let workout = workouts.count - 1
        let startsAgain = if let order = row.order, let lastOrder { order <= lastOrder } else { false }
        if workouts[workout].exercises.last?.key != row.exercise || startsAgain {
            workouts[workout].exercises.append(.init(
                key: row.exercise, targetReps: nil, superset: row.superset, dropSets: 0, sets: []))
            lastOrder = nil
        }
        lastOrder = row.order ?? lastOrder

        guard row.kind != .warmUp, let set = try importedSet(of: row) else { return }
        let exercise = workouts[workout].exercises.count - 1
        workouts[workout].exercises[exercise].sets.append(set)
        if row.kind == .dropSet {
            workouts[workout].exercises[exercise].dropSets += 1
        } else {
            workouts[workout].exercises[exercise].dropSets = 0
        }
    }

    // MARK: - Sets

    /// Exercises that are cardio even if only the time was logged.
    private static let cardio: Set<String> = [
        "Aerobics", "Air Bike", "Boxing", "Climbing", "Cycling", "Elliptical Machine", "Elliptical Trainer", "HIIT", "Hiking",
        "Jump Rope", "Pilates", "Rowing", "Rowing Machine", "Running", "Skating", "Skiing", "Snowboarding", "Spinning",
        "Stair Machine", "Stretching", "Swimming", "Treadmill", "Walking", "Warm Up", "Yoga",
    ]

    /// `nil` for cardio and for sets that were planned but never done.
    private func importedSet(of row: SetRow) throws -> ImportedSet? {
        guard !Self.cardio.contains(row.exercise.name) else { return nil }
        let definition = mapper.definition(for: row.exercise)
        let reps = row.reps ?? 0
        let seconds = row.seconds ?? 0

        if seconds > 0, definition?.isTimed == true { return .timed(seconds: seconds) }
        if reps > 0 {
            let load = row.load ?? .zero
            let record = SetRecord(load: load, reps: reps, reserve: row.reserve)
            switch row.exercise.equipment {
            case "Assisted":
                // Written without a sign: 20 means that the machine takes 20 kg away.
                return .bodyWeight(SetRecord(load: Weight(grams: -abs(load.grams)), reps: reps, reserve: row.reserve))
            case "Weighted", "Bodyweight":
                return .bodyWeight(record)
            case "" where load == .zero:
                return .bodyWeight(record)
            default:
                return definition?.equipment == .bodyWeight ? .bodyWeight(record) : .lifted(record)
            }
        }
        if seconds > 0, !row.hasDistance { return .timed(seconds: seconds) }
        // A distance for an exercise that Encore counts in another way, like a farmer's walk in meters.
        if row.hasDistance, definition != nil { throw UnreadableRow() }
        return nil
    }
}

struct UnreadableRow: Error {}

extension CSVTable.Row {
    /// A number with a decimal point or comma. Missing is fine, anything else is an error.
    func number(_ text: String?) throws -> Double? {
        guard let text else { return nil }
        guard let value = Double(String(text.map { $0 == "," ? "." : $0 })), abs(value) < 100_000 else {
            throw UnreadableRow()
        }
        return value
    }

    /// Some versions write whole numbers as `8.0`.
    func count(_ text: String?) throws -> Int? {
        guard let value = try number(text) else { return nil }
        guard value >= 0 else { throw UnreadableRow() }
        return Int(value.rounded())
    }

    func weight(_ text: String?, in unit: WeightUnit) throws -> Weight? {
        try number(text).map(unit.weight)
    }

    /// Effort from 1 to 10 as repetitions in reserve. Nothing depends on it, so odd values do not hurt the set.
    func reserve(_ text: String?) -> Double? {
        guard let effort = try? number(text), (1...10).contains(effort) else { return nil }
        return 10 - effort
    }
}

extension ExerciseKey {
    /// `Bench Press (Barbell)` becomes the name and the equipment. Many names have no equipment.
    init(title: String) {
        let title = title.trimmed
        if title.last == ")", let bracket = title.lastIndex(of: "("), bracket != title.startIndex {
            let equipment = title[title.index(after: bracket)...].dropLast()
            self.init(name: title[..<bracket].trimmed, equipment: equipment.trimmed)
        } else {
            self.init(name: title, equipment: "")
        }
    }
}

extension LocalTimestamp {
    private static let months: [Set<String>] = [
        ["jan"], ["feb"], ["mar", "mär", "mrz"], ["apr"], ["may", "mai"], ["jun"],
        ["jul"], ["aug"], ["sep"], ["oct", "okt"], ["nov"], ["dec", "dez"],
    ]

    /// `28 Mar 2025, 17:29`, `Mar 28, 2025, 5:29 PM`, `28. März 2025, 17:29` or `2025-03-28 17:29:11`.
    init?(exported text: String) {
        var year: Int?, month: Int?, day: Int?, hour: Int?, minute: Int?
        var isAfternoon: Bool?
        for word in text.split(whereSeparator: { $0.isWhitespace || $0 == "," }).map({ $0.lowercased() }) {
            let clock = word.split(separator: ":").map { Int($0) }
            let date = word.split(separator: "-").map { Int($0) }
            if clock.count >= 2 {
                (hour, minute) = (clock[0], clock[1])
            } else if date.count == 3 {
                (year, month, day) = (date[0], date[1], date[2])
            } else if let number = Int(word.last == "." ? String(word.dropLast()) : word) {
                if number >= 1000 { year = number } else { day = number }
            } else if word == "am" || word == "pm" {
                isAfternoon = word == "pm"
            } else if let index = Self.months.firstIndex(where: { $0.contains(String(word.prefix(3))) }) {
                month = index + 1
            }
        }
        if let isAfternoon, let twelve = hour { hour = twelve % 12 + (isAfternoon ? 12 : 0) }
        guard let year, let month, let day, let hour, let minute, (1970...9999).contains(year),
            (1...12).contains(month), (1...31).contains(day), (0...23).contains(hour), (0...59).contains(minute)
        else { return nil }
        self.init(year: year, month: month, day: day, hour: hour, minute: minute)
    }

    func minutes(since start: LocalTimestamp) -> Int {
        (dayNumber - start.dayNumber) * 24 * 60 + (hour - start.hour) * 60 + minute - start.minute
    }
}
