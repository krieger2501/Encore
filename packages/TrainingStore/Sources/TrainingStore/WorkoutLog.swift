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

    /// All slots in a new order. Pulled out of its pair an exercise is on its own, and nothing gets between two partners.
    /// - Parameter index: Where it goes, counted without the exercise itself.
    public func moving(_ id: Exercise.ID, to index: Int) -> [WorkoutSlot] {
        var slots = exercises.map(\.slot)
        guard let old = slots.firstIndex(where: { $0.id == id }) else { return slots }
        var groups: [UUID: Int] = [:]
        var number = 0
        for slot in slots {
            groups[slot.id] = number
            if !slot.pairsWithNext { number += 1 }
        }
        let moved = slots.remove(at: old)
        var index = min(max(0, index), slots.count)
        while index > 0, index < slots.count, let group = groups[slots[index].id], group == groups[slots[index - 1].id],
            group != groups[id] {
            index += 1
        }
        slots.insert(moved, at: index)
        for position in slots.indices {
            slots[position].position = position
            slots[position].pairsWithNext = position + 1 < slots.count && groups[slots[position].id] == groups[slots[position + 1].id]
        }
        return slots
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
    public var effort: Effort?
    /// The repetitions it was planned with. `nil` for a workout from another app.
    public var range: ClosedRange<Int>?
}

