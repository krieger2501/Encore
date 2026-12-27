import TrainingCore
import TrainingStore

/// How an exercise is loaded, and with it which picker the set screen shows.
struct Loading {
    enum Kind: Equatable {
        case stack(addOn: Weight?)
        case dumbbells
        case barbell(bar: Weight, plates: [Weight])
        /// Body weight, with extra weight if wanted.
        case bodyWeight
    }

    let kind: Kind
    /// Every load that is possible, including the add-on.
    let ladder: LoadLadder
    /// Loads without the add-on, one per plate.
    let plates: LoadLadder
    /// A careful start without any history.
    let firstLoad: Weight

    init(exercise: ExerciseDefinition, machine: Machine?, equipment: GymEquipment) {
        switch exercise.equipment {
        case .barbell, .ezBar:
            let bar = exercise.equipment == .barbell ? equipment.bar : equipment.ezBar
            kind = .barbell(bar: bar, plates: equipment.plates)
            ladder = equipment.barbell(bar)
            plates = ladder
            firstLoad = bar
        case .dumbbell:
            kind = .dumbbells
            ladder = equipment.dumbbells
            plates = ladder
            firstLoad = .kilograms(10)
        case .bodyWeight:
            kind = .bodyWeight
            ladder = LoadLadder(from: .zero, through: .kilograms(80), step: .kilograms(2.5))
            plates = ladder
            firstLoad = .zero
        case .machine, .cable:
            let lightest = machine?.lightest ?? .kilograms(5)
            let heaviest = machine?.heaviest ?? .kilograms(100)
            let step = machine?.step ?? .kilograms(5)
            let bare = LoadLadder(from: lightest, through: heaviest, step: step)
            let full = LoadLadder(from: lightest, through: heaviest, step: step, addOn: machine?.addOn)
            kind = .stack(addOn: exercise.isAssisted ? nil : machine?.addOn)
            ladder = exercise.isAssisted ? bare.asAssistance : full
            plates = exercise.isAssisted ? bare.asAssistance : bare
            firstLoad = exercise.isAssisted
                ? Weight(grams: -heaviest.grams / 2)
                : Weight(grams: heaviest.grams / 4)
        }
    }
}
