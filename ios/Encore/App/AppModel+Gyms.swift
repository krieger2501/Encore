import Foundation
import TrainingCore
import TrainingStore

/// A machine that the plan needs, with the first exercise that is done at it.
struct PlannedMachine: Identifiable {
    let exercise: ExerciseDefinition
    /// `nil` for an own exercise.
    let station: Station?

    var id: String { station?.id ?? exercise.id }
    var name: String { station?.localizedName ?? exercise.localizedName }

    /// Each machine once, in training order.
    static func all(for exerciseIDs: some Sequence<String>) -> [PlannedMachine] {
        var seen: Set<String> = []
        return exerciseIDs.compactMap { id in
            guard let exercise = ExerciseCatalog.definition(id: id), exercise.needsMachine else { return nil }
            let planned = PlannedMachine(exercise: exercise, station: .station(for: id))
            return seen.insert(planned.id).inserted ? planned : nil
        }
    }

    /// Saved as removed, so Encore takes another exercise and does not ask.
    func missingMachines(in gym: Gym) -> [Machine] {
        (station?.machines(in: gym) ?? []).map { machine in
            var machine = machine
            machine.archivedAt = .now
            return machine
        }
    }
}

extension AppModel {
    var plannedMachines: [PlannedMachine] {
        PlannedMachine.all(for: setup.days.flatMap(\.slots).map(\.exerciseID))
    }

    /// What stands in the gym for it.
    func devices(for planned: PlannedMachine, in gymID: UUID) -> [Device] {
        setup.devices(in: gymID).filter {
            planned.station == nil ? $0.machine.exerciseID == planned.exercise.id : $0.station == planned.station
        }
    }

    /// Adds a ready-made plan. A small gym that nobody changed has no machine that is not on its list, so what the plan needs
    /// beyond that counts as missing, like in the setup.
    func add(_ template: PlanTemplate, hasFixedDays: Bool) -> Bool {
        let missing = currentGym.map { missingMachines(for: template, in: $0) } ?? []
        return take { store in
            let id = try store.add(template, machines: missing)
            if hasFixedDays { try store.useFixedDays(true, in: id) }
            return id
        }
    }

    private func missingMachines(for template: PlanTemplate, in gym: Gym) -> [Machine] {
        let stationIDs = Set(setup.devices(in: gym.id).compactMap { $0.station?.id })
        let absent = setup.absent[gym.id] ?? []
        let missing = GymPreset.matching(stationIDs, equipment: gym.equipment)?.listsEverything != true ? [] :
            PlannedMachine.all(for: template.days.flatMap(\.slots).map(\.exerciseID)).filter { planned in
                planned.station.map { !stationIDs.contains($0.id) } == true && !absent.contains(planned.exercise.id)
            }
        return missing.flatMap { $0.missingMachines(in: gym) }
    }

    /// The exercise that takes its place in this gym, if somebody said that the machine is not there.
    func replacement(for exerciseID: String, in gymID: UUID) -> ExerciseDefinition? {
        for day in setup.days {
            guard let slot = day.slots.first(where: { $0.exerciseID == exerciseID }) else { continue }
            return setup.replacements(in: day.slots, at: gymID)[slot.id].flatMap(ExerciseCatalog.definition)
        }
        return nil
    }

    /// Puts a device into the gym: the one that stood there before, or a new one with common weights.
    func addDevice(at station: Station, in gym: Gym) {
        save { store in
            guard try !store.restoreDevice(at: station, in: gym.id) else { return }
            for machine in station.machines(in: gym) { try store.save(machine) }
        }
    }
}

extension Station {
    /// One machine per exercise. All of them share the name, so people see one device.
    /// - Parameter name: `nil` for the usual name.
    func machines(in gym: Gym, name: String? = nil) -> [Machine] {
        exerciseIDs.map { exerciseID in
            let exerciseName = ExerciseCatalog.definition(id: exerciseID)?.localizedName
            var machine = Machine(
                gymID: gym.id, exerciseID: exerciseID,
                name: name ?? (exerciseIDs.count > 1 ? localizedName : exerciseName ?? localizedName),
                lightest: lightest, heaviest: heaviest, step: step, addOn: addOn, usesPlates: usesPlates)
            if WeightUnit.current == .pounds {
                // Twice the number, that is what is printed on them.
                let pounds = [lightest, heaviest, step].map { WeightUnit.pounds.weight($0.kilograms * 2) }
                (machine.lightest, machine.heaviest, machine.step) = (pounds[0], pounds[1], pounds[2])
                machine.addOn = addOn == nil ? nil : WeightUnit.pounds.weight(5)
                machine.unit = .pounds
            }
            return machine
        }
    }

    /// Whether a device still has the name it got by itself.
    func isUsualName(_ name: String) -> Bool {
        name == localizedName || exerciseIDs.contains { ExerciseCatalog.definition(id: $0)?.localizedName == name }
    }
}
