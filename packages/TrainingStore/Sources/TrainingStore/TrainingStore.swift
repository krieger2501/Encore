import Foundation
import GRDB
import TrainingCore

/// The only way to read and change saved data. Everything stays in one SQLite file on the device.
public final class TrainingStore: Sendable {
    let writer: any DatabaseWriter

    private init(_ writer: any DatabaseWriter) throws {
        self.writer = writer
        try Schema.migrator.migrate(writer)
    }

    public static func open(at url: URL) throws -> TrainingStore {
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        return try TrainingStore(DatabasePool(path: url.path))
    }

    /// For previews and tests. Nothing is kept.
    public static func inMemory() throws -> TrainingStore {
        try TrainingStore(DatabaseQueue())
    }

    // MARK: - Reading

    public func setup() throws -> TrainingSetup {
        try writer.read(TrainingSetup.fetch)
    }

    /// Delivers the current state and then every change.
    public func setupUpdates() -> some AsyncSequence<TrainingSetup, any Error> {
        ValueObservation.tracking(TrainingSetup.fetch).removeDuplicates().values(in: writer)
    }

    // MARK: - Gyms and machines

    public func save(_ gym: Gym) throws {
        guard gym.equipment.isValid else { throw TrainingStoreError.invalidLoads }
        try writer.write { db in try gym.save(db) }
    }

    /// Hides the gym. Its machines stay in the database, because sets will refer to them.
    public func archive(_ gym: Gym) throws {
        var gym = gym
        gym.archivedAt = .now
        try save(gym)
    }

    public func save(_ machine: Machine) throws {
        guard machine.hasValidLoads else { throw TrainingStoreError.invalidLoads }
        try writer.write { db in try machine.save(db) }
    }

    public func archive(_ machine: Machine) throws {
        var machine = machine
        machine.archivedAt = .now
        try writer.write { [machine] db in try machine.save(db) }
    }

    /// Removes a device: one machine per exercise that is done at it.
    public func archive(_ machines: [Machine]) throws {
        try writer.write { db in
            for var machine in machines {
                machine.archivedAt = .now
                try machine.save(db)
            }
        }
    }

    /// Brings back the device of a station that was removed last, with its weights and its history.
    /// - Returns: `false` if there never was one.
    public func restoreDevice(at station: Station, in gymID: UUID) throws -> Bool {
        try writer.write { db in
            let removed = try Machine.filter(Column("gymID") == gymID && Column("archivedAt") != nil)
                .order(Column("archivedAt").desc).fetchAll(db).filter { station.exerciseIDs.contains($0.exerciseID) }
            guard let last = removed.first else { return false }
            var seen: Set<String> = []
            for var machine in removed where machine.name == last.name && seen.insert(machine.exerciseID).inserted {
                machine.archivedAt = nil
                try machine.save(db)
            }
            return true
        }
    }

    /// Says whether a gym has a Smith machine. The weight of its bar stays as it is.
    public func setSmithMachine(isHere: Bool, in gymID: UUID) throws {
        try writer.write { db in
            let ids = ExerciseCatalog.onSmithMachine.map(\.id)
            try Machine.filter(Column("gymID") == gymID && ids.contains(Column("exerciseID"))).deleteAll(db)
            guard !isHere else { return }
            for machine in Machine.missingSmithMachine(in: gymID) { try machine.insert(db) }
        }
    }

    /// Exercises at one station share the machine. After an update there can be new ones, so they get a copy of it,
    /// and with two cable towers one of each.
    /// Machines that somebody removed stay away.
    public func completeStations() throws {
        try writer.write { db in
            let machines = try Machine.fetchAll(db)
            for station in Station.all where station.exerciseIDs.count > 1 {
                for (_, own) in Dictionary(grouping: machines.filter { station.exerciseIDs.contains($0.exerciseID) }, by: \.gymID) {
                    let devices = Dictionary(grouping: own.filter { $0.archivedAt == nil }, by: \.name).values.compactMap(\.first)
                    for exerciseID in station.exerciseIDs where !own.contains(where: { $0.exerciseID == exerciseID }) {
                        for var copy in devices {
                            (copy.id, copy.exerciseID, copy.setup) = (UUID(), exerciseID, "")
                            try copy.insert(db)
                        }
                    }
                }
            }
        }
    }

    // MARK: - Own exercises and notes

    public func save(_ exercise: OwnExercise) throws {
        guard !exercise.name.isEmpty, !exercise.direct.isEmpty else { throw TrainingStoreError.incompleteExercise }
        try writer.write { db in try exercise.save(db) }
        ExerciseCatalog.register([exercise.definition])
    }

    /// Hides it. Sets of the past keep it.
    public func archive(_ exercise: OwnExercise) throws {
        var exercise = exercise
        exercise.archivedAt = .now
        try save(exercise)
    }

    /// An empty text removes the note.
    public func save(_ note: ExerciseNote) throws {
        try writer.write { db in
            if note.text.isEmpty { try note.delete(db) } else { try note.save(db) }
        }
    }

