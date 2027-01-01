import Foundation
import GRDB
import Testing
import TrainingCore

@testable import TrainingStore

struct StreakTests {
    private let store: TrainingStore
    private let gym = Gym(name: "North")
    private let calendar = {
        var calendar = Calendar(identifier: .iso8601)
        calendar.timeZone = TimeZone(identifier: "Europe/Berlin") ?? .gmt
        return calendar
    }()

    init() throws {
        store = try .inMemory()
        try store.setUp(plan: .torsoLimbs, gym: gym, machines: [])
    }

    /// Noon of a day in March 2026. The second is a Monday, and the clocks change on the 29th.
    private func march(_ day: Int) throws -> Date {
        try #require(calendar.date(from: DateComponents(year: 2026, month: 3, day: day, hour: 12)))
    }

    private func train(_ days: Int...) throws {
        for day in days {
            let date = try march(day)
            let planDay = try #require(try store.setup().days.first { !$0.day.isRest })
            try store.startWorkout(on: planDay.day, in: gym, at: date)
            let log = try #require(try store.setup().activeWorkout)
            try store.logSet(SetRecord(load: .kilograms(20), reps: 8), in: log.exercises[0].slot, at: date)
            try store.finish(log.workout, at: date)
        }
    }

    private func streak(on day: Int) throws -> WeekStreak {
        try store.setup().streak(trainedOn: store.trainedDates(), at: march(day), calendar: calendar)
    }

    @Test func countsDaysOfWeeksThatStartOnMonday() throws {
        try store.save(PlanTarget(startedAt: march(1), perWeek: 2))
        try train(2, 8, 9, 15, 23, 29, 30)
        #expect(try streak(on: 16).count == 2)
        // The week from the 16th was missed, and the change of the clocks moves no workout.
        #expect(try streak(on: 31).count == 1)
        #expect(try streak(on: 31).best == 2)
    }

    @Test func twoWorkoutsOnOneDayAreOneDay() throws {
        try store.save(PlanTarget(startedAt: march(1), perWeek: 2))
        try train(2, 2)
        #expect(try streak(on: 3).current?.trained == 1)
        #expect(try streak(on: 3).count == 0)
    }

    @Test func oneWorkoutIsEnoughBeforeThePlanWasKnown() throws {
        try train(2, 10)
        try store.save(PlanTarget(startedAt: march(16), perWeek: 4))
        let streak = try streak(on: 17)
        #expect(streak.count == 2)
        #expect(streak.weeks.map(\.target) == [1, 1, 4])
    }

    @Test func aWeekThatStartedEarlierNeedsLess() throws {
        // Friday: three of seven days are left.
        try store.save(PlanTarget(startedAt: march(6), perWeek: 5))
        #expect(try store.setup().target(inWeekFrom: calendar.startOfDay(for: march(2)), calendar: calendar) == 2)
        #expect(try store.setup().target(inWeekFrom: calendar.startOfDay(for: march(9)), calendar: calendar) == 5)
    }

    @Test func theSmallerPlanOfAWeekCounts() throws {
        try store.save(PlanTarget(startedAt: march(1), perWeek: 2))
        try store.save(PlanTarget(startedAt: march(11), perWeek: 4))
        let setup = try store.setup()
        let targets = try [2, 9, 16].map { try setup.target(inWeekFrom: calendar.startOfDay(for: march($0)), calendar: calendar) }
        #expect(targets == [2, 2, 4])
    }

    @Test func theFirstDayBackIsNotTimeOff() throws {
        try store.save(PlanTarget(startedAt: march(1), perWeek: 1))
        try train(3)
        try store.start(TimeOff(startedAt: march(9), until: calendar.startOfDay(for: march(16))))
        #expect(try streak(on: 16).count == 1)
        #expect(try streak(on: 16).weeks.map(\.state) == [.full, .paused, .running])
        #expect(try streak(on: 23).count == 0)
    }

    @Test func notesAPlanOnlyIfItChanged() throws {
        try store.notePlanTarget(at: march(2), calendar: calendar)
        try store.notePlanTarget(at: march(4), calendar: calendar)
        let usual = try store.setup().plannedPerWeek
        #expect(try store.setup().targets == [PlanTarget(startedAt: march(2), perWeek: usual)])

        // Tried for a moment and taken back on the same day.
        let other = try #require(PlanTemplate.all.first { TrainingStoreTargets.perWeek($0) != usual })
        try store.usePlan(other)
        try store.notePlanTarget(at: march(10), calendar: calendar)
        #expect(try store.setup().targets.count == 2)
        try store.usePlan(.torsoLimbs)
        try store.notePlanTarget(at: march(10), calendar: calendar)
        #expect(try store.setup().targets.map(\.perWeek) == [usual])
    }

    @Test func olderDatabasesGetTheTable() throws {
        let queue = try DatabaseQueue()
        try Schema.migrator.migrate(queue, upTo: "13-loads-own-exercises-notes")
        try Schema.migrator.migrate(queue)
        #expect(try queue.read { try TrainingSetup.fetch($0).targets }.isEmpty)
    }
}

private enum TrainingStoreTargets {
    static func perWeek(_ plan: PlanTemplate) -> Int { plan.days.count { !$0.slots.isEmpty } * 7 / plan.days.count }
}
