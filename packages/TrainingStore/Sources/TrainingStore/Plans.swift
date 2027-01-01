import Foundation
import GRDB
import TrainingCore

// Several plans, one of them active.
extension TrainingStore {
    // MARK: - Adding

    /// Makes a ready-made plan the active one. The plan from before is kept with everything that was changed in it.
    public func usePlan(_ template: PlanTemplate, at date: Date = .now) throws {
        try writer.write { db in try Self.activate(Self.insert(template, db), at: date, db) }
    }

    /// Adds a ready-made plan. It waits, unless there was nothing to train before.
    /// - Parameter machines: What the gym does not have for it.
    @discardableResult
    public func add(_ template: PlanTemplate, machines: [Machine] = [], at date: Date = .now) throws -> TrainingPlan.ID {
        try writer.write { db in
            for machine in machines { try machine.save(db) }
            let id = try Self.insert(template, db)
            try Self.activateIfFirst(id, at: date, db)
            return id
        }
    }

    /// Adds a plan with one empty training day.
    @discardableResult
    public func addPlan(named name: String, firstDay: String) throws -> TrainingPlan.ID {
        try writer.write { db in
            let id = try Self.insertPlan(named: name, db)
            try PlanDay(planID: id, name: firstDay).insert(db)
            try Self.activateIfFirst(id, at: .now, db)
            return id
        }
    }

    /// Adds the same plan once more, to change it without losing the first one.
    @discardableResult
    public func copy(_ planID: TrainingPlan.ID, named name: String) throws -> TrainingPlan.ID {
        try writer.write { db in
            let id = try Self.insertPlan(named: name, db)
            for var day in try Self.days(of: planID).order(Column("position")).fetchAll(db) {
                let slots = try PlanSlot.filter(Column("planDayID") == day.id).fetchAll(db)
                (day.id, day.planID) = (UUID(), id)
                try day.insert(db)
                for var slot in slots {
                    (slot.id, slot.planDayID) = (UUID(), day.id)
                    try slot.insert(db)
                }
            }
            return id
        }
    }

    // MARK: - Changing

    public func rename(_ planID: TrainingPlan.ID, to name: String) throws {
        try writer.write { db in
            guard var plan = try TrainingPlan.fetchOne(db, key: planID) else { return }
            plan.name = name
            try plan.update(db)
        }
    }

    /// Deletes a plan that waits. Somebody always trains by the active one, so that one stays.
    public func deletePlan(_ planID: TrainingPlan.ID) throws {
        _ = try writer.write { db in try TrainingPlan.filter(Column("id") == planID && Column("isActive") == false).deleteAll(db) }
    }

    // MARK: - Switching

    /// Trains by another plan from now on.
    public func activatePlan(_ planID: TrainingPlan.ID, at date: Date = .now) throws {
        try writer.write { db in try Self.activate(planID, at: date, db) }
    }

    /// Trains by another plan when the round or the week of the active one is over. `nil` takes that back.
    public func planChange(to planID: TrainingPlan.ID?, at date: Date = .now) throws {
        try writer.write { db in
            for var plan in try TrainingPlan.fetchAll(db) where plan.plannedAt != nil || plan.id == planID {
                plan.plannedAt = plan.id == planID && !plan.isActive ? date : nil
                try plan.update(db)
            }
        }
    }

    /// Does a planned change once its time has come.
    /// - Returns: Whether another plan is active now.
    @discardableResult
    public func changePlanIfDue(at now: Date = .now, calendar: Calendar = .current) throws -> Bool {
        // Asked all the time, and almost never there.
        guard try writer.read({ try !TrainingPlan.filter(Column("plannedAt") != nil).isEmpty($0) }) else { return false }
        return try writer.write { db in
            let setup = try TrainingSetup.fetch(db)
            guard let next = setup.nextPlan, let start = setup.startOfNextPlan(at: now, calendar: calendar) else { return false }
            try Self.activate(next.id, at: start, db)
            return true
        }
    }

    // MARK: - Steps of a change

    static func activePlan(_ db: Database) throws -> TrainingPlan? {
        try TrainingPlan.filter(Column("isActive") == true).fetchOne(db)
    }

    static func days(of planID: TrainingPlan.ID) -> QueryInterfaceRequest<PlanDay> { PlanDay.filter(Column("planID") == planID) }

