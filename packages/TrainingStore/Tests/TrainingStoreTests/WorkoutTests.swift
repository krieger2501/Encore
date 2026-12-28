import Foundation
import GRDB
import Testing
import TrainingCore

@testable import TrainingStore

struct WorkoutTests {
    private let store: TrainingStore
    private let gym = Gym(name: "North")
    private let machine: Machine

    init() throws {
        store = try .inMemory()
        machine = Machine(
            gymID: gym.id, exerciseID: "pec-deck", name: "Pec deck",
            lightest: .kilograms(5), heaviest: .kilograms(100), step: .kilograms(5))
        try store.setUp(plan: .torsoLimbs, gym: gym, machines: [machine])
    }

    private func start(at date: Date = .now) throws -> WorkoutLog {
        try store.startWorkout(on: store.setup().days[0].day, in: gym, at: date)
        return try #require(store.setup().activeWorkout)
    }

    private func slot(_ exerciseID: String) throws -> WorkoutSlot {
        try #require(store.setup().activeWorkout?.exercises.first { $0.slot.exerciseID == exerciseID }).slot
    }

    private func set(_ load: Double, _ reps: Int) -> SetRecord {
        SetRecord(load: .kilograms(load), reps: reps)
    }

    @Test func copiesThePlanAndPicksMachines() throws {
        let log = try start()
        #expect(log.exercises.count == 8)
        #expect(try slot("pec-deck").machineID == machine.id)
        #expect(try slot("chest-dip").machineID == nil)
        try store.usePlan(.fullBody)
        #expect(try store.setup().activeWorkout?.exercises.count == 8)
    }

    @Test func anExtraExerciseStaysOutOfThePlan() throws {
        let log = try start()
        let first = log.exercises[0].slot
        let added = try store.add("hammer-curl", machineID: nil, to: log.workout, after: first)
        var ids = try #require(store.setup().activeWorkout).exercises.map(\.slot.exerciseID)
        #expect(ids.count == 9 && ids[1] == "hammer-curl" && added.isExtra)
        #expect(try store.setup().days[0].slots.count == 8)
        try store.remove(added)
        ids = try #require(store.setup().activeWorkout).exercises.map(\.slot.exerciseID)
        #expect(ids.count == 8)
        // With a set it stays.
        try store.logSet(set(10, 8), in: first)
        try store.remove(first)
        #expect(try store.setup().activeWorkout?.exercises.count == 8)
    }

    @Test func anExtraExerciseNeverSplitsAPair() throws {
        var slot = try store.setup().days[0].slots[0]
        slot.pairsWithNext = true
        slot.restSeconds = 60
        try store.update(slot)
        let log = try start()
        #expect(log.exercises[0].slot.restSeconds == 60)
        try store.add("hammer-curl", machineID: nil, to: log.workout, after: log.exercises[0].slot)
        #expect(try store.setup().activeWorkout?.exercises[2].slot.exerciseID == "hammer-curl")
    }

    @Test func correctionsReachHistoryAndGoals() throws {
        let day = Date.now.addingTimeInterval(-86_400)
        try store.save(Goal(exerciseID: "pec-deck", machineID: machine.id, load: .kilograms(50), reps: 5, startStrength: 0, createdAt: day))
        let log = try start(at: day)
        try store.logSet(set(45, 8), in: slot("pec-deck"), at: day)
        try store.setEffort(.hard, of: slot("pec-deck"))
        #expect(try store.finish(log.workout).isEmpty)

        func exercise() throws -> WorkoutLog.Exercise {
            try #require(store.log(of: log.workout).exercises.first { $0.slot.exerciseID == "pec-deck" })
        }
        try store.add(set(50, 6), to: exercise())
        #expect(try store.history(of: "pec-deck", machineID: machine.id).first?.sets == [set(45, 8), set(50, 6)])
        #expect(try store.history(of: "pec-deck", machineID: machine.id).first?.effort == .hard)
        #expect(try store.goals().first?.reachedAt != nil)

        var entry = try #require(exercise().sets.last)
        entry.reps = 4
        try store.update(entry)
        #expect(try store.goals().first?.reachedAt == nil)
        try store.delete(entry)
        #expect(try exercise().sets.count == 1)
    }

