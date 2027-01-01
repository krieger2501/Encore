import Foundation
import GRDB
import Testing
import TrainingCore

@testable import TrainingStore

/// Several plans, and the change from one to another.
struct PlansTests {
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

    /// Noon of a day in March 2026. The second is a Monday.
    private func march(_ day: Int) throws -> Date {
        try #require(calendar.date(from: DateComponents(year: 2026, month: 3, day: day, hour: 12)))
    }

    /// Trains a day of the active plan.
    private func train(_ index: Int, on day: Int) throws {
        let date = try march(day)
        try store.startWorkout(on: store.setup().days[index].day, in: gym, at: date)
        let log = try #require(try store.setup().activeWorkout)
        try store.logSet(SetRecord(load: .kilograms(20), reps: 8), in: log.exercises[0].slot, at: date)
        try store.finish(log.workout, at: date)
    }

    private func active() throws -> String? { try store.setup().plan?.title }
    private func due(_ day: Int) throws -> Int? { try store.setup().rhythm(at: march(day), calendar: calendar).today }
    private func changes(on day: Int) throws -> Bool { try store.changePlanIfDue(at: march(day), calendar: calendar) }

    @Test func anotherPlanWaitsAndTheOldOneIsKept() throws {
        var slot = try store.setup().days[0].slots[0]
        slot.sets = 5
        try store.update(slot)
        let id = try store.add(.fullBody)
        #expect(try active() == "Torso/Limbs")
        #expect(try store.setup().plans.map(\.title) == ["Torso/Limbs", "Full Body"])
        try store.activatePlan(id)
        #expect(try active() == "Full Body" && store.setup().days.count == PlanTemplate.fullBody.days.count)
        let old = try #require(store.setup().plans.last)
        #expect(old.days[0].slots[0].sets == 5)
    }

    @Test func aPlanWithoutExercisesMakesRoom() throws {
        let store = try TrainingStore.inMemory()
        try store.add(PlanDay(name: "Day 1"))
        #expect(try store.setup().plans.count == 1)
        try store.add(.fullBody)
        #expect(try store.setup().plans.map(\.title) == ["Full Body"])
    }

