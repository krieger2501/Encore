import Foundation
import GRDB
import TrainingCore

/// Everything the app shows outside of the history: gyms, machines, the plan and the running workout.
public struct TrainingSetup: Equatable, Sendable {
    public struct Day: Equatable, Identifiable, Sendable {
        public var day: PlanDay
        public var slots: [PlanSlot]
        public var id: UUID { day.id }
    }

    /// Visible gyms, oldest first.
    public var gyms: [Gym] = []
    /// Visible machines of all gyms, by name.
    public var machines: [Machine] = []
    public var days: [Day] = []
    /// The workout that was started and not finished yet.
    public var activeWorkout: WorkoutLog?
    public var lastWorkout: Workout?
    /// The latest finished workouts from the plan, newest first. Enough for one round.
    public var recentWorkouts: [Workout] = []

    /// Goals for the body, newest first. The first one is current as long as it has no end.
    public var aims: [Aim] = []

    public init() {}

    public var aim: Aim? { aims.first.flatMap { $0.endedAt == nil ? $0 : nil } }

    public func machines(in gymID: UUID) -> [Machine] {
        machines.filter { $0.gymID == gymID }
    }

    public func machines(for exerciseID: String, in gymID: UUID) -> [Machine] {
        machines.filter { $0.gymID == gymID && $0.exerciseID == exerciseID }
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
        setup.gyms = try Gym.filter(Column("archivedAt") == nil).order(Column("createdAt")).fetchAll(db)
        let gymIDs = Set(setup.gyms.map(\.id))
        setup.machines = try Machine.filter(Column("archivedAt") == nil)
            .order(Column("name").collating(.localizedCaseInsensitiveCompare)).fetchAll(db)
            .filter { gymIDs.contains($0.gymID) }
        let slots = Dictionary(grouping: try PlanSlot.order(Column("position")).fetchAll(db), by: \.planDayID)
        setup.days = try PlanDay.order(Column("position")).fetchAll(db)
            .map { Day(day: $0, slots: slots[$0.id] ?? []) }
        setup.activeWorkout = try Workout.filter(Column("finishedAt") == nil)
            .order(Column("startedAt").desc).fetchOne(db).map { try WorkoutLog.fetch($0, db) }
        setup.lastWorkout = try Workout.filter(Column("finishedAt") != nil)
            .order(Column("finishedAt").desc).fetchOne(db)
        setup.recentWorkouts = try Workout
            .filter(Column("finishedAt") != nil && Column("planDayID") != nil && Column("importID") == nil)
            .order(Column("finishedAt").desc).limit(max(1, setup.days.count)).fetchAll(db)
        setup.aims = try Aim.order(Column("startedAt").desc).fetchAll(db)
        return setup
    }
}
