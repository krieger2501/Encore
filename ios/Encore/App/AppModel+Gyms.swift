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
