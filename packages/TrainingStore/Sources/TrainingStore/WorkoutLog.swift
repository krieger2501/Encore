import Foundation
import GRDB
import TrainingCore

/// A workout with everything done in it.
public struct WorkoutLog: Hashable, Identifiable, Sendable {
    public struct Exercise: Hashable, Identifiable, Sendable {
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

    public var setCount: Int {
        exercises.reduce(0) { $0 + $1.sets.count }
    }

    /// Exercises done in turns with this one, itself included.
    public func group(of id: Exercise.ID) -> [Exercise] {
        guard let index = exercises.firstIndex(where: { $0.id == id }) else { return [] }
        var first = index
        while first > 0, exercises[first - 1].slot.pairsWithNext { first -= 1 }
        var last = index
        while last + 1 < exercises.count, exercises[last].slot.pairsWithNext { last += 1 }
        return Array(exercises[first...last])
    }

    public struct Turn: Equatable, Sendable {
        public var exercise: Exercise
        /// The round is over, so there is a rest first.
        public var isAfterRest: Bool
    }

    /// Whose turn it is after a set of this exercise. `nil` if it is done on its own or the whole group is finished.
    /// - Parameter extraSets: Counts sets of this exercise that are not saved yet.
    public func turn(after id: Exercise.ID, extraSets: Int = 0) -> Turn? {
        let group = group(of: id)
        func done(_ exercise: Exercise) -> Int { exercise.sets.count + (exercise.id == id ? extraSets : 0) }
        guard group.count > 1, let current = group.first(where: { $0.id == id }),
            let next = group.filter({ done($0) < $0.slot.sets }).min(by: { done($0) < done($1) })
        else { return nil }
        return Turn(exercise: next, isAfterRest: done(next) >= done(current))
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
    /// - Parameters:
    ///   - sets: Sets per plan slot for today only. Slots that are not listed are left out.
    ///   - pairs: Slots done in turns with the next chosen one, for today only. `nil` keeps the pairs of the plan.
    @discardableResult
    public func startWorkout(
        on day: PlanDay, in gym: Gym, sets: [PlanSlot.ID: Int]? = nil, pairs: Set<PlanSlot.ID>? = nil,
        at date: Date = .now
    ) throws -> Workout {
        try writer.write { db in
            guard try Workout.filter(Column("finishedAt") == nil).isEmpty(db) else {
                throw TrainingStoreError.workoutIsRunning
            }
            let setup = try TrainingSetup.fetch(db)
            let planned = setup.days.first { $0.id == day.id }?.slots ?? []
            var slots = planned
            if let sets {
                slots = planned.indices.compactMap { index in
                    var slot = planned[index]
                    guard let count = sets[slot.id], count > 0 else { return nil }
                    slot.sets = count
                    // Without its partner an exercise is on its own.
                    let hasPartner = index + 1 < planned.count && sets[planned[index + 1].id, default: 0] > 0
                    slot.pairsWithNext = pairs?.contains(slot.id) ?? (slot.pairsWithNext && hasPartner)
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
                    sets: slot.sets, minReps: slot.minReps, maxReps: slot.maxReps, pairsWithNext: slot.pairsWithNext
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
            // The new one takes its place in the pair, wherever the partner stands.
            let previous = try WorkoutSlot.filter(
                Column("workoutID") == slot.workoutID && Column("position") == slot.position - 1).fetchOne(db)
            finished.pairsWithNext = slot.pairsWithNext || previous?.pairsWithNext == true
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
    /// - Returns: Goals that were reached in it.
    @discardableResult
    public func finish(_ workout: Workout, at date: Date = .now) throws -> [Goal] {
        try writer.write { db in
            let log = try WorkoutLog.fetch(workout, db)
            guard log.lastSet != nil else {
                try workout.delete(db)
                return []
            }
            var workout = workout
            workout.finishedAt = date
            try workout.update(db)
            var reached: [Goal] = []
            for var goal in try Goal.filter(Column("reachedAt") == nil).fetchAll(db) {
                let sets = log.exercises.flatMap(\.sets)
                guard sets.contains(where: {
                    $0.exerciseID == goal.exerciseID && $0.machineID == goal.machineID && goal.isReached(by: $0.record)
                }) else { continue }
                goal.reachedAt = date
                try goal.update(db)
                reached.append(goal)
            }
            return reached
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
