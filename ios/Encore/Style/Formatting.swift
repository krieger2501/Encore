import SwiftUI
import TrainingCore
import TrainingStore

extension Weight {
    /// "42.5" in the notation of the user's region, with a real minus sign.
    var number: String {
        let text = Double(abs(grams) / 10) / 100
        let formatted = text.formatted(
            .number.precision(.fractionLength(0...2)).locale(AppLanguage.current.locale))
        return grams < 0 ? "−" + formatted : formatted
    }

    /// "42.5 kg"
    var formatted: String {
        number + " kg"
    }
}

extension ExerciseDefinition {
    var localizedName: String {
        localized(String.LocalizationValue(id), table: "Exercises")
    }

    /// "Machine, Chest"
    var summary: String {
        let muscles = Muscle.allCases.filter(direct.contains).map(\.name)
        return equipment.name + ", " + muscles.formatted(.list(type: .and).locale(AppLanguage.current.locale))
    }

    /// Extra weight on top of the body is written with a plus.
    func label(for load: Weight) -> String {
        movesBodyWeight && load > .zero ? "+" + load.formatted : load.formatted
    }
}

/// "45 × 8", "+15 × 6", or "× 8" with the body alone
func setLabel(_ set: SetRecord, of exercise: ExerciseDefinition?) -> String {
    guard exercise?.movesBodyWeight == true else { return "\(set.load.number) × \(set.reps)" }
    return set.load == .zero ? "× \(set.reps)" : "\(set.load > .zero ? "+" : "")\(set.load.number) × \(set.reps)"
}

/// "40 × 10, 9", or every set on its own if the loads differ
func setList(_ sets: [SetRecord]) -> String {
    guard let first = sets.first else { return "" }
    if sets.allSatisfy({ $0.load == first.load }) {
        return "\(first.load.number) × " + sets.map { "\($0.reps)" }.joined(separator: ", ")
    }
    return sets.map { "\($0.load.number) × \($0.reps)" }.joined(separator: ", ")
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
        targetLabel(sets: sets, minReps: minReps, maxReps: maxReps)
    }
}

extension WorkoutSlot {
    var exercise: ExerciseDefinition? {
        ExerciseCatalog.definition(id: exerciseID)
    }

    var name: String {
        exerciseName(exerciseID)
    }
}

extension PlanDay {
    var displayName: String {
        isRest ? localized("Rest day") : name
    }
}

extension TrainingSetup {
    /// Exercises at the same cable tower share its name. The user sees one machine there.
    func stationCount(in gymID: UUID) -> Int {
        Set(machines(in: gymID).map(\.name)).count
    }
}

extension Machine {
    /// "5 kg to 100 kg in steps of 5 kg"
    var loadSummary: String {
        localized("\(lightest.formatted) to \(heaviest.formatted) in steps of \(step.formatted)")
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
        case .arms: localized("Arms and cable")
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