extension TrainingStore {
    /// Starts a workout with a copy of the plan day. Picks the machine that was used last, and another exercise for one the gym
    /// does not have.
    /// - Parameters:
    ///   - sets: Sets per plan slot for today only. Slots that are not listed are left out.
    ///   - keepsDue: Whether the day that was up still comes after this one.
    @discardableResult
    public func startWorkout(
        on day: PlanDay, in gym: Gym, sets: [PlanSlot.ID: Int]? = nil,
        keepsDue: Bool = false, at date: Date = .now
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
                    slot.pairsWithNext = slot.pairsWithNext && hasPartner
                    return slot
                }
            }
            guard !slots.isEmpty else { throw TrainingStoreError.nothingToTrain }
            let workout = Workout(
                id: UUID(), gymID: gym.id, planDayID: day.id, name: day.name, startedAt: date, finishedAt: nil, keepsDue: keepsDue)
            try workout.insert(db)
            let replacements = setup.replacements(in: planned, at: gym.id)
            for (position, slot) in slots.enumerated() {
                let exerciseID = replacements[slot.id] ?? slot.exerciseID
                try WorkoutSlot(
                    id: UUID(), workoutID: workout.id, position: position, exerciseID: exerciseID,
                    machineID: setup.machines(for: exerciseID, in: gym.id).first?.id,
                    sets: slot.sets, minReps: slot.minReps, maxReps: slot.maxReps, pairsWithNext: slot.pairsWithNext
                ).insert(db)
            }
            return workout
        }
    }

    /// Starts a workout without a plan. Exercises follow one by one.
    @discardableResult
    public func startFreeWorkout(named name: String, in gym: Gym, at date: Date = .now) throws -> Workout {
        try writer.write { db in
            guard try Workout.filter(Column("finishedAt") == nil).isEmpty(db) else {
                throw TrainingStoreError.workoutIsRunning
            }
            let workout = Workout(id: UUID(), gymID: gym.id, planDayID: nil, name: name, startedAt: date, finishedAt: nil)
            try workout.insert(db)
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
        try writer.write { db in
            try entry.delete(db)
            try reviewGoals(db)
        }
    }

    /// Corrects a set, also long after the workout.
    public func update(_ entry: SetEntry) throws {
        try writer.write { db in
            try entry.update(db)
            try reviewGoals(db)
        }
    }

    /// Adds a forgotten set to an exercise of a finished workout.
    public func add(_ record: SetRecord, to exercise: WorkoutLog.Exercise) throws {
        guard let last = exercise.sets.last else { return }
        var entry = last
        entry.id = UUID()
        (entry.load, entry.reps) = (record.load, record.reps)
        entry.completedAt = last.completedAt.addingTimeInterval(1)
        try writer.write { db in
            try entry.insert(db)
            try reviewGoals(db)
        }
    }

    /// Goals follow corrections in both directions.
    private func reviewGoals(_ db: Database) throws {
        for var goal in try Goal.fetchAll(db) {
            let reachedAt = try Date.fetchOne(
                db,
                sql: """
                    SELECT MIN(workout.finishedAt) FROM setEntry
                    JOIN workoutSlot ON workoutSlot.id = setEntry.workoutSlotID
                    JOIN workout ON workout.id = workoutSlot.workoutID
                    WHERE setEntry.exerciseID = ? AND setEntry.machineID IS ? AND setEntry.load >= ? AND setEntry.reps >= ?
                    AND workout.finishedAt >= ?
                    """,
                arguments: [goal.exerciseID, goal.machineID, goal.load, goal.reps, goal.createdAt])
            guard (reachedAt == nil) != (goal.reachedAt == nil) else { continue }
            goal.reachedAt = reachedAt
            try goal.update(db)
        }
    }

    public func setEffort(_ effort: Effort?, of slot: WorkoutSlot) throws {
        try writer.write { db in
            var slot = slot
            slot.effort = effort
            try slot.update(db, columns: ["effort"])
        }
    }

    /// Adds an exercise behind the given one, or at the end. Only for this workout.
    @discardableResult
    public func add(
        _ exerciseID: String, machineID: UUID?, sets: Int = 2, reps: ClosedRange<Int> = 8...12, to workout: Workout,
        after slot: WorkoutSlot? = nil
    ) throws -> WorkoutSlot {
        try writer.write { db in
            // Never between two exercises that are done in turns.
            let slots = try WorkoutSlot.filter(Column("workoutID") == workout.id).order(Column("position")).fetchAll(db)
            var index = slots.firstIndex { $0.id == slot?.id } ?? slots.count - 1
            while slots.indices.contains(index), slots[index].pairsWithNext, index + 1 < slots.count { index += 1 }
            let position = slots.isEmpty ? 0 : slots[index].position + 1
            try db.execute(
                sql: "UPDATE workoutSlot SET position = position + 1 WHERE workoutID = ? AND position >= ?",
                arguments: [workout.id, position])
            let new = WorkoutSlot(
                id: UUID(), workoutID: workout.id, position: position, exerciseID: exerciseID, machineID: machineID, sets: sets,
                minReps: reps.lowerBound, maxReps: reps.upperBound)
            try new.insert(db)
            return new
        }
    }

    /// Another number of sets, for today only. Never fewer than what is done already.
    public func setSets(_ count: Int, of slot: WorkoutSlot) throws {
        try writer.write { db in
            var slot = slot
            slot.sets = max(count, 1, try SetEntry.filter(Column("workoutSlotID") == slot.id).fetchCount(db))
            try slot.update(db, columns: ["sets"])
        }
    }

    /// Leaves an exercise out, for today only. With sets it ends there and they stay.
    public func drop(_ slot: WorkoutSlot) throws {
        try writer.write { db in
            let done = try SetEntry.filter(Column("workoutSlotID") == slot.id).fetchCount(db)
            var slot = slot
            if done > 0 {
                slot.sets = done
                try slot.update(db, columns: ["sets"])
                return
            }
            // The one before it is in turns with whatever follows, or on its own again.
            let previous = try WorkoutSlot.filter(Column("workoutID") == slot.workoutID && Column("position") < slot.position)
                .order(Column("position").desc).fetchOne(db)
            if var previous, previous.pairsWithNext, !slot.pairsWithNext {
                previous.pairsWithNext = false
                try previous.update(db, columns: ["pairsWithNext"])
            }
            try slot.delete(db)
        }
    }

    /// Moves an exercise, for today only. See `WorkoutLog.moving(_:to:)`.
    public func move(_ slot: WorkoutSlot, to index: Int, in log: WorkoutLog) throws {
        try writer.write { db in
            for slot in log.moving(slot.id, to: index) { try slot.update(db, columns: ["position", "pairsWithNext"]) }
        }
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
            // Notes for the next time have been seen now.
            let seen = Set(log.exercises.filter { !$0.sets.isEmpty }.map(\.slot.exerciseID))
            for note in try ExerciseNote.filter(Column("isOnce") == true).fetchAll(db)
            where seen.contains(note.exerciseID) && note.writtenAt < workout.startedAt {
                try note.delete(db)
            }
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
    /// - Parameter limit: How many of each level, so that weeks at one level do not hide the numbers of another.
    public func history(of exerciseID: String, machineID: UUID?, limit: Int = 8) throws -> [PastSession] {
        try writer.read { db in
            let rows = try Row.fetchAll(
                db,
                sql: """
                    SELECT workout.id AS workoutID, workout.startedAt, setEntry.load, setEntry.reps, workoutSlot.effort,
                        workoutSlot.minReps, workoutSlot.maxReps, workout.importID IS NOT NULL AS isImported
                    FROM setEntry
                    JOIN workoutSlot ON workoutSlot.id = setEntry.workoutSlotID
                    JOIN workout ON workout.id = workoutSlot.workoutID
                    WHERE setEntry.exerciseID = ? AND setEntry.machineID IS ? AND workout.finishedAt IS NOT NULL
                    ORDER BY workout.startedAt DESC, setEntry.completedAt
                    """,
                arguments: [exerciseID, machineID])
            var sessions: [PastSession] = []
            var known: [RepLevel?: Int] = [:]
            for row in rows {
                let workoutID: UUID = row["workoutID"]
                let record = SetRecord(load: row["load"], reps: row["reps"])
                if sessions.last?.workoutID == workoutID {
                    sessions[sessions.count - 1].sets.append(record)
                    sessions[sessions.count - 1].effort = row["effort"]
                    continue
                }
                let range = Self.plannedRange(row)
                let level = range.map(RepLevel.init(closestTo:))
                if known[level, default: 0] < limit {
                    known[level, default: 0] += 1
                    sessions.append(
                        PastSession(
                            workoutID: workoutID, date: row["startedAt"], sets: [record], effort: row["effort"],
                            range: range))
                }
            }
            return sessions
        }
    }
}
