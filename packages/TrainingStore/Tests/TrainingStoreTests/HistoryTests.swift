import Foundation
import Testing
import TrainingCore

@testable import TrainingStore

struct HistoryImportTests {
    private let store: TrainingStore
    private let gym = Gym(name: "North")
    private let machine: Machine
    private let press = ExerciseKey(name: "Brustpresse", equipment: "Maschine")
    private let odd = ExerciseKey(name: "Odd exercise", equipment: "Maschine")

    init() throws {
        store = try .inMemory()
        machine = Machine(
            gymID: gym.id, exerciseID: "chest-press-machine", name: "Chest press",
            lightest: .kilograms(5), heaviest: .kilograms(100), step: .kilograms(5))
        try store.setUp(plan: .torsoLimbs, gym: gym, machines: [machine])
    }

    private func workout(_ day: Int, _ load: Double) -> ImportedWorkout {
        func exercise(_ key: ExerciseKey, _ sets: [ImportedSet]) -> ImportedExercise {
            ImportedExercise(key: key, targetReps: 6, superset: nil, dropSets: 0, sets: sets)
        }
        return ImportedWorkout(
            title: "Torso B · Day 3 · Sample", start: .init(year: 2026, month: 3, day: day, hour: 18, minute: 0),
            durationInMinutes: 60,
            exercises: [
                exercise(press, [
                    .lifted(SetRecord(load: .kilograms(load), reps: 8)),
                    .lifted(SetRecord(load: .kilograms(load), reps: 7)),
                ]),
                exercise(odd, [.lifted(SetRecord(load: .kilograms(10), reps: 10)), .timed(seconds: 60)]),
            ])
    }

    /// The first workout has a gym, the second does not.
    private func request(odd choice: ExerciseChoice = .keepName) -> ImportRequest {
        ImportRequest(
            history: ImportedHistory(workouts: [workout(1, 40), workout(3, 45)]),
            assignments: [.init(clue: .twoKilogramSteps, confidence: .directClue), nil],
            gyms: [.twoKilogramSteps: gym.id],
            choices: [press: .catalog("chest-press-machine"), odd: choice])
    }

    @Test func assignsKnownGymsToTheirMachines() throws {
        let summary = try store.importHistory(request())
        #expect(summary.workouts == 2 && summary.sets == 6 && summary.duplicates == 0)
        let known = try store.history(of: "chest-press-machine", machineID: machine.id)
        #expect(known.map(\.sets) == [[.init(load: .kilograms(40), reps: 8), .init(load: .kilograms(40), reps: 7)]])
        #expect(try store.history(of: "chest-press-machine", machineID: nil).count == 1)
        #expect(try store.setup().gyms.map(\.name) == ["North"])
        #expect(try store.setup().lastWorkout?.name == "Torso B")
    }

    @Test func openSetsMoveToTheConfirmedMachine() throws {
        _ = try store.importHistory(request())
        try store.assignOpenSets(of: "chest-press-machine", to: machine)
        #expect(try store.history(of: "chest-press-machine", machineID: machine.id).count == 2)
        #expect(try store.history(of: "chest-press-machine", machineID: nil).isEmpty)
    }

    @Test func importingTwiceChangesNothing() throws {
        _ = try store.importHistory(request())
        let again = try store.importHistory(request())
        #expect(again.workouts == 0 && again.duplicates == 2)
        #expect(try store.finishedWorkoutCount() == 2)
    }

    @Test func undoRemovesOnlyTheImport() throws {
        try store.startWorkout(on: store.setup().days[0].day, in: gym)
        let log = try #require(store.setup().activeWorkout)
        try store.logSet(SetRecord(load: .kilograms(10), reps: 8), in: log.exercises[0].slot)
        try store.finish(log.workout)
        let summary = try store.importHistory(request())
        #expect(try store.latestImport()?.workouts == 2)
        try store.undoImport(summary.importID)
        #expect(try store.finishedWorkoutCount() == 1)
        #expect(try store.latestImport() == nil)
    }

