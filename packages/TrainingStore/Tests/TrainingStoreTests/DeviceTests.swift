import Foundation
import GRDB
import Testing
import TrainingCore

@testable import TrainingStore

struct DeviceTests {
    private let store: TrainingStore
    private let gym = Gym(name: "North")

    init() throws {
        store = try .inMemory()
        try store.save(gym)
    }

    private func machine(_ exerciseID: String, _ name: String) -> Machine {
        Machine(
            gymID: gym.id, exerciseID: exerciseID, name: name, lightest: .kilograms(5), heaviest: .kilograms(100),
            step: .kilograms(5))
    }

    private func add(_ exerciseIDs: [String], _ name: String) throws {
        for id in exerciseIDs { try store.save(machine(id, name)) }
    }

    @Test func oneDeviceForAllExercisesOfAStation() throws {
        let tower = try #require(Station.all.first { $0.id == "cable-tower" })
        try add(tower.exerciseIDs, "Cable tower")
        let devices = try store.setup().devices(in: gym.id)
        #expect(devices.count == 1 && devices[0].machines.count == 18)
    }

    @Test func twoOfAKindStayApart() throws {
        try add(["chest-press-machine"], "Flat")
        try add(["chest-press-machine"], "By the mirror")
        // The same name at another station is another device.
        try add(["leg-press"], "Flat")
        let setup = try store.setup()
        #expect(setup.devices(in: gym.id).count == 3)
        let press = try #require(setup.machines.first { $0.exerciseID == "leg-press" })
        #expect(setup.device(of: press)?.machines.count == 1)
    }

    @Test func twoCableTowersHaveTheirOwnWeights() throws {
        let tower = try #require(Station.all.first { $0.id == "cable-tower" })
        try add(tower.exerciseIDs, "Cable tower")
        let second = try store.setup().freeName("Cable tower", for: tower.exerciseIDs[3], in: gym.id)
        #expect(second == "Cable tower 2")
        try add(tower.exerciseIDs, second)

        // The whole second tower gets other plates.
        let device = try #require(store.setup().devices(in: gym.id).first { $0.name == second })
        var changed = device.machine
        changed.use(stack: [2.5, 5, 7.5].map { Weight.kilograms($0) })
        for var machine in device.machines {
            machine.useWeights(of: changed)
            try store.save(machine)
        }
        let devices = try store.setup().devices(in: gym.id)
        #expect(devices.map(\.name) == ["Cable tower", "Cable tower 2"])
        #expect(devices.map(\.machines.count) == [18, 18])
        #expect(devices[0].machines.allSatisfy { $0.heaviest == .kilograms(100) })
        #expect(devices[1].machines.allSatisfy { $0.heaviest == .kilograms(7.5) })
    }

    @Test func aNameIsOnlyTakenByOtherDevicesOfTheKind() throws {
        try add(["chest-press-machine"], "Flat")
        try add(["chest-press-machine"], "Flat 2")
        let setup = try store.setup()
        #expect(setup.freeName("Flat", for: "chest-press-machine", in: gym.id) == "Flat 3")
        #expect(setup.freeName("Flat", for: "leg-press", in: gym.id) == "Flat")
        #expect(setup.freeName("Flat", for: "chest-press-machine", in: gym.id, except: [setup.machines[0].id]) == "Flat")
        #expect(setup.freeName("Old", for: "chest-press-machine", in: gym.id, avoiding: ["Old"]) == "Old 2")
    }

    @Test func aRemovedDeviceComesBackWithItsMachines() throws {
        let station = try #require(Station.all.first { $0.id == "lat-pulldown" })
        #expect(try store.restoreDevice(at: station, in: gym.id) == false)
        try add(station.exerciseIDs, "Lat pulldown")
        let before = try store.setup().devices(in: gym.id)
        try store.archive(before[0].machines)
        #expect(try store.setup().devices(in: gym.id).isEmpty)
        #expect(try store.setup().absent[gym.id] == Set(station.exerciseIDs))
        #expect(try store.restoreDevice(at: station, in: gym.id))
        #expect(try store.setup().devices(in: gym.id) == before)
        #expect(try store.setup().absent[gym.id]?.isEmpty != false)
    }

    @Test func theMachineUsedLastComesFirst() throws {
        try add(["pec-deck"], "A")
        try add(["pec-deck"], "B")
        let day = PlanDay(name: "Test")
        try store.add(day)
        try store.add(PlanSlot(planDayID: day.id, exerciseID: "pec-deck"))
        #expect(try store.setup().machines(for: "pec-deck", in: gym.id).map(\.name) == ["A", "B"])
        try store.startWorkout(on: day, in: gym)
        let slot = try #require(store.setup().activeWorkout?.exercises.first).slot
        let other = try #require(store.setup().machines.first { $0.name == "B" })
        try store.swap(slot, to: "pec-deck", machineID: other.id)
        let swapped = try #require(store.setup().activeWorkout?.exercises.first).slot
        try store.logSet(SetRecord(load: .kilograms(40), reps: 8), in: swapped)
        #expect(try store.setup().machines(for: "pec-deck", in: gym.id).map(\.name) == ["B", "A"])
    }

