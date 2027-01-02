import Foundation
import TrainingCore

/// One thing that stands in a gym. There is a `Machine` for every exercise that is done at it, because each has a history and a
/// seat position of its own. People see the device.
public struct Device: Equatable, Identifiable, Sendable {
    /// `nil` for a machine of an own exercise.
    public let station: Station?
    /// Never empty.
    public let machines: [Machine]

    /// The machine that stands for all of them.
    public var machine: Machine { machines[0] }
    public var name: String { machine.name }
    public var id: String { "\(station?.id ?? machine.exerciseID)|\(name)" }
}

extension TrainingSetup {
    /// Everything that stands in a gym, each once, by name.
    public func devices(in gymID: UUID) -> [Device] {
        var order: [String] = []
        var found: [String: Device] = [:]
        for machine in machines(in: gymID) {
            let single = Device(station: .station(for: machine.exerciseID), machines: [machine])
            if let known = found[single.id] {
                found[single.id] = Device(station: known.station, machines: known.machines + [machine])
            } else {
                order.append(single.id)
                found[single.id] = single
            }
        }
        return order.compactMap { found[$0] }
    }

    /// The device that a machine is part of.
    public func device(of machine: Machine) -> Device? {
        devices(in: machine.gymID).first { device in device.machines.contains { $0.id == machine.id } }
    }

    /// A name that no other device of the same kind has, or the two would be one: "Cable tower", then "Cable tower 2".
    /// - Parameters:
    ///   - own: The machines that get the name.
    ///   - names: More names that are taken.
    public func freeName(
        _ name: String, for exerciseID: String, in gymID: UUID, except own: Set<Machine.ID> = [], avoiding names: Set<String> = []
    ) -> String {
        let station = Station.station(for: exerciseID)
        let others = devices(in: gymID).filter { device in
            (station == nil ? device.machine.exerciseID == exerciseID : device.station == station)
                && !device.machines.contains { own.contains($0.id) }
        }
        let taken = names.union(others.map(\.name))
        guard taken.contains(name) else { return name }
        return (2...).lazy.map { "\(name) \($0)" }.first { !taken.contains($0) } ?? name
    }

    /// Whether the gym has what an exercise needs. Free weights are everywhere until somebody says otherwise.
    public func has(_ exercise: ExerciseDefinition, in gymID: UUID) -> Bool {
        exercise.needsMachine
            ? !machines(for: exercise.id, in: gymID).isEmpty : absent[gymID]?.contains(exercise.id) != true
    }

    public func hasSmithMachine(in gymID: UUID) -> Bool {
        gyms.first { $0.id == gymID }?.equipment.has(.smith) ?? true
    }

    /// What to do instead of exercises whose machine or bar is not in the gym. Machines that nobody has entered yet are
    /// something else, Encore asks for those.
    /// - Returns: The exercise per plan slot.
    public func replacements(in slots: [PlanSlot], at gymID: UUID) -> [PlanSlot.ID: String] {
        guard let absent = absent[gymID], !absent.isEmpty else { return [:] }
        var taken = Set(slots.map(\.exerciseID))
        var result: [PlanSlot.ID: String] = [:]
        for slot in slots where absent.contains(slot.exerciseID) {
            guard let exercise = ExerciseCatalog.definition(id: slot.exerciseID),
                let other = ExerciseCatalog.substitute(
                    for: exercise, excluding: taken, isAvailable: { has($0, in: gymID) })
            else { continue }
            taken.insert(other.id)
            result[slot.id] = other.id
        }
        return result
    }
}
