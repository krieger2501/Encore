import Foundation
import GRDB
import TrainingCore

/// One session with an exercise, on whichever machine it was.
public struct ExerciseSession: Equatable, Sendable {
    public var machineID: UUID?
    public var gymID: UUID
    public var date: Date
    public var sets: [SetRecord]
}

extension TrainingStore {
    /// Finished workouts, newest first.
    public func finishedWorkouts(since date: Date? = nil, limit: Int = 200) throws -> [WorkoutLog] {
        try writer.read { db in
            var request = Workout.filter(Column("finishedAt") != nil)
            if let date { request = request.filter(Column("startedAt") >= date) }
            return try request.order(Column("startedAt").desc).limit(limit).fetchAll(db)
                .map { try WorkoutLog.fetch($0, db) }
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

    /// Every session with this exercise on all machines, oldest first.
    public func sessions(of exerciseID: String) throws -> [ExerciseSession] {
        try writer.read { db in
            let rows = try Row.fetchAll(
                db,
                sql: """
                    SELECT workout.id AS workoutID, workout.gymID, workout.startedAt,
                        setEntry.machineID, setEntry.load, setEntry.reps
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
                        machineID: machineID, gymID: row["gymID"], date: row["startedAt"], sets: [record]))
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
}
