import TrainingCore
import TrainingStore

/// What the plan does with the bars of a gym, to say what comes instead of one that is not there.
struct PlanNeeds {
    let exerciseIDs: [String]
    /// Whether the gym has the machine for an exercise.
    let hasMachine: (ExerciseDefinition) -> Bool

    /// The exercises that take the place of everything in the plan that needs this bar.
    func substitutes(for bar: Equipment, in equipment: GymEquipment) -> [ExerciseDefinition] {
        var taken = Set(exerciseIDs)
        var seen: Set<String> = []
        return exerciseIDs.compactMap { id in
            guard let exercise = ExerciseCatalog.definition(id: id), exercise.equipment == bar, seen.insert(id).inserted,
                let other = ExerciseCatalog.substitute(
                    for: exercise, excluding: taken, isAvailable: { $0.needsMachine ? hasMachine($0) : equipment.has($0.equipment) })
            else { return nil }
            taken.insert(other.id)
            return other
        }
    }
}

extension AppModel {
    func planNeeds(in gym: Gym) -> PlanNeeds {
        PlanNeeds(exerciseIDs: setup.days.flatMap(\.slots).map(\.exerciseID)) { self.setup.has($0, in: gym.id) }
    }
}
