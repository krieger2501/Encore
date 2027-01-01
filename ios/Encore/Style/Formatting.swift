import SwiftUI
import TrainingCore
import TrainingStore

extension WeightUnit {
    /// What the user prefers. `AppModel.unit` keeps it up to date. A machine can have another one.
    static var current = kilograms

    /// "kg"
    var label: String { rawValue }

    var name: String {
        switch self {
        case .kilograms: localized("kilograms")
        case .pounds: localized("pounds")
        }
    }
}

extension Weight {
    /// "42.5" in the notation of the user's region, with a real minus sign.
    var number: String { number(in: .current) }

    /// "42.5 kg"
    var formatted: String { formatted(in: .current) }

    func number(in unit: WeightUnit) -> String {
        let formatted = unit.value(of: Weight(grams: abs(grams))).formatted(
            .number.precision(.fractionLength(0...2)).locale(AppLanguage.current.locale))
        return grams < 0 ? "−" + formatted : formatted
    }

    /// "45 kg", only as exact as it takes to get a feeling for it
    func rough(in unit: WeightUnit) -> String {
        "\(Int(unit.value(of: self).rounded())) \(unit.label)"
    }

    func formatted(in unit: WeightUnit) -> String {
        number(in: unit) + " " + unit.label
    }
}

extension ExerciseDefinition {
    /// Own exercises have the name the user gave them.
    var localizedName: String {
        ExerciseCatalog.isBuiltIn(id) ? localized(String.LocalizationValue(id), table: "Exercises") : name
    }

    /// "Machine, Chest"
    var summary: String {
        let muscles = Muscle.allCases.filter(direct.contains).map(\.name)
        return equipment.name + ", " + muscles.formatted(.list(type: .and).locale(AppLanguage.current.locale))
    }

    /// Extra weight on top of the body is written with a plus.
    func label(for load: Weight, in unit: WeightUnit = .current) -> String {
        movesBodyWeight && load > .zero ? "+" + load.formatted(in: unit) : load.formatted(in: unit)
    }

    /// "reps", or "s" for exercises that are held
    var countUnit: String { isTimed ? "s" : localized("reps") }
}

/// "45 × 8", "+15 × 6", "8 reps" with the body alone, or "50 s" for something that is held
func setLabel(_ set: SetRecord, of exercise: ExerciseDefinition?, in unit: WeightUnit = .current) -> String {
    setLabel(set.load, counts: [set.reps], of: exercise, in: unit)
}

/// "20 × ?": a test, because a number would look like a goal
func testLabel(_ load: Weight, of exercise: ExerciseDefinition?, in unit: WeightUnit) -> String {
    "\(exercise?.movesBodyWeight == true && load > .zero ? "+" : "")\(load.number(in: unit)) × ?"
}

/// "45 × 8, 7": several sets with the same load
func setLabel(_ load: Weight, counts: [Int], of exercise: ExerciseDefinition?, in unit: WeightUnit = .current) -> String {
    let isOnBody = exercise?.movesBodyWeight == true
    let isHeld = exercise?.isTimed == true
    let counts = counts.map(String.init).joined(separator: ", ") + (isHeld ? " s" : "")
    if isOnBody, load == .zero { return isHeld ? counts : "\(counts) \(localized("reps"))" }
    return "\(isOnBody && load > .zero ? "+" : "")\(load.number(in: unit)) × \(counts)"
}

/// What got better without more weight: "More reps with 45 kg", or "Held longer"
func moreLabel(_ load: Weight, of exercise: ExerciseDefinition?) -> String {
    if exercise?.isTimed == true { return localized("Held longer") }
    return exercise?.movesBodyWeight == true && load == .zero ? localized("More reps") : localized("More reps with \(load.formatted)")
}

/// "40 × 10, 9", or every set on its own if the loads differ
func setList(_ sets: [SetRecord], of exercise: ExerciseDefinition?, in unit: WeightUnit = .current) -> String {
    guard let first = sets.first else { return "" }
    if sets.allSatisfy({ $0.load == first.load }) { return setLabel(first.load, counts: sets.map(\.reps), of: exercise, in: unit) }
    return sets.map { setLabel($0, of: exercise, in: unit) }.joined(separator: ", ")
}

/// The name of an exercise from the catalog, or the old one for imported exercises.
func exerciseName(_ id: String) -> String {
    ExerciseCatalog.definition(id: id)?.localizedName ?? ImportedExerciseID.name(of: id) ?? id
}

extension Date {
    /// "Sat, 27 Dec"
    /// "Tuesday, 22 December"
    var longDay: String {
        formatted(.dateTime.weekday(.wide).day().month(.wide).locale(AppLanguage.current.locale))
    }

    /// "18:05"
    var clockTime: String { formatted(.dateTime.hour().minute().locale(AppLanguage.current.locale)) }

    var shortDay: String {
        formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated).locale(AppLanguage.current.locale))
    }
}

extension Station {
    var localizedName: String {
        localized(String.LocalizationValue(name))
    }
}