    @Test func oneGoalForTheBodyAtATime() throws {
        #expect(try store.setup().aim == nil)
        let start = Date.now.addingTimeInterval(-86_400 * 90)
        try store.start(Aim(phase: .leaner, startedAt: start), at: start)
        #expect(try store.setup().aim?.cardioPerWeek == 2)
        var hold = Aim(phase: .hold, weeks: 4)
        try store.start(hold)
        #expect(try store.setup().aims.map(\.phase) == [.hold, .leaner])
        #expect(try store.setup().aims[1].endedAt != nil)
        hold.cardioPerWeek = 3
        try store.update(hold)
        #expect(try store.setup().aim?.cardioPerWeek == 3)
        // Another choice on the same day leaves nothing behind.
        try store.start(Aim(phase: .build))
        #expect(try store.setup().aims.map(\.phase) == [.build, .leaner])
        try store.start(nil)
        #expect(try store.setup().aim == nil && store.setup().aims.count == 1)
    }

    @Test func proteinBelongsToTheDay() throws {
        let yesterday = Date.now.addingTimeInterval(-86_400)
        try store.setProtein(4, on: yesterday)
        try store.setProtein(1)
        try store.setProtein(2)
        #expect(try store.protein(since: yesterday) == [ProteinDay.key(for: yesterday): 4, ProteinDay.key(for: .now): 2])
        #expect(try store.protein(since: .now).count == 1)
    }

    @Test func onlyOneWorkoutAtATime() throws {
        _ = try start()
        #expect(throws: TrainingStoreError.workoutIsRunning) { _ = try start() }
    }

    @Test func historyBelongsToTheMachine() throws {
        let first = try start(at: .now.addingTimeInterval(-86_400 * 3))
        try store.logSet(set(40, 10), in: slot("pec-deck"))
        try store.logSet(set(40, 9), in: slot("pec-deck"))
        #expect(try store.history(of: "pec-deck", machineID: machine.id).isEmpty)
        try store.finish(first.workout)

        let second = try start()
        try store.logSet(set(45, 8), in: slot("pec-deck"))
        try store.finish(second.workout)

        let history = try store.history(of: "pec-deck", machineID: machine.id)
        #expect(history.map(\.sets) == [[set(45, 8)], [set(40, 10), set(40, 9)]])
        #expect(try store.history(of: "pec-deck", machineID: nil).isEmpty)
        #expect(try store.history(of: "pec-deck", machineID: machine.id, limit: 1).count == 1)
        #expect(try store.setup().lastWorkout?.id == second.workout.id)
    }

    @Test func swappingKeepsFinishedSets() throws {
        let log = try start()
        let pecDeck = try slot("pec-deck")
        try store.logSet(set(40, 10), in: pecDeck)
        try store.swap(pecDeck, to: "low-to-high-cable-fly", machineID: nil)

        let exercises = try store.log(of: log.workout).exercises
        #expect(exercises.count == 9)
        #expect(exercises[3].sets.count == 1 && exercises[3].isDone)
        #expect(exercises[4].slot.exerciseID == "low-to-high-cable-fly")
        #expect(exercises[4].slot.sets == 1)
        #expect(exercises.map(\.slot.position) == Array(0..<9))
    }

    @Test func swappingAnUntouchedExerciseReplacesIt() throws {
        let log = try start()
        try store.swap(slot("pec-deck"), to: "chest-dip", machineID: nil)
        #expect(try store.log(of: log.workout).exercises.count == 8)
    }

    @Test func emptyWorkoutsLeaveNoTrace() throws {
        let log = try start()
        try store.finish(log.workout)
        #expect(try store.setup().activeWorkout == nil)
        #expect(try store.setup().lastWorkout == nil)
    }

