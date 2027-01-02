import Foundation
import GRDB
import TrainingCore

/// What happens to an exercise of another app.
public enum ExerciseChoice: Hashable, Sendable {
    case catalog(String)
    /// Stays in the history under its old name.
    case keepName
    case skip
}

/// Everything the user decided in the guided import.
public struct ImportRequest: Sendable {
    public var history: ImportedHistory
    /// One suggestion per workout, from `GymSuggester`.
    public var assignments: [GymSuggester.Assignment?]
    /// The gym for each group. Groups without one stay open and are settled at the machine later.
    public var gyms: [GymSuggester.Clue: UUID]
    /// Exercises that are missing here keep their name.
    public var choices: [ExerciseKey: ExerciseChoice]
    /// Becomes the active plan. The one from before is kept.
    public var plan: PlanTemplate?

    public init(
        history: ImportedHistory, assignments: [GymSuggester.Assignment?],
        gyms: [GymSuggester.Clue: UUID], choices: [ExerciseKey: ExerciseChoice], plan: PlanTemplate? = nil
    ) {
        self.history = history
        self.assignments = assignments
        self.gyms = gyms
        self.choices = choices
        self.plan = plan
    }
}

public struct ImportSummary: Equatable, Sendable {
    public var importID: UUID
    public var workouts: Int
    public var sets: Int
    /// Workouts that were imported before and left alone.
    public var duplicates: Int
    public var weights = 0
}

/// Old names are kept as identifiers with this prefix.
public enum ImportedExerciseID {
    private static let prefix = "imported:"

    public static func make(for key: ExerciseKey) -> String {
        prefix + key.name + (key.equipment.isEmpty ? "" : " · " + key.equipment)
    }

    /// The old name, or `nil` for exercises from the catalog.
    public static func name(of id: String) -> String? {
        id.hasPrefix(prefix) ? String(id.dropFirst(prefix.count)) : nil
    }
}

extension TrainingStore {
    /// Adds the history of another app in one step. Either everything is saved or nothing.
    public func importHistory(_ request: ImportRequest, calendar: Calendar = .current) throws -> ImportSummary {
        precondition(request.assignments.count == request.history.workouts.count)
        return try writer.write { db in
            var summary = ImportSummary(importID: UUID(), workouts: 0, sets: 0, duplicates: 0)
            let machines = try TrainingSetup.fetch(db).machines
            let known = Set(try Date.fetchAll(db, sql: "SELECT startedAt FROM workout WHERE importID IS NOT NULL"))
            let openGym = try Self.gymForOpenImports(db)

            for (workout, assignment) in zip(request.history.workouts, request.assignments) {
                guard let start = calendar.date(from: workout.start) else { continue }
                if known.contains(start) {
                    summary.duplicates += 1
                    continue
                }
                let gymID = assignment.flatMap { request.gyms[$0.clue] }
                let exercises = workout.exercises.compactMap { exercise -> (id: String, targetReps: Int?, records: [SetRecord])? in
                    let id: String
                    switch request.choices[exercise.key] ?? .keepName {
                    case .catalog(let chosen): id = chosen
                    case .keepName: id = ImportedExerciseID.make(for: exercise.key)
                    case .skip: return nil
                    }
                    let records = Self.records(of: exercise, as: id)
                    return records.isEmpty ? nil : (id, exercise.targetReps, records)
                }
                guard !exercises.isEmpty else { continue }

                let entry = Workout(
                    id: UUID(), gymID: gymID ?? openGym.id, planDayID: nil, name: Self.shortTitle(workout.title),
                    startedAt: start, finishedAt: start.addingTimeInterval(Double(workout.durationInMinutes ?? 60) * 60),
                    importID: summary.importID)
                try entry.insert(db)
                summary.workouts += 1

                var time = start
                for (position, exercise) in exercises.enumerated() {
                    let machineID = gymID.flatMap { gymID in
                        machines.first { $0.gymID == gymID && $0.exerciseID == exercise.id }?.id
                    }
                    let records = exercise.records
                    let target = exercise.targetReps ?? records.map(\.reps).max() ?? 1
                    let slot = WorkoutSlot(
                        id: UUID(), workoutID: entry.id, position: position, exerciseID: exercise.id,
                        machineID: machineID, sets: records.count, minReps: target, maxReps: target)
                    try slot.insert(db)
                    for record in records {
                        // The file has no time per set. One second each keeps the order.
                        time.addTimeInterval(1)
                        try SetEntry(
                            id: UUID(), workoutSlotID: slot.id, exerciseID: exercise.id, machineID: machineID,
                            load: record.load, reps: record.reps, completedAt: time
                        ).insert(db)
                        summary.sets += 1
                    }
                }
            }
            if let plan = request.plan { try Self.activate(Self.insert(plan, db), db) }
            var measured = Set(
                try Date.fetchAll(db, sql: "SELECT measuredAt FROM bodyWeight").map(calendar.startOfDay))
            // Newest first, because only the last value of a day counts.
            for imported in request.history.weights.reversed() {
                guard let date = calendar.date(from: imported.date),
                    measured.insert(calendar.startOfDay(for: date)).inserted
                else { continue }
                try BodyWeight(weight: imported.weight, measuredAt: date, importID: summary.importID).insert(db)
                summary.weights += 1
            }
            if summary.workouts > 0 || summary.weights > 0 {
                try db.execute(sql: "INSERT INTO dataImport (importID) VALUES (?)", arguments: [summary.importID])
            }
            return summary
        }
    }

