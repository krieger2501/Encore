import TrainingCore
import TrainingStore

/// How an exercise is loaded, and with it which picker the set screen shows.
struct Loading {
    enum Kind: Equatable {
        case stack(addOn: Weight?)
        case dumbbells
        case plates(PlateLoad)
        /// Body weight, with extra weight if wanted.
        case bodyWeight
    }

    /// Something that gets plates: a bar, or a machine with one or two places for them.
    struct PlateLoad: Equatable {
        /// The bar. Machines only if their own weight should count.
        var empty: Weight
        var sides: Int
        /// What this gym has.
        var plates: [Weight]
        var isMachine: Bool
        var unit: WeightUnit

        /// Warm-up and the real load, plate by plate. Nothing on a machine is no set.
        func stages(for total: Weight) -> [PlatePlanner.Stage] {
            let plan = PlatePlanner(bar: empty, plates: plates, sides: sides).plan(for: total)
            let stages = (plan?.stages ?? []).filter { $0.total > .zero }
            return stages.isEmpty ? [.init(total: total, added: [])] : stages
        }
    }

    let kind: Kind
    /// Every load that is possible, including the add-on.
    let ladder: LoadLadder
    /// Loads without the add-on, one per plate.
    let plates: LoadLadder
    /// A careful start without any history.
    let firstLoad: Weight
    /// What is printed on it.
    let unit: WeightUnit

    init(exercise: ExerciseDefinition, machine: Machine?, equipment: GymEquipment) {
        switch exercise.equipment {
        case .barbell, .ezBar, .smith, .trapBar:
            let bar = equipment.bar(for: exercise.equipment) ?? equipment.bar
            self.init(
                kind: .plates(.init(empty: bar, sides: 2, plates: equipment.plates, isMachine: false, unit: equipment.unit)),
                ladder: equipment.barbell(bar), firstLoad: bar, unit: equipment.unit)
        case .dumbbell:
            let first = equipment.unit == .kilograms ? 10.0 : 20
            self.init(kind: .dumbbells, ladder: equipment.dumbbells, firstLoad: equipment.unit.weight(first), unit: equipment.unit)
        case .bodyWeight:
            let unit = WeightUnit.current
            let step = unit == .kilograms ? 2.5 : 5
            let extra = LoadLadder((0...32).map { unit.weight(Double($0) * step) })
            self.init(kind: .bodyWeight, ladder: extra, firstLoad: .zero, unit: unit)
        case .machine, .cable:
            if let machine, machine.usesPlates {
                let ladder = equipment.plateLoaded(empty: machine.emptyWeight, sides: machine.sides)
                let first = equipment.unit.weight(equipment.unit == .kilograms ? 10 : 25) * machine.sides
                self.init(
                    kind: .plates(
                        .init(
                            empty: machine.emptyWeight, sides: machine.sides, plates: equipment.plates, isMachine: true,
                            unit: equipment.unit)),
                    ladder: ladder, firstLoad: machine.emptyWeight + first, unit: equipment.unit)
                return
            }
            let stack = machine?.stack ?? LoadLadder(from: .kilograms(5), through: .kilograms(100), step: .kilograms(5))
            let heaviest = stack.loads.last ?? .zero
            guard !exercise.isAssisted else {
                self.init(
                    kind: .stack(addOn: nil), ladder: stack.asAssistance, firstLoad: Weight(grams: -heaviest.grams / 2),
                    unit: machine?.unit ?? .current)
                return
            }
            self.init(
                kind: .stack(addOn: machine?.addOn), ladder: machine?.ladder ?? stack, plates: stack,
                firstLoad: Weight(grams: heaviest.grams / 4), unit: machine?.unit ?? .current)
        }
    }

    private init(kind: Kind, ladder: LoadLadder, plates: LoadLadder? = nil, firstLoad: Weight, unit: WeightUnit) {
        self.kind = kind
        self.ladder = ladder
        self.plates = plates ?? ladder
        self.firstLoad = plates == nil ? ladder.closest(notAbove: firstLoad) ?? firstLoad : firstLoad
        self.unit = unit
    }
}
