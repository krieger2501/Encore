import Foundation
import GRDB
import TrainingCore

/// A plan as a file for friends: days, exercises, sets and repetitions. It knows nothing about the person: no loads, no notes, no
/// gyms and no name.
public struct SharedPlan: Codable, Equatable, Sendable {
    public struct Day: Codable, Equatable, Sendable {
        public var name: String
        public var isRest: Bool
        /// One bit per weekday, like `PlanDay.weekdays`.
        public var weekdays: Int
        public var slots: [Slot]

        public init(name: String, isRest: Bool, weekdays: Int, slots: [Slot]) {
            self.name = name
            self.isRest = isRest
            self.weekdays = weekdays
            self.slots = slots
        }
    }

    public struct Slot: Codable, Equatable, Sendable {
        public var exerciseID: String
        public var sets: Int
        public var minReps: Int
        public var maxReps: Int
        public var pairsWithNext: Bool

        public init(exerciseID: String, sets: Int, minReps: Int, maxReps: Int, pairsWithNext: Bool) {
            self.exerciseID = exerciseID
            self.sets = sets
            self.minReps = minReps
            self.maxReps = maxReps
            self.pairsWithNext = pairsWithNext
        }
    }

    /// An exercise that only the sender has.
    public struct Exercise: Codable, Equatable, Sendable {
        public var id: String
        public var name: String
        public var equipment: Equipment
        public var direct: [Muscle]
        public var indirect: [Muscle]
        public var isTimed: Bool
        public var isOneSided: Bool
        public var figure: String
    }

    /// Tells the file apart from every other JSON.
    public private(set) var kind = Self.kind
    public private(set) var version = Self.version
    public var days: [Day]
    public var exercises: [Exercise]

    private static let kind = "encore-plan"
    private static let version = 1
    /// More than any plan needs. A larger file is something else.
    private static let largestFile = 200_000

    public init(days: [Day], exercises: [Exercise] = []) {
        self.days = days
        self.exercises = exercises
    }

    public func data() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return try encoder.encode(self)
    }

    /// Reads a file that came from somebody else. Nothing in it is trusted.
    public init(from data: Data) throws {
        guard data.count <= Self.largestFile, let plan = try? JSONDecoder().decode(Self.self, from: data), plan.isValid else {
            throw TrainingStoreError.notAPlan
        }
        self = plan
    }

    /// Only exercises from the catalog, for everybody who must not learn what this person added. `nil` if nothing is left.
    public func withoutOwnExercises() -> SharedPlan? {
        let days = days.map { day in
            var day = day
            day.slots = day.slots.indices.compactMap { index in
                var slot = day.slots[index]
                guard ExerciseCatalog.isBuiltIn(slot.exerciseID) else { return nil }
                // A pair needs both.
                let next = index + 1 < day.slots.count ? day.slots[index + 1] : nil
                slot.pairsWithNext = slot.pairsWithNext && next.map { ExerciseCatalog.isBuiltIn($0.exerciseID) } == true
                return slot
            }
            return day
        }
        return days.contains { !$0.slots.isEmpty } ? SharedPlan(days: days) : nil
    }

    /// Nothing that came from somebody else is trusted.
    public var isValid: Bool {
        guard kind == Self.kind, version == Self.version, (1...28).contains(days.count), days.contains(where: { !$0.isRest }),
            exercises.count <= 100, exercises.allSatisfy(\.isValid)
        else { return false }
        let own = Set(exercises.map(\.id))
        guard own.count == exercises.count else { return false }
        // Two days cannot share a weekday.
        var taken = 0
        for day in days {
            guard (0..<128).contains(day.weekdays), day.weekdays & taken == 0, day.name.count <= Self.longestName,
                day.slots.count <= 30, !day.isRest || day.slots.isEmpty && day.weekdays == 0,
                day.slots.allSatisfy({ $0.isValid && (ExerciseCatalog.isBuiltIn($0.exerciseID) || own.contains($0.exerciseID)) })
            else { return false }
            taken |= day.weekdays
        }
        return true
    }

    fileprivate static let longestName = 60
}

extension SharedPlan.Slot {
    fileprivate var isValid: Bool {
        (1...10).contains(sets) && minReps >= 1 && minReps <= maxReps && maxReps <= 600
    }
}

