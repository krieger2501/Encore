/// How much an exercise can usually take. It decides how carefully the very first set begins.
public enum ExerciseSize: Sendable {
    /// Several big muscles at once: leg press, chest press, rows.
    case large
    /// One big muscle, or a press overhead: leg extension, curls, shoulder press.
    case medium
    /// Shoulders or forearms on their own: lateral raise, reverse fly.
    case small

    public init(_ exercise: ExerciseDefinition) {
        let weak: Set<Muscle> = [.frontDelts, .sideDelts, .rearDelts, .forearms]
        let isWeak = !exercise.direct.isEmpty && exercise.direct.isSubset(of: weak)
        // Whatever needs a long rest moves several muscles.
        if Rest.seconds(for: exercise) >= Rest.medium {
            self = isWeak ? .medium : .large
        } else {
            self = isWeak ? .small : .medium
        }
    }
}

/// Where to begin without any history. Too light costs one set, too heavy costs the fun, so this stays on the light side.
/// The question after the first set corrects it.
public enum FirstLoad {
    /// - Parameter stack: The plates of the machine, without an add-on.
    public static func onStack(_ exercise: ExerciseDefinition, _ stack: LoadLadder) -> Weight {
        let heaviest = stack.loads.last ?? .zero
        // Help instead of load. Half of it is a middle way for everybody.
        if exercise.isAssisted {
            let help = Weight(grams: -heaviest.grams / 2)
            return stack.asAssistance.closest(notAbove: help) ?? help
        }
        let part = switch ExerciseSize(exercise) {
        case .large: 4
        case .medium: 6
        case .small: 10
        }
        // One arm or leg moves half of what two do.
        let load = Weight(grams: heaviest.grams / (exercise.isOneSided ? 2 * part : part))
        return stack.closest(notAbove: load) ?? load
    }

    /// One dumbbell.
    public static func dumbbell(_ exercise: ExerciseDefinition, _ rack: LoadLadder, unit: WeightUnit) -> Weight {
        let load = share(of: unit == .kilograms ? 10 : 20, for: exercise, in: unit)
        return rack.closest(notAbove: load) ?? load
    }

    /// A machine that gets plates. An empty one is no set, so there is always something on it.
    /// - Parameters:
    ///   - empty: What the machine weighs without plates, if it counts.
    ///   - ladder: Every load that its plates allow.
    public static func onPlates(
        _ exercise: ExerciseDefinition, empty: Weight, sides: Int, _ ladder: LoadLadder, unit: WeightUnit
    ) -> Weight {
        let load = empty + share(of: unit == .kilograms ? 10 : 25, for: exercise, in: unit) * sides
        let possible = ladder.closest(notAbove: load) ?? load
        return possible > empty ? possible : ladder.next(after: empty) ?? load
    }

    private static func share(of full: Double, for exercise: ExerciseDefinition, in unit: WeightUnit) -> Weight {
        switch ExerciseSize(exercise) {
        case .large: unit.weight(full)
        case .medium: unit.weight(full * 0.6)
        case .small: unit.weight(full * 0.4)
        }
    }
}
