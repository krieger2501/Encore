import Foundation
import GRDB
import TrainingCore

/// How many workouts a week the plan asks for from a moment on. A new row comes with every change, because a week is
/// measured by the plan of its own time.
public struct PlanTarget: Codable, Hashable, Sendable {
    public var startedAt: Date
    public var perWeek: Int

    public init(startedAt: Date, perWeek: Int) {
        self.startedAt = startedAt
        self.perWeek = perWeek
    }
}

extension PlanTarget: FetchableRecord, PersistableRecord {}

extension TrainingSetup {
    /// Training days that fit into seven days of the plan.
    public var plannedPerWeek: Int { Self.perWeek(days.map(\.day)) }

    static func perWeek(_ days: [PlanDay]) -> Int {
        if days.contains(where: { $0.weekdays != 0 }) {
            return max(1, (0..<7).count { weekday in days.contains { $0.isOn(weekday: weekday) } })
        }
        guard !days.isEmpty else { return 1 }
        return max(1, days.count { !$0.isRest } * 7 / days.count)
    }

    /// Weeks in a row with as many training days as planned.
    /// - Parameters:
    ///   - dates: When the finished workouts started, in any order.
    ///   - calendar: Its weeks have to start on Monday.
    public func streak(trainedOn dates: [Date], at now: Date = .now, calendar: Calendar) -> WeekStreak {
        func monday(_ date: Date) -> Date { calendar.dateInterval(of: .weekOfYear, for: date)?.start ?? date }
        func number(_ date: Date) -> Int { Int((monday(date).timeIntervalSinceReferenceDate / (7 * 86_400)).rounded()) }

        var mondays: [Int: Date] = [:]
        var trained: [Int: Int] = [:]
        // Two workouts on one day are still one day.
        for day in Set(dates.map(calendar.startOfDay)) {
            let week = number(day)
            mondays[week] = monday(day)
            trained[week, default: 0] += 1
        }
        let paused = timeOffs.reduce(into: Set<Int>()) { paused, timeOff in
            // The first day back is not part of it.
            let last = min(timeOff.end?.addingTimeInterval(-1) ?? now, now)
            if last >= timeOff.startedAt { paused.formUnion(number(timeOff.startedAt)...number(last)) }
        }
        let current = number(now)
        return WeekStreak(trained: trained, paused: paused, current: current) { week in
            let start = mondays[week] ?? calendar.date(byAdding: .day, value: 7 * (week - current), to: monday(now)) ?? now
            return target(inWeekFrom: start, calendar: calendar)
        }
    }

    /// Nobody knows the plan of the time before Encore, so one workout is enough there. If the plan changed during a
    /// week, the smaller number counts.
    func target(inWeekFrom start: Date, calendar: Calendar) -> Int {
        let end = calendar.date(byAdding: .day, value: 7, to: start) ?? start
        let known = targets.enumerated().compactMap { index, target -> Int? in
            let isOver = index + 1 < targets.count && targets[index + 1].startedAt <= start
            guard target.startedAt < end, !isOver else { return nil }
            guard index == 0, target.startedAt > start else { return target.perWeek }
            // The first plan came during the week, so only the days that were left count.
            let passed = calendar.dateComponents([.day], from: start, to: calendar.startOfDay(for: target.startedAt)).day ?? 0
            return target.perWeek * (7 - passed) / 7
        }
        return max(1, known.min() ?? 1)
    }
}

extension TrainingSetup {
    /// How often the plan at the start of a week asked for training, so that a change never counts for weeks before it.
    public func planned(inWeekFrom start: Date) -> Int {
        (targets.last { $0.startedAt <= start } ?? targets.first)?.perWeek ?? plannedPerWeek
    }
}

extension TrainingStore {
    /// Remembers how often the plan asks for training, if that changed. Trying out plans on one day leaves one row.
    public func notePlanTarget(at now: Date = .now, calendar: Calendar = .current) throws {
        try writer.write { db in
            let days = try Self.activePlan(db).map { try Self.days(of: $0.id).fetchAll(db) } ?? []
            guard !days.isEmpty else { return }
            let target = PlanTarget(startedAt: now, perWeek: TrainingSetup.perWeek(days))
            var known = try PlanTarget.order(Column("startedAt")).fetchAll(db)
            guard known.last?.perWeek != target.perWeek else { return }
            if let last = known.last, calendar.isDate(last.startedAt, inSameDayAs: now) {
                try last.delete(db)
                known.removeLast()
            }
            if known.last?.perWeek != target.perWeek { try target.insert(db) }
        }
    }

    public func save(_ target: PlanTarget) throws {
        try writer.write { db in try target.save(db) }
    }

    /// When every finished workout started. Without sets it was none.
    public func trainedDates() throws -> [Date] {
        try writer.read { db in
            try Date.fetchAll(
                db,
                sql: """
                    SELECT startedAt FROM workout WHERE finishedAt IS NOT NULL AND EXISTS (
                        SELECT 1 FROM workoutSlot JOIN setEntry ON setEntry.workoutSlotID = workoutSlot.id
                        WHERE workoutSlot.workoutID = workout.id)
                    ORDER BY startedAt
                    """)
        }
    }
}
