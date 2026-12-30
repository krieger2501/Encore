import SwiftUI
import TrainingCore
import TrainingStore

/// Asks once whether the weights that Encore assumes are really there.
struct EquipmentCheck: View {
    @Environment(AppModel.self) private var model
    let exercise: ExerciseDefinition
    /// `nil` for free weights.
    let machine: Machine?
    let gym: Gym
    /// The plates that the history speaks of, if the machine has others.
    var suggestion: StackPattern?
    /// Takes the user to another exercise when the machine does not exist.
    let onMissing: () -> Void
    /// The loads may be different now.
    let onChange: () -> Void

    @State private var isEditing = false

    /// Whether anybody has confirmed the weights for this exercise yet.
    static func isNeeded(for exercise: ExerciseDefinition, on machine: Machine?, in gym: Gym) -> Bool {
        if exercise.needsMachine { return machine.map { $0.checkedAt == nil } ?? false }
        return exercise.equipment != .bodyWeight && gym.checkedAt == nil
    }

    var body: some View {
        TrainingQuestion(title: question, detail: hint) {
            HStack(spacing: 24) {
                if !samples.isEmpty { SampleStack(labels: samples) }
                ExerciseFigure(exerciseID: exercise.id, isOnDark: true, isMoving: true).frame(maxHeight: 200)
            }
        } link: {
            if machine != nil { Button("There is no such machine here", action: remove).buttonStyle(.textLink) }
        } answers: {
            Button("Adjust") { isEditing = true }.buttonStyle(.outlinedOnDark).frame(width: Metrics.menuWidth)
            Button("That's right", action: confirm).buttonStyle(.training)
        }
        .sheet(isPresented: $isEditing, onDismiss: onChange) {
            Group {
                if let machine {
                    MachineEditor(machine: machine)
                } else if exercise.usesBar {
                    BarsEditor(gym: gym)
                } else {
                    FreeWeightsEditor(gym: gym)
                }
            }
            .preferredColorScheme(.light)
        }
    }

    private var question: String {
        if suggestion != nil { return localized("Is that on the plates?") }
        if machine?.usesPlates == true { return localized("Do you put plates on it?") }
        switch exercise.equipment {
        case .machine, .cable: return localized("Is that on the stack?")
        case .dumbbell: return localized("Is that on the shelf?")
        case .barbell, .bodyWeight: return localized("Are these the plates?")
        case .ezBar, .smith, .trapBar:
            let bar = gym.equipment.bar(for: exercise.equipment) ?? gym.equipment.bar
            return localized("Does the bar weigh \(bar.formatted(in: gym.equipment.unit))?")
        }
    }

    private var hint: String {
        if let suggestion {
            return suggestion.hiddenPounds.map { localized("Your workouts say so: steps of \($0) lb, rounded to kg.") }
                ?? localized("Your workouts say so. You are only asked once.")
        }
        if machine?.usesPlates == true { return localized("Then only the plates count. You are only asked once.") }
        if let range { return localized("\(range). Have a quick look, you are only asked once.") }
        switch exercise.equipment {
        case .ezBar, .smith, .trapBar: return localized("It is often written on it. You are only asked once.")
        default: return localized("Have a quick look, you are only asked once.")
        }
    }

    /// "5 to 100 kg, always 5 kg more"
    private var range: String? {
        if let machine {
            let (first, last) = (machine.lightest.number(in: machine.unit), machine.heaviest.formatted(in: machine.unit))
            return machine.loads == nil
                ? localized("\(first) to \(last), always \(machine.step.formatted(in: machine.unit)) more") : localized("\(first) to \(last)")
        }
        guard exercise.equipment == .dumbbell else { return nil }
        let (equipment, unit) = (gym.equipment, gym.equipment.unit)
        let (first, last) = (equipment.lightestDumbbell.number(in: unit), equipment.heaviestDumbbell.formatted(in: unit))
        return equipment.fineStep == nil
            ? localized("\(first) to \(last), always \(equipment.dumbbellStep.formatted(in: unit)) more") : localized("\(first) to \(last)")
    }

    /// The first and the last weights, to compare with what is in front of you.
    private var samples: [String] {
        let unit = machine?.unit ?? gym.equipment.unit
        if let suggestion {
            return SampleStack.sample(suggestion.values.compactMap(\.self).map { suggestion.unit.weight($0).number(in: suggestion.unit) })
        }
        if let machine { return machine.usesPlates ? [] : SampleStack.sample(machine.stack.loads.map { $0.number(in: unit) }) }
        switch exercise.equipment {
        case .dumbbell: return SampleStack.sample(gym.equipment.dumbbells.loads.map { $0.number(in: unit) })
        case .barbell: return gym.equipment.plates.sorted(by: >).map { $0.number(in: unit) }
        default: return []
        }
    }

    /// Exercises at the same station share the weights.
    private func confirm() {
        let isSaved = model.save { store in
            guard let machine else {
                var gym = gym
                gym.checkedAt = .now
                return try store.save(gym)
            }
            for var same in model.setup.device(of: machine)?.machines ?? [machine] {
                if let loads = suggestion?.loads { same.use(stack: loads) }
                same.checkedAt = .now
                try store.save(same)
            }
        }
        // Other plates, other suggestion for today.
        if isSaved, suggestion != nil { onChange() }
    }

    private func remove() {
        guard let machine else { return }
        let device = model.setup.device(of: machine)?.machines ?? [machine]
        guard model.save({ try $0.archive(device) }) else { return }
        onMissing()
    }
}

/// A few plates of a stack: how it starts and how it ends.
private struct SampleStack: View {
    let labels: [String]

    private static let gap = "…"

    static func sample(_ labels: [String]) -> [String] {
        labels.count > 6 ? labels.prefix(3) + [gap] + labels.suffix(2) : labels
    }

    var body: some View {
        VStack(spacing: 4) {
            ForEach(Array(labels.enumerated()), id: \.offset) { _, label in
                Text(label)
                    .textStyle(.plate)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .frame(width: 84, height: 30)
                    .background(label == Self.gap ? .clear : Palette.steel, in: .rect(cornerRadius: Metrics.Radius.plate))
                    .foregroundStyle(label == Self.gap ? Palette.steel : Palette.ink)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
