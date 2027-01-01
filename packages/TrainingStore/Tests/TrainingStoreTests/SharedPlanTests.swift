import Foundation
import Testing
import TrainingCore

@testable import TrainingStore

struct SharedPlanTests {
    private let store: TrainingStore

    init() throws { store = try .inMemory() }

    @Test func comesBackTheSame() throws {
        try store.usePlan(.torsoLimbs)
        let own = OwnExercise(name: "Sled Push", equipment: .machine, direct: [.quads], indirect: [.calves], figure: "hack-squat")
        try store.save(own)
        let day = try #require(store.setup().days.first)
        var slot = PlanSlot(planDayID: day.id, exerciseID: own.id, sets: 3, reps: 6...9, pairsWithNext: false)
        try store.add(slot)
        try store.useFixedDays(true)

        let plan = try #require(try store.sharedPlan())
        let read = try SharedPlan(from: plan.data())
        #expect(read == plan)

        let friend = try TrainingStore.inMemory()
        try friend.usePlan(.fullBody)
        let id = try friend.add(read)
        #expect(try friend.sharedPlan(id) == plan)
        #expect(try friend.setup().ownExercises.map(\.name) == ["Sled Push"])
    }

    @Test func tellsNothingAboutThePerson() throws {
        let gym = Gym(name: "North")
        try store.setUp(plan: .torsoLimbs, gym: gym, machines: [])
        try store.save(ExerciseNote(exerciseID: "pec-deck", text: "Seat 4", isOnce: false))
        let text = try String(decoding: #require(try store.sharedPlan()).data(), as: UTF8.self)
        #expect(!text.contains("North") && !text.contains("Seat 4"))
    }

    @Test func keepsTheHistory() throws {
        let gym = Gym(name: "North")
        try store.setUp(plan: .torsoLimbs, gym: gym, machines: [])
        let day = try #require(store.setup().days.first).day
        let workout = try store.startWorkout(on: day, in: gym)
        let slot = try #require(store.setup().activeWorkout?.exercises.first).slot
        try store.logSet(SetRecord(load: .kilograms(20), reps: 8), in: slot)
        try store.finish(workout)
        let other = try TrainingStore.inMemory()
        try other.usePlan(.fullBody)
        try store.add(try #require(try other.sharedPlan()))
        #expect(try store.finishedWorkoutCount() == 1)
        // The own plan stays the active one.
        #expect(try store.setup().plans.map(\.days.count) == [PlanTemplate.torsoLimbs, .fullBody].map(\.days.count))
    }

    @Test func emptyPlanCannotBeShared() throws {
        #expect(try store.sharedPlan() == nil)
        try store.add(PlanDay(name: "Day 1"))
        #expect(try store.sharedPlan() == nil)
    }

    private func plan(_ change: (inout SharedPlan) -> Void) throws -> Data {
        var plan = SharedPlan(
            days: [
                .init(
                    name: "A", isRest: false, weekdays: 0,
                    slots: [.init(exerciseID: "pec-deck", sets: 2, minReps: 8, maxReps: 12, pairsWithNext: false)])
            ])
        change(&plan)
        return try plan.data()
    }

    @Test func refusesWhatMakesNoSense() throws {
        #expect(throws: Never.self) { try SharedPlan(from: plan { _ in }) }
        let broken: [(inout SharedPlan) -> Void] = [
            { $0.days = [] },
            { $0.days[0].isRest = true },
            { $0.days[0].weekdays = 128 },
            { $0.days[0].name = String(repeating: "A", count: 61) },
            { $0.days[0].slots[0].sets = 0 },
            { $0.days[0].slots[0].sets = 11 },
            { $0.days[0].slots[0].minReps = 13 },
            { $0.days[0].slots[0].exerciseID = "own-unknown" },
            { $0.days = Array(repeating: $0.days[0], count: 29) },
            { plan in
                plan.days[0].weekdays = 1
                plan.days.append(plan.days[0])
            },
            { plan in
                // Must not replace a built-in exercise.
                plan.exercises = [
                    .init(
                        id: "pec-deck", name: "Other", equipment: .machine, direct: [.chest], indirect: [], isTimed: false,
                        isOneSided: false, figure: "pec-deck")
                ]
            },
        ]
        for (index, change) in broken.enumerated() {
            let data = try plan(change)
            #expect(throws: TrainingStoreError.notAPlan, "\(index)") { try SharedPlan(from: data) }
        }
        #expect(throws: TrainingStoreError.notAPlan) { try SharedPlan(from: Data("{}".utf8)) }
        #expect(throws: TrainingStoreError.notAPlan) { try SharedPlan(from: Data(repeating: 32, count: 300_000)) }
    }

    @Test func ownExercisesCanStayHome() throws {
        func slot(_ id: String, pairs: Bool = false) -> SharedPlan.Slot {
            .init(exerciseID: id, sets: 2, minReps: 8, maxReps: 12, pairsWithNext: pairs)
        }
        let slots = [slot("pec-deck", pairs: true), slot("own-1"), slot("leg-press", pairs: true), slot("lying-leg-curl")]
        var plan = SharedPlan(days: [.init(name: "A", isRest: false, weekdays: 0, slots: slots)])
        let left = try #require(plan.withoutOwnExercises())
        #expect(left.days[0].slots == [slot("pec-deck"), slots[2], slots[3]] && left.exercises.isEmpty)
        plan.days[0].slots = [slot("own-1")]
        #expect(plan.withoutOwnExercises() == nil)
    }

    @Test func freeWorkoutBecomesADay() throws {
        let gym = Gym(name: "North")
        try store.setUp(plan: .torsoLimbs, gym: gym, machines: [])
        let count = try store.setup().days.count
        let workout = try store.startFreeWorkout(named: "Free", in: gym)
        let first = try store.add("chest-dip", machineID: nil, sets: 2, reps: 6...10, to: workout)
        _ = try store.add("push-up", machineID: nil, to: workout, after: first)
        for _ in 0..<3 { try store.logSet(SetRecord(load: .zero, reps: 8), in: first) }
        let log = try #require(store.setup().activeWorkout)
        try store.finish(workout)
        try store.addDay(named: "Short one", from: log)

        let days = try store.setup().days
        #expect(days.count == count + 1)
        let day = try #require(days.last)
        #expect(day.day.name == "Short one")
        // Only what was really done.
        #expect(day.slots.map(\.exerciseID) == ["chest-dip"])
        #expect(day.slots.first?.sets == 3)
        #expect(day.slots.first?.maxReps == 10)
    }

    @Test func listsEveryWorkoutWithItsSets() throws {
        let gym = Gym(name: "North")
        try store.setUp(plan: .torsoLimbs, gym: gym, machines: [])
        let day = try #require(store.setup().days.first).day
        for (daysAgo, sets) in [(3, 2), (1, 4)] {
            let start = Date.now.addingTimeInterval(TimeInterval(-86_400 * daysAgo))
            let workout = try store.startWorkout(on: day, in: gym, at: start)
            let slot = try #require(store.setup().activeWorkout?.exercises.first).slot
            for _ in 0..<sets { try store.logSet(SetRecord(load: .kilograms(20), reps: 8), in: slot, at: start) }
            try store.finish(workout, at: start.addingTimeInterval(3000))
        }
        // The running one is not history yet.
        try store.startWorkout(on: day, in: gym)
        #expect(try store.workoutList().map(\.setCount) == [4, 2])
    }
}
