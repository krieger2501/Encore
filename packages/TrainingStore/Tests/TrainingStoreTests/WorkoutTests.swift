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
        #expect(ids.count == 9 && ids[1] == "hammer-curl")
        #expect(try store.setup().days[0].slots.count == 8)
        try store.drop(added)
        ids = try #require(store.setup().activeWorkout).exercises.map(\.slot.exerciseID)
        #expect(ids.count == 8)
        // With a set it stays and is finished.
        try store.logSet(set(10, 8), in: first)
        try store.drop(first)
        let left = try #require(store.setup().activeWorkout)
        #expect(left.exercises.count == 8 && left.exercises[0].isDone)
        #expect(try store.setup().days[0].slots[0].sets == 2)
    }

    @Test func anExtraExerciseNeverSplitsAPair() throws {
        var slot = try store.setup().days[0].slots[0]
        slot.pairsWithNext = true
        try store.update(slot)
        let log = try start()
        try store.add("hammer-curl", machineID: nil, to: log.workout, after: log.exercises[0].slot)
        #expect(try store.setup().activeWorkout?.exercises[2].slot.exerciseID == "hammer-curl")
    }

    @Test func setsChangeForToday() throws {
        let log = try start()
        let first = log.exercises[0].slot
        try store.setSets(4, of: first)
        #expect(try store.setup().activeWorkout?.exercises[0].slot.sets == 4)
        try store.logSet(set(10, 8), in: first)
        try store.logSet(set(10, 8), in: first)
        // What is done stays done.
        try store.setSets(1, of: first)
        let exercise = try #require(store.setup().activeWorkout?.exercises[0])
        #expect(exercise.slot.sets == 2 && exercise.isDone)
        #expect(try store.setup().days[0].slots[0].sets == 2)
    }

    @Test func movingKeepsOrLoosensAPair() throws {
        var planned = try store.setup().days[0].slots[1]
        planned.pairsWithNext = true
        try store.update(planned)
        let log = try start()
        let ids = log.exercises.map(\.id)
        func order(_ slots: [WorkoutSlot]) -> [Int] { slots.compactMap { slot in ids.firstIndex(of: slot.id) } }
        func pairs(_ slots: [WorkoutSlot]) -> [Int] { slots.indices.filter { slots[$0].pairsWithNext } }

        // Pulled apart: each one is on its own.
        let apart = log.moving(ids[2], to: 5)
        #expect(order(apart) == [0, 1, 3, 4, 5, 2, 6, 7])
        #expect(pairs(apart).isEmpty)
        // Turned around they are still a pair.
        let around = log.moving(ids[2], to: 1)
        #expect(order(around) == [0, 2, 1, 3, 4, 5, 6, 7])
        #expect(pairs(around) == [1])
        // Something else lands behind the pair, not in it.
        let behind = log.moving(ids[0], to: 1)
        #expect(order(behind) == [1, 2, 0, 3, 4, 5, 6, 7])
        #expect(pairs(behind) == [0])
        #expect(order(log.moving(ids[7], to: 2)) == [0, 1, 2, 7, 3, 4, 5, 6])
        #expect(order(log.moving(ids[0], to: 99)) == [1, 2, 3, 4, 5, 6, 7, 0])

        try store.move(log.exercises[2].slot, to: 5, in: log)
        let moved = try #require(store.setup().activeWorkout)
        #expect(order(moved.exercises.map(\.slot)) == [0, 1, 3, 4, 5, 2, 6, 7])
        #expect(moved.group(of: ids[1]).count == 1)
        #expect(try store.setup().days[0].slots[1].pairsWithNext)
    }

    @Test func droppingAPartnerLoosensThePair() throws {
        var planned = try store.setup().days[0].slots[1]
        planned.pairsWithNext = true
        try store.update(planned)
        let log = try start()
        try store.drop(log.exercises[2].slot)
        let left = try #require(store.setup().activeWorkout)
        #expect(left.exercises.count == 7 && left.group(of: log.exercises[1].id).count == 1)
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

        try store.endTimeOff(at: day(5))
        #expect(try store.setup().timeOffs.first?.days(from: start, to: day(30)) == 5)
        // It is over, so coming back again changes nothing.
        try store.endTimeOff(at: day(8))
        #expect(try store.setup().timeOffs.first?.end == day(5))
        // Nobody knows until when, and it was only a tap by accident.
        try store.start(TimeOff(startedAt: day(20)))
        try store.endTimeOff(at: day(20).addingTimeInterval(60))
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

/// Plates of a stack, plate-loaded machines, own exercises, notes and workouts without a plan.
struct FreedomTests {
    private let store: TrainingStore
    private let gym = Gym(name: "North")

    init() throws {
        store = try .inMemory()
        try store.setUp(plan: .torsoLimbs, gym: gym, machines: [])
    }

    private func machine(_ exerciseID: String = "pec-deck") -> Machine {
        Machine(
            gymID: gym.id, exerciseID: exerciseID, name: "Tower", lightest: .kilograms(5), heaviest: .kilograms(100),
            step: .kilograms(5), addOn: .kilograms(2.5))
    }

    @Test func keepsUnevenPlates() throws {
        var machine = machine()
        let plates = [50, 60, 70, 85, 100].map(WeightUnit.pounds.weight)
        machine.createdAt = Date(timeIntervalSinceReferenceDate: 0)
        machine.use(stack: plates)
        (machine.unit, machine.usesPlates, machine.sides) = (.pounds, true, 1)
        machine.emptyWeight = .kilograms(12)
        try store.save(machine)
        let saved = try #require(store.setup().machines.first)
        #expect(saved == machine)
        #expect(saved.stack.loads == plates)
        #expect(saved.ladder.loads.contains(WeightUnit.pounds.exact(plates[1] + .kilograms(2.5))))
        #expect((saved.lightest, saved.heaviest) == (plates[0], plates[4]))

        machine.unit = .kilograms
        machine.use(stack: [5, 10, 15].map(Weight.kilograms))
        #expect(machine.loads == nil && machine.step == .kilograms(5) && machine.heaviest == .kilograms(15))
        machine.loads = [.kilograms(10), .kilograms(5)]
        #expect(throws: TrainingStoreError.invalidLoads) { try store.save(machine) }
    }

    @Test func newExercisesJoinTheirStation() throws {
        var tower = machine("triceps-pushdown")
        tower.setup = "Pulley up"
        try store.save(tower)
        var gone = machine("cable-fly")
        gone.archivedAt = .now
        try store.save(gone)
        try store.completeStations()
        try store.completeStations()
        let machines = try store.setup().machines
        #expect(machines.count(where: { $0.exerciseID == "cable-curl" }) == 1)
        #expect(machines.first { $0.exerciseID == "cable-curl" }?.setup == "")
        #expect(machines.first { $0.exerciseID == "cable-curl" }?.name == "Tower")
        #expect(!machines.contains { $0.exerciseID == "cable-fly" })
        #expect(!machines.contains { $0.exerciseID == "leg-press" })
    }

    @Test func newExercisesJoinEveryTower() throws {
        for name in ["Tower", "Tower 2"] {
            var tower = machine("triceps-pushdown")
            tower.name = name
            try store.save(tower)
        }
        try store.completeStations()
        try store.completeStations()
        let curls = try store.setup().machines.filter { $0.exerciseID == "cable-curl" }
        #expect(curls.map(\.name) == ["Tower", "Tower 2"])
    }

    @Test func ownExercisesAreKnownEverywhere() throws {
        let own = OwnExercise(name: "Zercher Squat", equipment: .barbell, direct: [.quads, .glutes], indirect: [.abs], figure: "front-squat")
        try store.save(own)
        #expect(ExerciseCatalog.definition(id: own.id)?.name == "Zercher Squat")
        #expect(try store.setup().exercises.first?.id == own.id)
        try store.archive(own)
        #expect(try !store.setup().exercises.contains { $0.id == own.id })
        #expect(ExerciseCatalog.definition(id: own.id) != nil)
        #expect(throws: TrainingStoreError.incompleteExercise) {
            try store.save(OwnExercise(name: "", equipment: .barbell, direct: [.quads], indirect: [], figure: "plank"))
        }
    }

    @Test func freeWorkoutsGrowOneByOne() throws {
        let workout = try store.startFreeWorkout(named: "Free", in: gym)
        #expect(try store.setup().activeWorkout?.exercises.isEmpty == true)
        let first = try store.add("barbell-squat", machineID: nil, to: workout)
        try store.add("plank", machineID: nil, to: workout)
        try store.logSet(SetRecord(load: .kilograms(60), reps: 8), in: first)
        #expect(try store.setup().activeWorkout?.exercises.map(\.slot.exerciseID) == ["barbell-squat", "plank"])
        try store.finish(workout)
        // It does not count as a day of the plan.
        #expect(try store.setup().recentWorkouts.isEmpty)
        #expect(try store.setup().lastWorkout?.id == workout.id)
    }

    @Test func notesForNextTimeShowOnce() throws {
        let start = Date.now
        func train(at date: Date) throws -> Workout {
            let workout = try store.startFreeWorkout(named: "Free", in: gym, at: date)
            let slot = try store.add("barbell-squat", machineID: nil, to: workout)
            try store.logSet(SetRecord(load: .kilograms(60), reps: 8), in: slot, at: date)
            return workout
        }
        let first = try train(at: start)
        try store.save(ExerciseNote(exerciseID: "barbell-squat", text: "Heels down", isOnce: true, writtenAt: start.addingTimeInterval(60)))
        try store.save(ExerciseNote(exerciseID: "plank", text: "Breathe", isOnce: false, writtenAt: start.addingTimeInterval(60)))
        #expect(try store.setup().note(for: "barbell-squat", in: first) == nil)
        #expect(try store.setup().note(for: "plank", in: first)?.text == "Breathe")
        try store.finish(first, at: start.addingTimeInterval(120))
        #expect(try store.setup().notes.count == 2)

        let second = try train(at: start.addingTimeInterval(3600))
        #expect(try store.setup().note(for: "barbell-squat", in: second)?.text == "Heels down")
        try store.finish(second, at: start.addingTimeInterval(3700))
        #expect(try store.setup().notes.keys.sorted() == ["plank"])
        try store.save(ExerciseNote(exerciseID: "plank", text: "", isOnce: false))
        #expect(try store.setup().notes.isEmpty)
    }

    @Test func machinesFromBeforeKeepTheirSteps() throws {
        let queue = try DatabaseQueue()
        try Schema.migrator.migrate(queue, upTo: "12-days-time-off-checks")
        let gymID = UUID()
        try queue.write { db in
            try db.execute(sql: "INSERT INTO gym (id, name, createdAt) VALUES (?, 'Old gym', ?)", arguments: [gymID, Date.now])
            try db.execute(
                sql: """
                    INSERT INTO machine (id, gymID, exerciseID, name, lightest, heaviest, step, setup, createdAt)
                    VALUES (?, ?, 'pec-deck', 'Old', 5000, 100000, 5000, '', ?)
                    """, arguments: [UUID(), gymID, Date.now])
        }
        try Schema.migrator.migrate(queue)
        let machine = try #require(try queue.read { db in try TrainingSetup.fetch(db).machines.first })
        #expect(machine.unit == .kilograms && !machine.usesPlates && machine.sides == 2 && machine.loads == nil)
        #expect(machine.ladder.loads.count == 20)
    }
}
