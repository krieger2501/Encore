import Foundation
import GRDB
import TrainingCore

/// Everything the app shows outside of the history: gyms, machines, the plan and the running workout.
public struct TrainingSetup: Equatable, Sendable {
    public struct Day: Equatable, Identifiable, Sendable {
        public var day: PlanDay
        public var slots: [PlanSlot]
        public var id: UUID { day.id }

        public init(day: PlanDay, slots: [PlanSlot]) {
            self.day = day
            self.slots = slots
        }
    }

    /// A plan with its days.
    public struct Plan: Equatable, Identifiable, Sendable {
        public var plan: TrainingPlan
        public var days: [Day]
        public var id: UUID { plan.id }

        /// Whether every training day has its weekday. Otherwise the days follow each other.
        public var hasFixedDays: Bool { days.contains { $0.day.weekdays != 0 } }
        public var hasExercises: Bool { days.contains { !$0.slots.isEmpty } }
        public var perWeek: Int { TrainingSetup.perWeek(days.map(\.day)) }

        /// - Parameter weekday: 0 is Monday.
        public func day(on weekday: Int) -> Day? { days.first { $0.day.isOn(weekday: weekday) } }

        /// Its own name, or what the days have in common: "Torso A, Limbs A, Torso B, Limbs B" is "Torso/Limbs".
        public var title: String? {
            if !plan.name.isEmpty { return plan.name }
            var stems: [String] = []
            for day in days where !day.day.isRest {
                let words = day.day.name.split(separator: " ")
                guard let last = words.last, Int(last) == nil else { return nil }
                let stem = (words.count > 1 && last.count == 1 ? words.dropLast() : words[...]).joined(separator: " ")
                if !stems.contains(stem) { stems.append(stem) }
            }
            return (1...3).contains(stems.count) ? stems.joined(separator: "/") : nil
        }
    }

    /// Visible gyms, oldest first.
    public var gyms: [Gym] = []
    /// Visible machines of all gyms, by name.
    public var machines: [Machine] = []
    /// What somebody said a gym does not have: exercises whose machines were all removed.
    public var absent: [UUID: Set<String>] = [:]
    /// The last set on each machine.
    var lastUses: [UUID: Date] = [:]
    /// All plans, the active one first, then the oldest.
    public var plans: [Plan] = []
    /// The workout that was started and not finished yet.
    public var activeWorkout: WorkoutLog?
    public var lastWorkout: Workout?
    /// The latest finished workouts from the plan, newest first. Enough for two rounds.
    public var recentWorkouts: [Workout] = []

    /// Goals for the body, newest first. The first one is current as long as it has no end.
    public var aims: [Aim] = []

    /// Newest first.
    public var timeOffs: [TimeOff] = []

    /// How often the plan asked for training, oldest first.
    public var targets: [PlanTarget] = []

    /// Exercises of the user, by name. The definitions are in `ExerciseCatalog`, too.
    public var ownExercises: [OwnExercise] = []
    /// One per exercise at most.
    public var notes: [String: ExerciseNote] = [:]

    public init() {}

    /// Everything that can be chosen: built-in exercises and own ones that are not hidden.
    public var exercises: [ExerciseDefinition] {
        ownExercises.filter { $0.archivedAt == nil }.map(\.definition) + ExerciseCatalog.all
    }

    /// The note to show in a workout. One that was just written waits for the next time.
    public func note(for exerciseID: String, in workout: Workout) -> ExerciseNote? {
        notes[exerciseID].flatMap { !$0.isOnce || $0.writtenAt < workout.startedAt ? $0 : nil }
    }

    public var aim: Aim? { aims.first.flatMap { $0.endedAt == nil ? $0 : nil } }

    /// The plan that is trained right now.
    public var plan: Plan? { plans.first { $0.plan.isActive } }
    /// The plan that takes over when the round or the week is over.
    public var nextPlan: Plan? { plans.first { $0.plan.plannedAt != nil } }
    /// The days of the active plan.
    public var days: [Day] { plan?.days ?? [] }

    /// Of any plan.
    public func day(_ id: UUID) -> Day? { plans.lazy.flatMap(\.days).first { $0.id == id } }

    public var hasFixedDays: Bool { plan?.hasFixedDays == true }

    /// - Parameter weekday: 0 is Monday.
    public func day(on weekday: Int) -> Day? { plan?.day(on: weekday) }

    public func machines(in gymID: UUID) -> [Machine] {
        machines.filter { $0.gymID == gymID }
    }

