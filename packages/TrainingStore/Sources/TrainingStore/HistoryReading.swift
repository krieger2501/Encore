import Foundation
import GRDB
import TrainingCore

/// One session with an exercise, on whichever machine it was.
public struct ExerciseSession: Equatable, Sendable {
    public var machineID: UUID?
    public var gymID: UUID
    public var date: Date
    public var sets: [SetRecord]
    /// The repetitions it was planned with. `nil` for a workout from another app.
    public var range: ClosedRange<Int>?
}

/// A line in the list of all workouts.
public struct ListedWorkout: Equatable, Identifiable, Sendable {
    public var workout: Workout
    public var setCount: Int
    public var id: UUID { workout.id }
}

extension TrainingStore {
    /// Finished workouts, newest first.
    public func finishedWorkouts(since date: Date? = nil, until end: Date? = nil, limit: Int = 200) throws -> [WorkoutLog] {
        try writer.read { db in
            var request = Workout.filter(Column("finishedAt") != nil)
            if let date { request = request.filter(Column("startedAt") >= date) }
            if let end { request = request.filter(Column("startedAt") < end) }
            return try request.order(Column("startedAt").desc).limit(limit).fetchAll(db)
                .map { try WorkoutLog.fetch($0, db) }
        }
    }

    /// Every finished workout without its sets, newest first. For long lists.
    public func workoutList() throws -> [ListedWorkout] {
        try writer.read { db in
            let rows = try Row.fetchAll(
                db,
                sql: """
                    SELECT workout.*, COUNT(setEntry.id) AS setCount FROM workout
                    JOIN workoutSlot ON workoutSlot.workoutID = workout.id JOIN setEntry ON setEntry.workoutSlotID = workoutSlot.id
                    WHERE workout.finishedAt IS NOT NULL GROUP BY workout.id ORDER BY workout.startedAt DESC
                    """)
            return try rows.map { try ListedWorkout(workout: Workout(row: $0), setCount: $0["setCount"]) }
        }
    }

    public func finishedWorkoutCount() throws -> Int {
        try writer.read { db in try Workout.filter(Column("finishedAt") != nil).fetchCount(db) }
    }

    /// Exercises with a history, most trained first.
    public func trainedExerciseIDs() throws -> [String] {
        try writer.read { db in
            try String.fetchAll(
                db,
                sql: """
                    SELECT setEntry.exerciseID
                    FROM setEntry
                    JOIN workoutSlot ON workoutSlot.id = setEntry.workoutSlotID
                    JOIN workout ON workout.id = workoutSlot.workoutID
                    WHERE workout.finishedAt IS NOT NULL
                    GROUP BY setEntry.exerciseID
                    ORDER BY COUNT(DISTINCT workout.id) DESC, setEntry.exerciseID
                    """)
        }
    }

    /// Another app does not tell what was planned.
    static func plannedRange(_ row: Row) -> ClosedRange<Int>? {
        let (low, high, isImported): (Int, Int, Bool) = (row["minReps"], row["maxReps"], row["isImported"])
        return isImported || low > high ? nil : low...high
    }

    /// Every session with this exercise on all machines, oldest first.
    public func sessions(of exerciseID: String) throws -> [ExerciseSession] {
        try writer.read { db in
            let rows = try Row.fetchAll(
                db,
                sql: """
                    SELECT workout.id AS workoutID, workout.gymID, workout.startedAt,
                        setEntry.machineID, setEntry.load, setEntry.reps,
                        workoutSlot.minReps, workoutSlot.maxReps, workout.importID IS NOT NULL AS isImported
                    FROM setEntry
                    JOIN workoutSlot ON workoutSlot.id = setEntry.workoutSlotID
                    JOIN workout ON workout.id = workoutSlot.workoutID
                    WHERE setEntry.exerciseID = ? AND workout.finishedAt IS NOT NULL
                    ORDER BY workout.startedAt, setEntry.machineID, setEntry.completedAt
                    """,
                arguments: [exerciseID])
            var sessions: [ExerciseSession] = []
            var lastWorkoutID: UUID?
            for row in rows {
                let workoutID: UUID = row["workoutID"]
                let machineID: UUID? = row["machineID"]
                let record = SetRecord(load: row["load"], reps: row["reps"])
                if workoutID == lastWorkoutID, sessions.last?.machineID == machineID {
                    sessions[sessions.count - 1].sets.append(record)
                } else {
                    sessions.append(ExerciseSession(
                        machineID: machineID, gymID: row["gymID"], date: row["startedAt"], sets: [record], range: Self.plannedRange(row)))
                    lastWorkoutID = workoutID
                }
            }
            return sessions
        }
    }

    /// All gyms and machines, including removed ones, to name old sessions.
    public func everyGym() throws -> [Gym] {
        try writer.read { db in try Gym.fetchAll(db) }
    }

    public func everyMachine() throws -> [Machine] {
        try writer.read { db in try Machine.fetchAll(db) }
    }

    /// Every set of finished workouts as one flat list, oldest first. Much faster than whole workouts.
    public func loggedSets(since date: Date? = nil, until end: Date? = nil) throws -> [LoggedSet] {
        try writer.read { db in
            try LoggedSet.fetchAll(
                db,
                sql: """
                    SELECT workout.id AS workoutID, workout.startedAt AS date, setEntry.exerciseID, setEntry.load, setEntry.reps
                    FROM setEntry
                    JOIN workoutSlot ON workoutSlot.id = setEntry.workoutSlotID
                    JOIN workout ON workout.id = workoutSlot.workoutID
                    WHERE workout.finishedAt IS NOT NULL AND workout.startedAt >= ? AND workout.startedAt < ?
                    ORDER BY workout.startedAt, setEntry.completedAt
                    """,
                arguments: [date ?? .distantPast, end ?? .distantFuture])
        }
    }

    // MARK: - Goals

    /// One goal per exercise and machine. A new one takes the place of the old one.
    public func save(_ goal: Goal) throws {
        guard goal.reps > 0 else { throw TrainingStoreError.invalidRange }
        try writer.write { db in
            try Goal.filter(
                Column("exerciseID") == goal.exerciseID && Column("machineID") == goal.machineID
                    && Column("reachedAt") == nil && Column("id") != goal.id
            ).deleteAll(db)
            try goal.save(db)
        }
    }

    public func delete(_ goal: Goal) throws {
        _ = try writer.write { db in try goal.delete(db) }
    }

    /// Open goals first, then the reached ones, newest first.
    public func goals() throws -> [Goal] {
        try writer.read { db in
            let all = try Goal.order(Column("createdAt").desc).fetchAll(db)
            return all.filter { $0.reachedAt == nil } + all.filter { $0.reachedAt != nil }
        }
    }
}

public struct LoggedSet: Codable, Hashable, Sendable, FetchableRecord {
    public var workoutID: UUID
    public var date: Date
    public var exerciseID: String
    public var load: Weight
    public var reps: Int
}