    /// Saves everything from the setup guide at once, or nothing.
    public func setUp(plan: PlanTemplate?, gym: Gym, machines: [Machine]) throws {
        guard gym.equipment.isValid, machines.allSatisfy(\.hasValidLoads) else { throw TrainingStoreError.invalidLoads }
        try writer.write { db in
            if let plan { try Self.replacePlan(with: plan, db) }
            try gym.save(db)
            for machine in machines { try machine.save(db) }
        }
    }

    // MARK: - Plan

    /// Replaces the whole plan.
    public func usePlan(_ template: PlanTemplate) throws {
        try writer.write { db in try Self.replacePlan(with: template, db) }
    }

    static func replacePlan(with template: PlanTemplate, _ db: Database) throws {
        try PlanDay.deleteAll(db)
        for (position, templateDay) in template.days.enumerated() {
            let day = PlanDay(position: position, name: templateDay.name, isRest: templateDay.slots.isEmpty)
            try day.insert(db)
            for (position, slot) in templateDay.slots.enumerated() {
                try PlanSlot(
                    planDayID: day.id, position: position, exerciseID: slot.exerciseID,
                    sets: slot.sets, reps: slot.reps, pairsWithNext: slot.pairsWithNext
                ).insert(db)
            }
        }
    }

    /// Adds a day at the end of the rhythm.
    public func add(_ day: PlanDay) throws {
        try writer.write { db in
            var day = day
            day.position = try PlanDay.nextPosition(in: PlanDay.all(), db)
            try day.insert(db)
        }
    }

    public func update(_ day: PlanDay) throws {
        try writer.write { db in try day.update(db) }
    }

    public func delete(_ day: PlanDay) throws {
        _ = try writer.write { db in try day.delete(db) }
    }

    /// Gives a weekday to a training day, or frees it.
    /// - Parameter weekday: 0 is Monday.
    public func assign(_ day: PlanDay?, to weekday: Int) throws {
        try writer.write { db in
            for var other in try PlanDay.fetchAll(db) where other.isOn(weekday: weekday) != (other.id == day?.id) {
                other.weekdays ^= 1 << weekday
                try other.update(db)
            }
        }
    }

    /// Switches between days that follow each other and days with a weekday.
    public func useFixedDays(_ isOn: Bool) throws {
        try writer.write { db in
            let days = try PlanDay.order(Column("position")).fetchAll(db)
            let spread = WeekPlan.spread(days.count { !$0.isRest })
            var weekdays = spread.makeIterator()
            for var day in days {
                day.weekdays = isOn && !day.isRest ? weekdays.next().map { 1 << $0 } ?? 0 : 0
                try day.update(db)
            }
        }
    }

    // MARK: - Time off

    public func start(_ timeOff: TimeOff) throws {
        try writer.write { db in try timeOff.insert(db) }
    }

    /// Ends the time off that is running. Without one nothing happens.
    public func endTimeOff(at date: Date = .now, calendar: Calendar = .current) throws {
        try writer.write { db in
            for var old in try TimeOff.filter(Column("endedAt") == nil).fetchAll(db) where old.contains(date) {
                if calendar.isDate(old.startedAt, inSameDayAs: date) {
                    // Changed their mind right away.
                    try old.delete(db)
                } else {
                    old.endedAt = date
                    try old.update(db)
                }
            }
        }
    }

    /// Adds an exercise at the end of its day.
    public func add(_ slot: PlanSlot) throws {
        try writer.write { db in
            var slot = slot
            slot.position = try PlanSlot.nextPosition(in: PlanSlot.filter(Column("planDayID") == slot.planDayID), db)
            try slot.insert(db)
        }
    }

    public func update(_ slot: PlanSlot) throws {
        guard slot.sets > 0, slot.minReps > 0, slot.minReps <= slot.maxReps else {
            throw TrainingStoreError.invalidRange
        }
        try writer.write { db in try slot.update(db) }
    }

    public func delete(_ slot: PlanSlot) throws {
        _ = try writer.write { db in try slot.delete(db) }
    }

    /// Saves a new order. Pass all days.
    public func reorder(_ days: [PlanDay]) throws {
        try writer.write { db in
            for (position, var day) in days.enumerated() {
                day.position = position
                try day.update(db)
            }
        }
    }

    /// Saves a new order. Pass all exercises of one day.
    public func reorder(_ slots: [PlanSlot]) throws {
        try writer.write { db in
            for (position, var slot) in slots.enumerated() {
                slot.position = position
                try slot.update(db)
            }
        }
    }
}

public enum TrainingStoreError: Error {
    case invalidLoads
    case invalidRange
    case workoutIsRunning
    case nothingToTrain
    /// It has no name, or nobody knows what it trains.
    case incompleteExercise
    /// Not from Encore, damaged, or from a newer version.
    case notABackup
    /// The file is not a plan, or it comes from a newer version.
    case notAPlan
}

extension TableRecord {
    fileprivate static func nextPosition(in request: QueryInterfaceRequest<Self>, _ db: Database) throws -> Int {
        let last = try request.select(max(Column("position")), as: Int.self).fetchOne(db)
        return last.map { $0 + 1 } ?? 0
    }
}