    @Test func undoRemovesOneSet() throws {
        let log = try start()
        try store.logSet(set(40, 10), in: slot("pec-deck"))
        try store.delete(try #require(store.log(of: log.workout).lastSet))
        #expect(try store.log(of: log.workout).lastSet == nil)
    }

    @Test func setupIsAllOrNothing() throws {
        let store = try TrainingStore.inMemory()
        var broken = machine
        broken.step = .zero
        #expect(throws: TrainingStoreError.invalidLoads) {
            try store.setUp(plan: .torsoLimbs, gym: gym, machines: [broken])
        }
        #expect(try store.setup().days.isEmpty)
        #expect(try store.setup().gyms.isEmpty)
    }

    @Test func rememberWhetherTheDueDayStillComes() throws {
        try store.startWorkout(on: store.setup().days[1].day, in: gym, keepsDue: true)
        try store.logSet(set(40, 10), in: #require(store.setup().activeWorkout?.exercises.first?.slot))
        try store.finish(#require(store.setup().activeWorkout).workout)
        #expect(try store.setup().recentWorkouts.map(\.keepsDue) == [true])
    }

    @Test func aWeekdayBelongsToOneTrainingDay() throws {
        func weekdays() throws -> [[Int]] {
            try store.setup().days.map { day in (0..<7).filter(day.day.isOn) }
        }
        try store.useFixedDays(true)
        #expect(try weekdays() == [[0], [1], [], [3], [4], []])
        #expect(try store.setup().hasFixedDays)
        let first = try store.setup().days[0].day
        try store.assign(first, to: 3)
        #expect(try weekdays() == [[0, 3], [1], [], [], [4], []])
        try store.assign(nil, to: 0)
        #expect(try store.setup().day(on: 3)?.id == first.id)
        #expect(try store.setup().day(on: 0) == nil)
        try store.useFixedDays(false)
        #expect(try store.setup().hasFixedDays == false)
    }

    @Test func timeOffEndsByItselfOrByHand() throws {
        let start = Date(timeIntervalSince1970: 1_800_000_000)
        func day(_ days: Double) -> Date { start.addingTimeInterval(days * 86_400) }
        try store.start(TimeOff(startedAt: start, until: day(14)))
        let planned = try #require(store.setup().timeOffs.first)
        #expect(planned.contains(day(3)) && !planned.contains(day(14)))
        #expect(planned.days(from: day(-20), to: day(5)) == 5)
        #expect(planned.days(from: day(10), to: day(30)) == 4)

        try store.start(nil, at: day(5))
        #expect(try store.setup().timeOffs.first?.days(from: start, to: day(30)) == 5)
        // It is over, so coming back again changes nothing.
        try store.start(nil, at: day(8))
        #expect(try store.setup().timeOffs.first?.end == day(5))
        // Nobody knows until when, and it was only a tap by accident.
        try store.start(TimeOff(startedAt: day(20)), at: day(20))
        try store.start(nil, at: day(20).addingTimeInterval(60))
        #expect(try store.setup().timeOffs.count == 1)
    }

    /// Someone who installed the first version must keep the gym and get the usual equipment.
    @Test func updatesADatabaseOfTheFirstVersion() throws {
        let queue = try DatabaseQueue()
        try Schema.migrator.migrate(queue, upTo: "1-gyms-machines-plan")
        try queue.write { db in
            try db.execute(
                sql: "INSERT INTO gym (id, name, createdAt) VALUES (?, 'Old gym', ?)", arguments: [UUID(), Date.now])
        }
        try Schema.migrator.migrate(queue, upTo: "11-aims-protein")
        try Schema.migrator.migrate(queue)
        let gyms = try queue.read { db in try TrainingSetup.fetch(db).gyms }
        #expect(gyms.map(\.name) == ["Old gym"])
        #expect(gyms.first?.equipment == GymEquipment())
        // It is in use, so nobody asks whether it is right.
        #expect(gyms.first?.checkedAt == gyms.first?.createdAt)
    }
}