    /// Two plans with the same name could not be told apart, so the second one gets a number.
    static func insertPlan(named name: String, isActive: Bool = false, _ db: Database) throws -> TrainingPlan.ID {
        let taken = Set(try TrainingSetup.fetch(db).plans.compactMap(\.title))
        var plan = TrainingPlan(name: name)
        var number = 2
        while !name.isEmpty, taken.contains(plan.name) {
            plan.name = "\(name) \(number)"
            number += 1
        }
        plan.isActive = isActive
        try plan.insert(db)
        return plan.id
    }

    static func insert(_ template: PlanTemplate, _ db: Database) throws -> TrainingPlan.ID {
        let id = try insertPlan(named: template.name, db)
        for (position, templateDay) in template.days.enumerated() {
            let day = PlanDay(planID: id, position: position, name: templateDay.name, isRest: templateDay.slots.isEmpty)
            try day.insert(db)
            for (position, slot) in templateDay.slots.enumerated() {
                try PlanSlot(
                    planDayID: day.id, position: position, exerciseID: slot.exerciseID,
                    sets: slot.sets, reps: slot.reps, pairsWithNext: slot.pairsWithNext
                ).insert(db)
            }
        }
        return id
    }

    /// Without exercises there is nothing to finish and nothing to keep.
    static func activateIfFirst(_ planID: TrainingPlan.ID, at date: Date, _ db: Database) throws {
        guard let active = try activePlan(db), try hasExercises(active.id, db) else { return try activate(planID, at: date, db) }
    }

    static func activate(_ planID: TrainingPlan.ID, at date: Date = .now, _ db: Database) throws {
        guard var plan = try TrainingPlan.fetchOne(db, key: planID), !plan.isActive else { return }
        let isFirst = try activePlan(db) == nil
        for var other in try TrainingPlan.fetchAll(db) where other.id != planID && (other.isActive || other.plannedAt != nil) {
            if other.isActive, try !hasExercises(other.id, db) {
                try other.delete(db)
                continue
            }
            if other.isActive { other.leftAt = date }
            (other.isActive, other.plannedAt) = (false, nil)
            try other.update(db)
        }
        // Whoever comes back without having trained since goes on where they were. Everybody else starts at the first day.
        let hasTrained = try plan.leftAt.map {
            try !Workout.filter(Column("startedAt") >= $0 && Column("planDayID") != nil && Column("finishedAt") != nil).isEmpty(db)
        } ?? true
        if hasTrained { plan.startedAt = isFirst ? nil : date }
        (plan.isActive, plan.plannedAt) = (true, nil)
        try plan.update(db)
    }

    private static func hasExercises(_ planID: TrainingPlan.ID, _ db: Database) throws -> Bool {
        try !PlanSlot.filter(days(of: planID).select(Column("id")).contains(Column("planDayID"))).isEmpty(db)
    }
}

extension TrainingSetup {
    /// Where somebody is in the active plan, if its days follow each other.
    /// - Parameter calendar: Decides when a day is over.
    public func rhythm(at now: Date = .now, calendar: Calendar = .current) -> Rhythm {
        let today = calendar.startOfDay(for: now)
        return Rhythm(
            isRest: days.map(\.day.isRest),
            trained: recentWorkouts.reversed().compactMap { workout in
                // An earlier time with this plan is over.
                guard workout.finishedAt ?? .distantFuture <= now, workout.startedAt >= plan?.plan.startedAt ?? .distantPast,
                    let day = days.firstIndex(where: { $0.id == workout.planDayID })
                else { return nil }
                let daysAgo = calendar.dateComponents([.day], from: calendar.startOfDay(for: workout.startedAt), to: today).day ?? 0
                return .init(day: day, daysAgo: daysAgo, keepsDue: workout.keepsDue)
            })
    }

    /// The Monday after a point in time.
    public static func nextMonday(after date: Date, calendar: Calendar = .current) -> Date {
        let weekday = (calendar.component(.weekday, from: date) + 5) % 7
        let today = calendar.startOfDay(for: date)
        return calendar.date(byAdding: .day, value: 7 - weekday, to: today) ?? today
    }

    /// When the planned plan begins, if it is time. A workout that runs is finished first.
    func startOfNextPlan(at now: Date, calendar: Calendar) -> Date? {
        guard let plannedAt = nextPlan?.plan.plannedAt, activeWorkout == nil else { return nil }
        guard plan?.hasExercises == true else { return now }
        if hasFixedDays {
            let monday = Self.nextMonday(after: plannedAt, calendar: calendar)
            return monday <= now ? monday : nil
        }
        return rhythm(at: now, calendar: calendar).round > rhythm(at: plannedAt, calendar: calendar).round ? now : nil
    }
}