    /// Takes back workouts and body weights. A plan stays, because it may have been changed since.
    public func undoImport(_ importID: UUID) throws {
        try writer.write { db in
            try db.execute(sql: "DELETE FROM workout WHERE importID = ?", arguments: [importID])
            try db.execute(sql: "DELETE FROM bodyWeight WHERE importID = ?", arguments: [importID])
            try db.execute(sql: "DELETE FROM dataImport WHERE importID = ?", arguments: [importID])
        }
    }

    /// The most recent import of which something is still there, with what an undo would remove.
    public func latestImport() throws -> ImportSummary? {
        try writer.read { db in
            for importID in try UUID.fetchAll(db, sql: "SELECT importID FROM dataImport ORDER BY position DESC") {
                let workouts = try Workout.filter(Column("importID") == importID).fetchCount(db)
                let weights = try BodyWeight.filter(Column("importID") == importID).fetchCount(db)
                if workouts + weights > 0 {
                    return ImportSummary(importID: importID, workouts: workouts, sets: 0, duplicates: 0, weights: weights)
                }
            }
            return nil
        }
    }

    /// The user confirmed that old sets of this exercise were done on this machine.
    public func assignOpenSets(of exerciseID: String, to machine: Machine) throws {
        try writer.write { db in
            try db.execute(
                sql: "UPDATE setEntry SET machineID = ? WHERE exerciseID = ? AND machineID IS NULL",
                arguments: [machine.id, exerciseID])
        }
    }

    /// Held exercises count seconds, all others repetitions. Sets of the other kind mean nothing there and are left out.
    private static func records(of exercise: ImportedExercise, as id: String) -> [SetRecord] {
        let isTimed = ExerciseCatalog.definition(id: id)?.isTimed == true
        return exercise.sets.compactMap { set -> SetRecord? in
            guard case .timed(let seconds) = set else { return isTimed ? nil : set.record }
            return isTimed ? SetRecord(load: .zero, reps: seconds) : nil
        }
    }

    /// Workouts need a gym. The ones that nobody assigned share a hidden one.
    private static func gymForOpenImports(_ db: Database) throws -> Gym {
        let name = "Import"
        if let gym = try Gym.filter(Column("name") == name && Column("archivedAt") != nil).fetchOne(db) { return gym }
        var gym = Gym(name: name)
        gym.archivedAt = .now
        try gym.insert(db)
        return gym
    }

    /// "Torso B · Tag 3 · Woche 9 · Plan" becomes "Torso B".
    private static func shortTitle(_ title: String) -> String {
        let first = title.split(separator: "·").first.map(String.init) ?? title
        return first.trimmingCharacters(in: .whitespaces)
    }
}

extension Calendar {
    fileprivate func date(from timestamp: LocalTimestamp) -> Date? {
        date(from: DateComponents(
            year: timestamp.year, month: timestamp.month, day: timestamp.day,
            hour: timestamp.hour, minute: timestamp.minute))
    }
}