    @Test func keepsOrSkipsUnknownExercises() throws {
        _ = try store.importHistory(request(odd: .skip))
        #expect(try store.trainedExerciseIDs() == ["chest-press-machine"])
        let id = ImportedExerciseID.make(for: odd)
        #expect(ImportedExerciseID.name(of: id) == "Odd exercise · Maschine")
        #expect(ImportedExerciseID.name(of: "pec-deck") == nil)
    }

    @Test func listsSessionsAcrossMachines() throws {
        _ = try store.importHistory(request())
        let sessions = try store.sessions(of: "chest-press-machine")
        #expect(sessions.map(\.machineID) == [machine.id, nil])
        #expect(sessions.map(\.sets.count) == [2, 2])
        #expect(try store.finishedWorkouts().count == 2)
        #expect(try store.finishedWorkouts(since: .now).isEmpty)
        #expect(try store.trainedExerciseIDs().count == 2)
    }
}

struct CardioTests {
    @Test func remembersTheLastSessionPerKind() throws {
        let store = try TrainingStore.inMemory()
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let walk = CardioEntry(
            kind: .treadmill, load: .init(minutes: 25, speed: 5500, incline: 30), feeling: .easy,
            endedAt: now.addingTimeInterval(-100))
        let bike = CardioEntry(kind: .bike, load: .init(minutes: 20), feeling: .hard, endedAt: now)
        try store.save(walk)
        try store.save(bike)
        #expect(try store.lastCardio()?.id == bike.id)
        #expect(try store.lastCardio(.treadmill)?.load == walk.load)
        #expect(try store.lastCardio(.rowing) == nil)
        #expect(try store.cardio(since: now.addingTimeInterval(-50)).map(\.id) == [bike.id])
        try store.delete(bike)
        #expect(try store.cardio().map(\.id) == [walk.id])
    }
}

struct BackupTests {
    private func temporaryFile() -> URL {
        FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    }

    @Test func bringsEverythingBack() throws {
        let file = temporaryFile()
        defer { try? FileManager.default.removeItem(at: file) }
        let old = try TrainingStore.inMemory()
        try old.setUp(plan: .torsoLimbs, gym: Gym(name: "North"), machines: [])
        try old.exportBackup(to: file)

        let new = try TrainingStore.inMemory()
        try new.save(Gym(name: "Replaced"))
        try new.restoreBackup(from: file)
        #expect(try new.setup() == old.setup())
        try new.save(Gym(name: "Still writable"))
        #expect(try new.setup().gyms.count == 2)
    }

    @Test func refusesOtherFiles() throws {
        let file = temporaryFile()
        defer { try? FileManager.default.removeItem(at: file) }
        try Data("not a database, only some text that is long enough".utf8).write(to: file)
        let store = try TrainingStore.inMemory()
        try store.save(Gym(name: "North"))
        #expect(throws: TrainingStoreError.notABackup) { try store.restoreBackup(from: file) }
        #expect(try store.setup().gyms.map(\.name) == ["North"])
    }
}

struct BodyWeightTests {
    @Test func keepsOneValuePerDay() throws {
        let store = try TrainingStore.inMemory()
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "Europe/Berlin"))
        let morning = Date(timeIntervalSince1970: 1_800_000_000)
        try store.save(BodyWeight(weight: .kilograms(81), measuredAt: morning), calendar: calendar)
        try store.save(BodyWeight(weight: .kilograms(80.6), measuredAt: morning.addingTimeInterval(600)), calendar: calendar)
        try store.save(BodyWeight(weight: .kilograms(80.4), measuredAt: morning.addingTimeInterval(86_400)), calendar: calendar)
        #expect(try store.bodyWeights().map(\.weight) == [.kilograms(80.6), .kilograms(80.4)])
        let latest = try #require(try store.latestBodyWeight())
        #expect(latest.weight == .kilograms(80.4))
        try store.delete(latest)
        #expect(try store.bodyWeights().count == 1)
    }
}

