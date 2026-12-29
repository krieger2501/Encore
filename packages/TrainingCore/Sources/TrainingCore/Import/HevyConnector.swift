/// Reads the workouts from Hevy, one set per line. See `docs/import.md`.
public struct HevyConnector: HistoryConnector {
    public let id = "hevy"
    public let displayName = "Hevy"

    public init() {}

    public func recognizes(_ text: String) -> Bool {
        CSVTable(text).has("start_time", "exercise_title", "set_type", "reps")
    }

    public func read(_ text: String) throws(ImportError) -> ImportedHistory {
        guard recognizes(text) else { throw .unknownFormat }
        return SetTable.history(in: CSVTable(text), parse: Self.set)
    }

    private static func set(in row: CSVTable.Row) throws -> SetRow {
        guard let start = row["start_time"].flatMap(LocalTimestamp.init(exported:)), let exercise = row["exercise_title"]
        else { throw UnreadableRow() }
        let minutes = row["end_time"].flatMap(LocalTimestamp.init(exported:))?.minutes(since: start)
        let kind: SetRow.Kind = switch row["set_type"] {
        case "warmup": .warmUp
        case "dropset": .dropSet
        // Failure, and whatever comes later, is still a set.
        default: .working
        }
        let load = try row.weight(row["weight_kg"], in: .kilograms) ?? row.weight(row["weight_lbs"], in: .pounds)
        return try SetRow(
            workout: row["title"] ?? "", start: start, durationInMinutes: minutes.flatMap { $0 > 0 ? $0 : nil },
            exercise: ExerciseKey(title: exercise), superset: row.count(row["superset_id"]), kind: kind,
            order: row.count(row["set_index"]), load: load, reps: row.count(row["reps"]),
            seconds: row.count(row["duration_seconds"]),
            hasDistance: (row.number(row["distance_km", "distance_miles"]) ?? 0) > 0, reserve: row.reserve(row["rpe"]))
    }
}
