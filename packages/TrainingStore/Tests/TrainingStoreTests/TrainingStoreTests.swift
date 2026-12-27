import Foundation
import Testing
import TrainingCore

@testable import TrainingStore

struct TrainingStoreTests {
    private let store: TrainingStore

    init() throws {
        store = try .inMemory()
    }

    private func machine(_ exerciseID: String, in gym: Gym, name: String = "Machine") -> Machine {
        Machine(
            gymID: gym.id, exerciseID: exerciseID, name: name,
            lightest: .kilograms(5), heaviest: .kilograms(100), step: .kilograms(5), addOn: .kilograms(2.5))
    }

    @Test func keepsMachinesWithExactLoads() throws {
        let gym = Gym(name: "North")
        try store.save(gym)
        let saved = machine("chest-press-machine", in: gym)
        try store.save(saved)

        let loaded = try #require(store.setup().machines(for: "chest-press-machine", in: gym.id).first)
        #expect(loaded.id == saved.id)
        #expect(loaded.addOn == .kilograms(2.5))
        #expect(loaded.ladder.next(after: .kilograms(40)) == .kilograms(42.5))
    }

    @Test func refusesLoadsThatCannotWork() throws {
        let gym = Gym(name: "North")
        try store.save(gym)
        var broken = machine("chest-press-machine", in: gym)
        broken.step = .zero
        #expect(throws: TrainingStoreError.invalidLoads) { try store.save(broken) }
        broken.step = .kilograms(5)
        broken.heaviest = .kilograms(1)
        #expect(throws: TrainingStoreError.invalidLoads) { try store.save(broken) }
    }

    @Test func refusesMachinesWithoutGym() throws {
        #expect(throws: (any Error).self) { try store.save(machine("pec-deck", in: Gym(name: "Never saved"))) }
    }

    @Test func archivingHidesGymAndMachines() throws {
        let gym = Gym(name: "North")
        try store.save(gym)
        try store.save(machine("pec-deck", in: gym))
        try store.archive(gym)
        #expect(try store.setup().gyms.isEmpty)
        #expect(try store.setup().machines.isEmpty)
    }

    @Test func templateReplacesThePlan() throws {
        try store.usePlan(.torsoLimbs)
        try store.usePlan(.torsoLimbs)
        let days = try store.setup().days
        #expect(days.map(\.day.isRest) == [false, false, true, false, false, true])
        #expect(days.map(\.slots.count) == [8, 8, 0, 8, 8, 0])
        #expect(days[0].slots.first?.exerciseID == "incline-dumbbell-press")
    }

    @Test func listsMissingMachinesOnce() throws {
        let gym = Gym(name: "North")
        try store.save(gym)
        let day = PlanDay(name: "Test")
        try store.add(day)
        for id in ["pec-deck", "hammer-curl", "pec-deck", "leg-extension"] {
            try store.add(PlanSlot(planDayID: day.id, exerciseID: id))
        }
        let planned = try #require(store.setup().days.first)
        #expect(try store.setup().exercisesWithoutMachine(on: planned, in: gym.id).map(\.id) == ["pec-deck", "leg-extension"])
        try store.save(machine("pec-deck", in: gym))
        #expect(try store.setup().exercisesWithoutMachine(on: planned, in: gym.id).map(\.id) == ["leg-extension"])
    }

    @Test func keepsTheOrderAndDeletesWithTheDay() throws {
        let day = PlanDay(name: "Test")
        try store.add(day)
        for id in ["pec-deck", "hammer-curl", "leg-press"] {
            try store.add(PlanSlot(planDayID: day.id, exerciseID: id))
        }
        let slots = try #require(store.setup().days.first).slots
        #expect(slots.map(\.position) == [0, 1, 2])
        try store.reorder(slots.reversed())
        #expect(try store.setup().days[0].slots.map(\.exerciseID) == ["leg-press", "hammer-curl", "pec-deck"])
        try store.delete(day)
        try store.add(PlanDay(name: "Next"))
        #expect(try store.setup().days.map(\.slots.count) == [0])
    }

    @Test func refusesAnImpossibleRange() throws {
        let day = PlanDay(name: "Test")
        try store.add(day)
        try store.add(PlanSlot(planDayID: day.id, exerciseID: "pec-deck"))
        var slot = try #require(store.setup().days.first?.slots.first)
        slot.minReps = 13
        #expect(throws: TrainingStoreError.invalidRange) { try store.update(slot) }
    }

    @Test func reportsChanges() async throws {
        var updates = store.setupUpdates().makeAsyncIterator()
        #expect(try await updates.next()?.gyms.isEmpty == true)
        try store.save(Gym(name: "North"))
        #expect(try await updates.next()?.gyms.map(\.name) == ["North"])
    }

    @Test func survivesReopening() throws {
        let url = FileManager.default.temporaryDirectory
            .appending(path: UUID().uuidString).appending(path: "encore.sqlite")
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        try TrainingStore.open(at: url).save(Gym(name: "North"))
        #expect(try TrainingStore.open(at: url).setup().gyms.map(\.name) == ["North"])
    }
}