    @Test func changesStayInTheirPlan() throws {
        let id = try store.copy(#require(store.setup().plan).id, named: "Torso/Limbs")
        let copy = try #require(store.setup().plans.last)
        #expect(copy.title == "Torso/Limbs 2" && copy.id == id)
        #expect(copy.days.map(\.slots.count) == [8, 8, 0, 8, 8, 0])
        try store.useFixedDays(true, in: id)
        #expect(try store.setup().hasFixedDays == false && store.setup().plans[1].hasFixedDays)
        try store.add(PlanDay(planID: id, name: "Arms"))
        #expect(try store.setup().plans.map(\.days.count) == [6, 7])
        try store.delete(copy.days[0].slots[0])
        #expect(try store.setup().days[0].slots.count == 8)
        try store.rename(id, to: "Mine")
        #expect(try store.setup().plans[1].title == "Mine")
    }

    @Test func onlyAWaitingPlanCanBeDeleted() throws {
        let id = try store.add(.fullBody)
        try store.deletePlan(#require(store.setup().plan).id)
        #expect(try store.setup().plans.count == 2)
        try store.deletePlan(id)
        #expect(try store.setup().plans.map(\.title) == ["Torso/Limbs"])
    }

    @Test func namesComeFromTheDays() throws {
        func title(_ names: String...) -> String? {
            TrainingSetup.Plan(plan: TrainingPlan(name: ""), days: names.map { .init(day: PlanDay(name: $0), slots: []) }).title
        }
        #expect(title("Upper A", "Lower A", "Upper B", "Lower B") == "Upper/Lower")
        #expect(title("Push", "Pull", "Legs") == "Push/Pull/Legs")
        #expect(title("Day 1", "Day 2") == nil)
        #expect(title("A", "B", "C", "D") == nil)
        #expect(title() == nil && title("") == nil)
    }

    @Test func changesAfterTheRound() throws {
        let id = try store.add(.fullBody)
        try train(0, on: 2)
        try train(1, on: 3)
        try store.planChange(to: id, at: march(3))
        #expect(try store.setup().nextPlan?.id == id)
        try train(3, on: 5)
        #expect(try !changes(on: 6))
        try train(4, on: 6)
        // The rest day at the end still belongs to the old plan.
        #expect(try !changes(on: 6))
        #expect(try !changes(on: 7))
        #expect(try changes(on: 8))
        #expect(try active() == "Full Body" && store.setup().nextPlan == nil)
        #expect(try due(8) == 0)
        #expect(try !changes(on: 9))
    }

    @Test func aPlannedChangeWaitsForTheWorkoutThatRuns() throws {
        let id = try store.add(.fullBody)
        for (index, day) in [(0, 2), (1, 3), (3, 5)] { try train(index, on: day) }
        try store.startWorkout(on: store.setup().days[4].day, in: gym, at: march(6))
        // Asked for while the last day of the round runs, it follows right after it.
        try store.planChange(to: id, at: march(6))
        #expect(try !changes(on: 8))
        let log = try #require(store.setup().activeWorkout)
        try store.logSet(SetRecord(load: .kilograms(20), reps: 8), in: log.exercises[0].slot, at: march(6))
        try store.finish(log.workout, at: march(6).addingTimeInterval(3600))
        #expect(try changes(on: 8))
    }

    @Test func fixedDaysChangeOnMonday() throws {
        try store.useFixedDays(true)
        let id = try store.add(.fullBody)
        try store.planChange(to: id, at: march(4))
        #expect(try !changes(on: 8))
        // Opened on Wednesday, but the new plan began on Monday.
        #expect(try changes(on: 11))
        #expect(try store.setup().plan?.plan.startedAt == calendar.startOfDay(for: march(9)))
    }

    @Test func aChangeCanBeTakenBack() throws {
        let id = try store.add(.fullBody)
        try store.planChange(to: id, at: march(2))
        try store.planChange(to: nil)
        #expect(try store.setup().nextPlan == nil)
        #expect(try !changes(on: 30))
    }

    @Test func comingBackStartsAtTheFirstDay() throws {
        let old = try #require(store.setup().plan).id
        try train(0, on: 2)
        let id = try store.add(.fullBody)
        try store.activatePlan(id, at: march(3))
        #expect(try due(3) == 0)
        // Only looked at it: nothing was trained, so nothing is lost.
        try store.activatePlan(old, at: march(3))
        #expect(try due(3) == 1)
        try store.activatePlan(id, at: march(4))
        try train(0, on: 4)
        try store.activatePlan(old, at: march(5))
        #expect(try due(5) == 0)
    }

    @Test func aWeekCountsWithThePlanItBeganWith() throws {
        try store.save(PlanTarget(startedAt: march(1), perWeek: 2))
        try store.save(PlanTarget(startedAt: march(11), perWeek: 4))
        let setup = try store.setup()
        #expect(try [2, 9, 16].map { try setup.planned(inWeekFrom: march($0)) } == [2, 2, 4])
    }

    @Test func aWorkoutKnowsItsLevel() throws {
        try train(0, on: 2)
        let slot = try store.setup().days[0].slots[0]
        #expect(try store.history(of: slot.exerciseID, machineID: nil).first?.range == slot.minReps...slot.maxReps)
    }

    /// A month with one plan must not hide where the other one was.
    @Test func manyWorkoutsDoNotHideAnotherLevel() throws {
        var slot = try store.setup().days[0].slots[0]
        try train(0, on: 1)
        (slot.minReps, slot.maxReps) = (10, 15)
        try store.update(slot)
        for day in 2...6 { try train(0, on: day) }
        let history = try store.history(of: slot.exerciseID, machineID: nil, limit: 3)
        #expect(try history.map(\.date) == [6, 5, 4, 1].map(march))
        #expect(try store.sessions(of: slot.exerciseID).last?.range == 10...15)
    }

    /// Whoever updates finds the plan as the active one, and its rhythm goes on.
    @Test func thePlanOfAnOlderVersionIsActive() throws {
        let queue = try DatabaseQueue()
        try Schema.migrator.migrate(queue, upTo: "14-plan-targets")
        try queue.write { db in
            for (position, name) in ["Upper A", "Lower A"].enumerated() {
                try db.execute(
                    sql: "INSERT INTO planDay (id, position, name, isRest) VALUES (?, ?, ?, 0)", arguments: [UUID(), position, name])
            }
        }
        try Schema.migrator.migrate(queue)
        let setup = try queue.read { try TrainingSetup.fetch($0) }
        #expect(setup.plans.count == 1 && setup.plan?.title == "Upper/Lower" && setup.days.count == 2)
        #expect(setup.plan?.plan.startedAt == nil)
    }
}