    /// The one that was used last comes first.
    public func machines(for exerciseID: String, in gymID: UUID) -> [Machine] {
        let all = machines.filter { $0.gymID == gymID && $0.exerciseID == exerciseID }
        guard all.count > 1 else { return all }
        return all.enumerated().sorted { first, second in
            let uses = (lastUses[first.element.id] ?? .distantPast, lastUses[second.element.id] ?? .distantPast)
            return uses.0 == uses.1 ? first.offset < second.offset : uses.0 > uses.1
        }.map(\.element)
    }

    /// Exercises of a day that still need a machine in this gym, each once and in training order.
    public func exercisesWithoutMachine(on day: Day, in gymID: UUID) -> [ExerciseDefinition] {
        var seen: Set<String> = []
        return day.slots.compactMap { slot in
            guard let exercise = ExerciseCatalog.definition(id: slot.exerciseID), exercise.needsMachine,
                machines(for: exercise.id, in: gymID).isEmpty, seen.insert(exercise.id).inserted
            else { return nil }
            return exercise
        }
    }

    static func fetch(_ db: Database) throws -> TrainingSetup {
        var setup = TrainingSetup()
        // First of all, because everything else may refer to them.
        setup.ownExercises = try OwnExercise.order(Column("name").collating(.localizedCaseInsensitiveCompare)).fetchAll(db)
        ExerciseCatalog.register(setup.ownExercises.map(\.definition))
        setup.notes = Dictionary(uniqueKeysWithValues: try ExerciseNote.fetchAll(db).map { ($0.exerciseID, $0) })
        setup.gyms = try Gym.filter(Column("archivedAt") == nil).order(Column("createdAt")).fetchAll(db)
        let gymIDs = Set(setup.gyms.map(\.id))
        setup.machines = try Machine.filter(Column("archivedAt") == nil)
            .order(Column("name").collating(.localizedCaseInsensitiveCompare)).fetchAll(db)
            .filter { gymIDs.contains($0.gymID) }
        let removed = Dictionary(grouping: try Machine.filter(Column("archivedAt") != nil).fetchAll(db), by: \.gymID)
        for (gymID, machines) in removed where gymIDs.contains(gymID) {
            setup.absent[gymID] = Set(machines.map(\.exerciseID)).subtracting(setup.machines(in: gymID).map(\.exerciseID))
        }
        let free = (ExerciseCatalog.all + setup.ownExercises.map(\.definition)).filter { !$0.needsMachine }
        for gym in setup.gyms {
            let missing = free.filter { !gym.equipment.has($0.equipment) }.map(\.id)
            if !missing.isEmpty { setup.absent[gym.id, default: []].formUnion(missing) }
        }
        let uses = try Row.fetchAll(
            db, sql: "SELECT machineID, MAX(completedAt) AS last FROM setEntry WHERE machineID IS NOT NULL GROUP BY machineID")
        setup.lastUses = Dictionary(uniqueKeysWithValues: uses.map { ($0["machineID"], $0["last"]) })
        let slots = Dictionary(grouping: try PlanSlot.order(Column("position")).fetchAll(db), by: \.planDayID)
        let days = Dictionary(grouping: try PlanDay.order(Column("position")).fetchAll(db), by: \.planID)
        setup.plans = try TrainingPlan.order(Column("isActive").desc, Column("createdAt"), Column("rowid")).fetchAll(db).map { plan in
            Plan(plan: plan, days: (days[plan.id] ?? []).map { Day(day: $0, slots: slots[$0.id] ?? []) })
        }
        setup.activeWorkout = try Workout.filter(Column("finishedAt") == nil)
            .order(Column("startedAt").desc).fetchOne(db).map { try WorkoutLog.fetch($0, db) }
        setup.lastWorkout = try Workout.filter(Column("finishedAt") != nil)
            .order(Column("finishedAt").desc).fetchOne(db)
        setup.recentWorkouts = try Workout
            .filter(Column("finishedAt") != nil && Column("planDayID") != nil && Column("importID") == nil)
            .order(Column("finishedAt").desc).limit(max(14, 2 * setup.days.count)).fetchAll(db)
        setup.timeOffs = try TimeOff.order(Column("startedAt").desc).fetchAll(db)
        setup.targets = try PlanTarget.order(Column("startedAt")).fetchAll(db)
        setup.aims = try Aim.order(Column("startedAt").desc).fetchAll(db)
        return setup
    }
}
