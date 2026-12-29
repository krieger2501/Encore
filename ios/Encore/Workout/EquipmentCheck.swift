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
        VStack(alignment: .leading, spacing: 12) {
            TwoLineLabelOnDark(title: Text(question), detail: Text(hint)).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 8) {
                Button { isEditing = true } label: { Text("Adjust").frame(maxWidth: .infinity).chip(isOn: true) }
                Button(action: confirm) { Text("That's right").frame(maxWidth: .infinity).darkChip(isOn: true) }
            }
            .buttonStyle(.plain)
            if machine != nil {
                Button("Not here", action: remove)
                    .textStyle(.headline)
                    .underline()
                    .buttonStyle(.plain)
                    .frame(maxWidth: .infinity, minHeight: Metrics.Height.touch)
            }
        }
        .padding(16)
        .background(Palette.raised, in: .rect(cornerRadius: Metrics.Radius.card))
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
        if let suggestion {
            let values = suggestion.values.compactMap(\.self).map { suggestion.unit.weight($0).number(in: suggestion.unit) }
            return localized("Is this on the plates: \(values.prefix(4).joined(separator: ", ")) … \(values.last ?? "")?")
        }
        if let machine {
            if machine.usesPlates { return localized("Do you put plates on it?") }
            let (first, last) = (machine.lightest.number(in: machine.unit), machine.heaviest.formatted(in: machine.unit))
            return machine.loads == nil
                ? localized("\(first) to \(last), every \(machine.step.formatted(in: machine.unit))?") : localized("\(first) to \(last)?")
        }
        let (equipment, unit) = (gym.equipment, gym.equipment.unit)
        if exercise.equipment == .dumbbell {
            let (first, last) = (equipment.lightestDumbbell.number(in: unit), equipment.heaviestDumbbell.formatted(in: unit))
            return equipment.fineStep == nil
                ? localized("\(first) to \(last), every \(equipment.dumbbellStep.formatted(in: unit))?") : localized("\(first) to \(last)?")
        }
        let plates = equipment.plates.map { $0.number(in: unit) }.joined(separator: " · ")
        guard exercise.equipment != .barbell, let bar = equipment.bar(for: exercise.equipment) else { return localized("Plates: \(plates)?") }
        return localized("Does the bar weigh \(bar.formatted(in: unit))?")
    }

    private var hint: String {
        if let suggestion {
            return suggestion.hiddenPounds.map { localized("Your workouts say so: steps of \($0) lb, rounded to kg.") }
                ?? localized("Your workouts say so. You are only asked once.")
        }
        switch exercise.equipment {
        case .machine where machine?.usesPlates == true: return localized("Then only the plates count. You are only asked once.")
        case .machine, .cable: return localized("Have a quick look at the stack. You are only asked once.")
        case .dumbbell: return localized("Have a quick look at the shelf. You are only asked once.")
        case .barbell, .bodyWeight: return localized("Have a quick look at the plates. You are only asked once.")
        case .ezBar, .smith, .trapBar: return localized("It is often written on it. You are only asked once.")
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
            for var same in model.setup.machines(in: gym.id) where same.id == machine.id || same.name == machine.name {
                if let loads = suggestion?.loads { same.use(stack: loads) }
                same.checkedAt = .now
                try store.save(same)
            }
        }
        // Other plates, other suggestion for today.
        if isSaved, suggestion != nil { onChange() }
    }

    private func remove() {
        guard let machine, model.save({ try $0.archive(machine) }) else { return }
        onMissing()
    }
}