extension SharedPlan.Exercise {
    fileprivate var isValid: Bool {
        id.hasPrefix("own-") && id.count <= 60 && !name.trimmingCharacters(in: .whitespaces).isEmpty
            && name.count <= SharedPlan.longestName && !direct.isEmpty && ExerciseCatalog.isBuiltIn(figure)
    }

    fileprivate init(_ exercise: OwnExercise) {
        self.init(
            id: exercise.id, name: exercise.name, equipment: exercise.equipment, direct: exercise.direct, indirect: exercise.indirect,
            isTimed: exercise.isTimed, isOneSided: exercise.isOneSided, figure: exercise.figure)
    }

    public var own: OwnExercise {
        OwnExercise(
            id: id, name: name, equipment: equipment, direct: direct, indirect: indirect, isTimed: isTimed, isOneSided: isOneSided,
            figure: figure)
    }
}

extension TrainingStore {
    /// A plan ready to be sent, the active one if nothing else is said. `nil` without an exercise.
    public func sharedPlan(_ planID: TrainingPlan.ID? = nil) throws -> SharedPlan? {
        let setup = try setup()
        guard let plan = planID == nil ? setup.plan : setup.plans.first(where: { $0.id == planID }), plan.hasExercises else { return nil }
        let days = plan.days.map { day in
            SharedPlan.Day(
                name: day.day.name, isRest: day.day.isRest, weekdays: day.day.weekdays,
                slots: day.slots.map {
                    .init(
                        exerciseID: $0.exerciseID, sets: $0.sets, minReps: $0.minReps, maxReps: $0.maxReps,
                        pairsWithNext: $0.pairsWithNext)
                })
        }
        let used = Set(days.flatMap(\.slots).map(\.exerciseID))
        return SharedPlan(days: days, exercises: setup.ownExercises.filter { used.contains($0.id) }.map(SharedPlan.Exercise.init))
    }

    /// Adds a plan from somebody else. The own plans, the history and the gyms stay.
    @discardableResult
    public func add(_ plan: SharedPlan, named name: String = "", at date: Date = .now) throws -> TrainingPlan.ID {
        try writer.write { db in
            for exercise in plan.exercises {
                if var known = try OwnExercise.fetchOne(db, key: exercise.id) {
                    // It is there already, maybe hidden. What it trains stays as the user knows it.
                    known.archivedAt = nil
                    try known.update(db)
                } else {
                    try exercise.own.insert(db)
                }
            }
            let planID = try Self.insertPlan(named: name, db)
            for (position, shared) in plan.days.enumerated() {
                var day = PlanDay(planID: planID, position: position, name: shared.name, isRest: shared.isRest)
                day.weekdays = shared.weekdays
                try day.insert(db)
                for (position, slot) in shared.slots.enumerated() {
                    try PlanSlot(
                        planDayID: day.id, position: position, exerciseID: slot.exerciseID, sets: slot.sets,
                        reps: slot.minReps...slot.maxReps, pairsWithNext: slot.pairsWithNext
                    ).insert(db)
                }
            }
            try Self.activateIfFirst(planID, at: date, db)
            return planID
        }
    }

    /// Makes a day of the plan out of a workout that was done without one.
    @discardableResult
    public func addDay(named name: String, from log: WorkoutLog) throws -> PlanDay {
        let done = log.exercises.filter { !$0.sets.isEmpty }
        guard !done.isEmpty else { throw TrainingStoreError.nothingToTrain }
        return try writer.write { db in
            let planID = try Self.activePlan(db)?.id ?? Self.insertPlan(named: "", isActive: true, db)
            let last = try Self.days(of: planID).select(max(Column("position")), as: Int.self).fetchOne(db)
            let day = PlanDay(planID: planID, position: last.map { $0 + 1 } ?? 0, name: name)
            try day.insert(db)
            for (position, exercise) in done.enumerated() {
                let slot = exercise.slot
                try PlanSlot(
                    planDayID: day.id, position: position, exerciseID: exercise.sets[0].exerciseID, sets: min(10, exercise.sets.count),
                    reps: slot.minReps...slot.maxReps
                ).insert(db)
            }
            return day
        }
    }
}
