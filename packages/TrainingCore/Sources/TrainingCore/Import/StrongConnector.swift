/// Reads the workouts from Strong, one set per line. The columns differ between versions, see `docs/import.md`.
public struct StrongConnector: HistoryConnector {
    public let id = "strong"
    public let displayName = "Strong"

    /// Some versions export plain numbers. Then it is the unit that the user prefers.
    let unit: WeightUnit

    public init(unit: WeightUnit = .kilograms) {
        self.unit = unit
    }

    public func recognizes(_ text: String) -> Bool {
        CSVTable(text).has("date", "exercise name", "set order", "reps")
    }

    public func read(_ text: String) throws(ImportError) -> ImportedHistory {
        guard recognizes(text) else { throw .unknownFormat }
        return SetTable.history(in: CSVTable(text), parse: set)
    }

    /// `nil` for rests and notes, which are lines of their own.
    private func set(in row: CSVTable.Row) throws -> SetRow? {
        let order = row["set order"]
        if let order, ["rest timer", "note", "notes"].contains(order.lowercased()) { return nil }
        guard let start = row["date"].flatMap(LocalTimestamp.init(exported:)), let exercise = row["exercise name"] else {
            throw UnreadableRow()
        }
        let kind: SetRow.Kind = switch order?.uppercased() {
        case "W": .warmUp
        case "D": .dropSet
        default: .working
        }
        let isNumbered = kind == .working && order?.uppercased() != "F"
        return try SetRow(
            workout: row["workout name"] ?? "", start: start,
            durationInMinutes: row["duration", "workout duration", "duration (sec)"].flatMap(Self.minutes),
            exercise: ExerciseKey(title: exercise), superset: nil, kind: kind,
            order: isNumbered ? row.count(order) : nil, load: load(in: row), reps: row.count(row["reps"]),
            seconds: row.count(row["seconds"]),
            hasDistance: (row.number(row["distance", "distance (meters)"]) ?? 0) > 0, reserve: row.reserve(row["rpe"]))
    }

    /// The unit is in the name of the column, in a column of its own, or missing.
    private func load(in row: CSVTable.Row) throws -> Weight? {
        if let text = row["weight (lbs)", "weight (lb)"] { return try row.weight(text, in: .pounds) }
        if let text = row["weight (kg)"] { return try row.weight(text, in: .kilograms) }
        let named = row["weight unit"].map { $0.lowercased().hasPrefix("lb") ? WeightUnit.pounds : .kilograms }
        return try row.weight(row["weight"], in: named ?? unit)
    }

    /// `1h 5m`, `48m`, `1h5min` or plain seconds.
    private static func minutes(_ text: String) -> Int? {
        var seconds = 0
        var digits = ""
        var isUnitRead = false
        for character in text.lowercased() where !character.isWhitespace {
            if ("0"..."9").contains(character) {
                digits.append(character)
                isUnitRead = false
            } else if !isUnitRead {
                guard digits.count < 7, let number = Int(digits), let factor = ["h": 3600, "m": 60, "s": 1][character] else {
                    return nil
                }
                seconds += number * factor
                digits = ""
                isUnitRead = true
            }
        }
        if digits.count < 7, let plain = Int(digits) { seconds += plain }
        return seconds >= 60 ? seconds / 60 : nil
    }
}
