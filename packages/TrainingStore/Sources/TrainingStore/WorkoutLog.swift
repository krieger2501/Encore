import Foundation
import GRDB
import TrainingCore

/// A workout with everything done in it.
public struct WorkoutLog: Equatable, Identifiable, Sendable {
    public struct Exercise: Equatable, Identifiable, Sendable {
        public var slot: WorkoutSlot
        public var sets: [SetEntry]
        public var id: UUID { slot.id }

        public var isDone: Bool { sets.count >= slot.sets }
    }

    public var workout: Workout
    public var exercises: [Exercise]
    public var id: UUID { workout.id }

    public var lastSet: SetEntry? {
        exercises.flatMap(\.sets).max { $0.completedAt < $1.completedAt }
    }

    static func fetch(_ workout: Workout, _ db: Database) throws -> WorkoutLog {
        let slots = try WorkoutSlot.filter(Column("workoutID") == workout.id).order(Column("position")).fetchAll(db)
        let sets = try SetEntry.filter(slots.map(\.id).contains(Column("workoutSlotID")))
            .order(Column("completedAt")).fetchAll(db)
        let bySlot = Dictionary(grouping: sets, by: \.workoutSlotID)
        return WorkoutLog(workout: workout, exercises: slots.map { Exercise(slot: $0, sets: bySlot[$0.id] ?? []) })
    }
}

/// What was done at one machine on one day.
public struct PastSession: Equatable, Sendable {
    public var workoutID: UUID
    public var date: Date
    public var sets: [SetRecord]
}

extension TrainingStore {
    /// Starts a workout with a copy of the plan day. Picks the first matching machine of the gym.
    /// - Parameter sets: Sets per plan slot for today only. Slots that are not listed are left out.
    @discardableResult
    public func startWorkout(
        on day: PlanDay, in gym: Gym, sets: [PlanSlot.ID: Int]? = nil, at date: Date = .now
    ) throws -> Workout {
        try writer.write { db in
            guard try Workout.filter(Column("finishedAt") == nil).isEmpty(db) else {
                throw TrainingStoreError.workoutIsRunning
            }
            let setup = try TrainingSetup.fetch(db)
            var slots = setup.days.first { $0.id == day.id }?.slots ?? []
            if let sets {
                slots = slots.compactMap { slot in
                    guard let count = sets[slot.id], count > 0 else { return nil }
                    var slot = slot
                    slot.sets = count
                    return slot
                }
            }
            guard !slots.isEmpty else { throw TrainingStoreError.nothingToTrain }
            let workout = Workout(id: UUID(), gymID: gym.id, planDayID: day.id, name: day.name, startedAt: date, finishedAt: nil)
            try workout.insert(db)
            for (position, slot) in slots.enumerated() {
                try WorkoutSlot(
                    id: UUID(), workoutID: workout.id, position: position, exerciseID: slot.exerciseID,
                    machineID: setup.machines(for: slot.exerciseID, in: gym.id).first?.id,
                    sets: slot.sets, minReps: slot.minReps, maxReps: slot.maxReps
                ).insert(db)
            }
            return workout
        }
    }

    public func logSet(_ record: SetRecord, in slot: WorkoutSlot, at date: Date = .now) throws {
        try writer.write { db in
            try SetEntry(
                id: UUID(), workoutSlotID: slot.id, exerciseID: slot.exerciseID, machineID: slot.machineID,
                load: record.load, reps: record.reps, completedAt: date
            ).insert(db)
        }
    }

    public func delete(_ entry: SetEntry) throws {
        _ = try writer.write { db in try entry.delete(db) }
    }

    /// Changes exercise or machine for today. Finished sets stay where they were done,
    /// the open ones move to a new slot right behind.
    public func swap(_ slot: WorkoutSlot, to exerciseID: String, machineID: UUID?) throws {
        try writer.write { db in
            let done = try SetEntry.filter(Column("workoutSlotID") == slot.id).fetchCount(db)
            var target = slot
            target.exerciseID = exerciseID
            target.machineID = machineID
            guard done > 0 else {
                try target.update(db)
                return
            }
            var finished = slot
            finished.sets = done
            try finished.update(db)
            try db.execute(
                sql: "UPDATE workoutSlot SET position = position + 1 WHERE workoutID = ? AND position > ?",
                arguments: [slot.workoutID, slot.position])
            target.id = UUID()
            target.position = slot.position + 1
            target.sets = max(1, slot.sets - done)
            try target.insert(db)
        }
    }

    /// Ends the workout. One without a single set leaves no trace.
    public func finish(_ workout: Workout, at date: Date = .now) throws {
        try writer.write { db in
            let log = try WorkoutLog.fetch(workout, db)
            guard log.lastSet != nil else {
                try workout.delete(db)
                return
            }
            var workout = workout
            workout.finishedAt = date
            try workout.update(db)
        }
    }

    public func discard(_ workout: Workout) throws {
        _ = try writer.write { db in try workout.delete(db) }
    }

    public func log(of workout: Workout) throws -> WorkoutLog {
        try writer.read { db in try WorkoutLog.fetch(workout, db) }
    }

    /// Sessions of finished workouts, newest first. Without a machine, free weights of all gyms count.
    public func history(of exerciseID: String, machineID: UUID?, limit: Int = 8) throws -> [PastSession] {
        try writer.read { db in
            let rows = try Row.fetchAll(
                db,
                sql: """
                    SELECT workout.id AS workoutID, workout.startedAt, setEntry.load, setEntry.reps
                    FROM setEntry
                    JOIN workoutSlot ON workoutSlot.id = setEntry.workoutSlotID
                    JOIN workout ON workout.id = workoutSlot.workoutID
                    WHERE setEntry.exerciseID = ? AND setEntry.machineID IS ? AND workout.finishedAt IS NOT NULL
                    ORDER BY workout.startedAt DESC, setEntry.completedAt
                    """,
                arguments: [exerciseID, machineID])
            var sessions: [PastSession] = []
            for row in rows {
                let workoutID: UUID = row["workoutID"]
                let record = SetRecord(load: row["load"], reps: row["reps"])
                if sessions.last?.workoutID == workoutID {
                    sessions[sessions.count - 1].sets.append(record)
                } else if sessions.count < limit {
                    sessions.append(PastSession(workoutID: workoutID, date: row["startedAt"], sets: [record]))
                } else {
                    break
                }
            }
            return sessions
        }
    }
}