/// "2 × 5–8"
func targetLabel(sets: Int, minReps: Int, maxReps: Int) -> String {
    minReps == maxReps ? "\(sets) × \(minReps)" : "\(sets) × \(minReps)–\(maxReps)"
}

extension PlanSlot {
    var exercise: ExerciseDefinition? {
        ExerciseCatalog.definition(id: exerciseID)
    }

    var name: String {
        exerciseName(exerciseID)
    }

    var target: String {
        exercise?.isTimed == true ? localized("\(sets) × hold") : targetLabel(sets: sets, minReps: minReps, maxReps: maxReps)
    }

    /// "2 sets, 8 to 12 reps", for exercises that are new.
    var targetInWords: String {
        let effort =
            exercise?.isTimed == true ? localized("for time")
            : minReps == maxReps ? localized("\(minReps) reps") : localized("\(minReps) to \(maxReps) reps")
        return "\(localized("\(sets) sets")), \(effort)"
    }

    var reps: ClosedRange<Int> {
        get { minReps...maxReps }
        set { (minReps, maxReps) = (newValue.lowerBound, newValue.upperBound) }
    }
}

extension WorkoutSlot {
    var exercise: ExerciseDefinition? {
        ExerciseCatalog.definition(id: exerciseID)
    }

    var name: String {
        exerciseName(exerciseID)
    }

    var target: String {
        exercise?.isTimed == true ? localized("\(sets) × hold") : targetLabel(sets: sets, minReps: minReps, maxReps: maxReps)
    }
}

extension PlanDay {
    var displayName: String {
        isRest ? localized("Rest day") : name
    }
}

extension TrainingSetup {
    /// Exercises at the same cable tower share it. The user sees one machine there. The Smith machine counts as well.
    func stationCount(in gymID: UUID) -> Int {
        devices(in: gymID).count + (hasSmithMachine(in: gymID) ? 1 : 0)
    }
}

extension Machine {
    /// "5 kg to 100 kg in steps of 5 kg"
    var loadSummary: String {
        if usesPlates { return localized("Loaded with plates") }
        let (first, last) = (lightest.number(in: unit), heaviest.formatted(in: unit))
        return loads == nil ? localized("\(first) to \(last), every \(step.number(in: unit))") : localized("\(first) to \(last)")
    }
}

extension SessionPlanner.Reason {
    /// Why this load, in a few words.
    var explanation: String {
        switch self {
        case .firstTime: localized("First time, feel your way")
        case .heavier: localized("New step")
        case .moreReps: localized("One more rep")
        case .allSets: localized("Now with every set")
        case .onceMore: localized("Once more, then the next step")
        case .lighter: localized("One step back")
        case .afterBreak: localized("Lighter after the break")
        case .otherLevel: localized("Worked out for this level")
        case .lastTime: localized("Like last time")
        }
    }

    /// The same in one or two words, next to what changed.
    var brief: String {
        switch self {
        case .firstTime: localized("First time")
        case .heavier: localized("New step")
        case .moreReps: localized("More reps")
        case .allSets: localized("Every set")
        case .onceMore: localized("Once more")
        case .lighter: localized("One step back")
        case .afterBreak: localized("After the break")
        case .otherLevel: localized("Other level")
        case .lastTime: localized("Like last time")
        }
    }
}

extension Muscle {
    var name: String {
        switch self {
        case .chest: localized("Chest")
        case .frontDelts: localized("Front delts")
        case .sideDelts: localized("Side delts")
        case .rearDelts: localized("Rear delts")
        case .lats: localized("Lats")
        case .upperBack: localized("Upper back")
        case .lowerBack: localized("Lower back")
        case .biceps: localized("Biceps")
        case .triceps: localized("Triceps")
        case .forearms: localized("Forearms")
        case .abs: localized("Abs")
        case .glutes: localized("Glutes")
        case .quads: localized("Quads")
        case .hamstrings: localized("Hamstrings")
        case .abductors: localized("Abductors")
        case .adductors: localized("Adductors")
        case .calves: localized("Calves")
        }
    }
}

extension BodyRegion {
    var name: String {
        switch self {
        case .chest: localized("Chest")
        case .back: localized("Back muscles")
        case .shoulders: localized("Shoulders")
        case .arms: localized("Arms")
        case .legs: localized("Legs")
        case .core: localized("Abs")
        }
    }
}

extension Equipment {
    var name: String {
        switch self {
        case .machine: localized("Machine")
        case .cable: localized("Cable")
        case .dumbbell: localized("Dumbbells")
        case .barbell: localized("Barbell")
        case .ezBar: localized("EZ bar")
        case .smith: localized("Smith machine")
        case .trapBar: localized("Trap bar")
        case .bodyWeight: localized("Body weight")
        }
    }
}

extension String {
    /// For a phrase that continues a sentence.
    var lowercasedFirst: String {
        prefix(1).lowercased() + dropFirst()
    }
}