struct ShortWorkoutStoreTests {
    @Test func changesOnlyToday() throws {
        let store = try TrainingStore.inMemory()
        let gym = Gym(name: "North")
        try store.setUp(plan: .torsoLimbs, gym: gym, machines: [])
        let day = try #require(try store.setup().days.first)
        try store.startWorkout(on: day.day, in: gym, sets: [day.slots[2].id: 1, day.slots[0].id: 2])
        let setup = try store.setup()
        #expect(setup.activeWorkout?.exercises.map(\.slot.sets) == [2, 1])
        #expect(setup.activeWorkout?.exercises.map(\.slot.exerciseID) == [day.slots[0], day.slots[2]].map(\.exerciseID))
        #expect(setup.days.first?.slots == day.slots)
    }

    @Test func needsAtLeastOneExercise() throws {
        let store = try TrainingStore.inMemory()
        let gym = Gym(name: "North")
        try store.setUp(plan: .torsoLimbs, gym: gym, machines: [])
        let day = try #require(try store.setup().days.first)
        #expect(throws: TrainingStoreError.nothingToTrain) { try store.startWorkout(on: day.day, in: gym, sets: [:]) }
    }
}

struct MachinePhotoTests {
    @Test func keepsOnePhotoPerMachine() throws {
        let store = try TrainingStore.inMemory()
        let gym = Gym(name: "North")
        let machine = Machine(
            gymID: gym.id, exerciseID: "pec-deck", name: "Pec deck",
            lightest: .kilograms(5), heaviest: .kilograms(100), step: .kilograms(5))
        try store.save(gym)
        try store.save(machine)
        #expect(try store.photo(of: machine.id) == nil)
        try store.setPhoto(Data([1, 2]), of: machine.id)
        try store.setPhoto(Data([3]), of: machine.id)
        #expect(try store.photo(of: machine.id) == Data([3]))
        try store.setPhoto(nil, of: machine.id)
        #expect(try store.photo(of: machine.id) == nil)
    }
}

struct PlaceTests {
    @Test func findsTheClosestGymNearby() throws {
        let store = try TrainingStore.inMemory()
        let (north, south) = (Gym(name: "North"), Gym(name: "South"))
        try store.save(north)
        try store.save(south)
        try store.save(GymPlace(gymID: north.id, latitude: 50, longitude: 8))
        try store.save(GymPlace(gymID: south.id, latitude: 49.999, longitude: 8))
        // 0.0004 degrees are about 45 m to the north gym and 67 m to the south gym.
        #expect(try store.gym(nearLatitude: 49.9996, longitude: 8) == north.id)
        #expect(try store.gym(nearLatitude: 49.9993, longitude: 8) == south.id)
        #expect(try store.gym(nearLatitude: 50.01, longitude: 8) == nil)
        // One degree of longitude is shorter this far north: 0.002 degrees are 143 m, not 223 m.
        #expect(try store.gym(nearLatitude: 50, longitude: 8.002) == north.id)
        try store.archive(north)
        #expect(try store.gym(nearLatitude: 49.9996, longitude: 8) == south.id)
        try store.forgetPlaces()
        #expect(try store.places().isEmpty)
    }

    @Test func keepsPulseAndWaist() throws {
        let store = try TrainingStore.inMemory()
        var walk = CardioEntry(kind: .treadmill, load: .init(minutes: 25, speed: 5500, incline: 30), feeling: .easy)
        try store.save(walk)
        #expect(try store.lastCardio()?.pulse == nil)
        walk.pulse = 131
        try store.save(walk)
        #expect(try store.lastCardio()?.pulse == 131)
        try store.save(Waist(millimeters: 845))
        #expect(try store.waists().map(\.millimeters) == [845])
    }

    @Test func remembersTheLastVisit() throws {
        let store = try TrainingStore.inMemory()
        let gym = Gym(name: "North")
        try store.setUp(plan: .torsoLimbs, gym: gym, machines: [])
        #expect(try store.lastVisits().isEmpty)
        let day = try #require(try store.setup().days.first)
        let start = Date(timeIntervalSince1970: 1_800_000_000)
        let workout = try store.startWorkout(on: day.day, in: gym, at: start)
        let slot = try #require(try store.setup().activeWorkout?.exercises.first?.slot)
        try store.logSet(SetRecord(load: .kilograms(20), reps: 8), in: slot, at: start)
        try store.finish(workout)
        #expect(try store.lastVisits() == [gym.id: start])
    }
}