    @Test func aWorkoutReplacesWhatTheGymDoesNotHave() throws {
        let day = PlanDay(name: "Test")
        try store.add(day)
        for id in ["pec-deck", "leg-extension"] { try store.add(PlanSlot(planDayID: day.id, exerciseID: id)) }
        try add(["pec-deck"], "Pec deck")
        try store.archive(store.setup().machines)

        let setup = try store.setup()
        let replacements = setup.replacements(in: setup.days[0].slots, at: gym.id)
        // Nobody said anything about the leg extension, so Encore still asks for it.
        #expect(replacements.count == 1)
        try store.startWorkout(on: day, in: gym)
        let ids = try #require(store.setup().activeWorkout).exercises.map(\.slot.exerciseID)
        #expect(ids == [replacements[setup.days[0].slots[0].id], "leg-extension"])
        #expect(ids[0] != "pec-deck")
        // The plan keeps what it had, other gyms may have the machine.
        #expect(try store.setup().days[0].slots[0].exerciseID == "pec-deck")
    }

    @Test func aGymCanHaveNoSmithMachine() throws {
        let day = PlanDay(name: "Test")
        try store.add(day)
        try store.add(PlanSlot(planDayID: day.id, exerciseID: "smith-squat"))
        // It is there until somebody says otherwise.
        #expect(try store.setup().hasSmithMachine(in: gym.id))

        try store.setSmithMachine(isHere: false, in: gym.id)
        let without = try store.setup()
        #expect(!without.hasSmithMachine(in: gym.id) && without.devices(in: gym.id).isEmpty)
        let replacement = try #require(without.replacements(in: without.days[0].slots, at: gym.id).values.first)
        #expect(ExerciseCatalog.definition(id: replacement)?.equipment != .smith)

        try store.setSmithMachine(isHere: true, in: gym.id)
        let again = try store.setup()
        #expect(again.hasSmithMachine(in: gym.id) && again.replacements(in: again.days[0].slots, at: gym.id).isEmpty)
    }

    @Test func missingBarsAndDumbbellsAreReplaced() throws {
        let day = PlanDay(name: "Test")
        try store.add(day)
        for id in ["ez-bar-curl", "dumbbell-lateral-raise"] { try store.add(PlanSlot(planDayID: day.id, exerciseID: id)) }
        #expect(try store.setup().replacements(in: store.setup().days[0].slots, at: gym.id).isEmpty)

        var changed = gym
        changed.equipment.set(.ezBar, isHere: false)
        try store.save(changed)
        var setup = try store.setup()
        let curl = try #require(ExerciseCatalog.definition(id: "ez-bar-curl"))
        #expect(!setup.has(curl, in: gym.id))
        #expect(Set(setup.replacements(in: setup.days[0].slots, at: gym.id).keys) == [setup.days[0].slots[0].id])

        changed.equipment.use(dumbbells: [])
        try store.save(changed)
        setup = try store.setup()
        for id in setup.replacements(in: setup.days[0].slots, at: gym.id).values {
            #expect(![.ezBar, .dumbbell].contains(ExerciseCatalog.definition(id: id)?.equipment))
        }
    }

    @Test func theMissingSmithMachineMovesIntoTheEquipment() throws {
        let queue = try DatabaseQueue()
        try Schema.migrator.migrate(queue, upTo: "15-plans")
        let (without, with) = (Gym(name: "Without"), Gym(name: "With"))
        try queue.write { db in
            for gym in [without, with] { try gym.insert(db) }
            for id in ["smith-squat", "smith-bench-press", "smith-incline-press", "smith-shoulder-press"] {
                var machine = Machine(gymID: without.id, exerciseID: id, name: id, lightest: .zero, heaviest: .zero, step: .kilograms(1))
                machine.archivedAt = .now
                try machine.insert(db)
            }
        }
        try Schema.migrator.migrate(queue)
        try queue.read { db in
            let gyms = try Gym.fetchAll(db)
            #expect(gyms.first { $0.id == without.id }?.equipment.has(.smith) == false)
            #expect(gyms.first { $0.id == without.id }?.equipment.has(.barbell) == true)
            #expect(gyms.first { $0.id == with.id }?.equipment == with.equipment)
            #expect(try Machine.fetchCount(db) == 0)
        }
    }
}
