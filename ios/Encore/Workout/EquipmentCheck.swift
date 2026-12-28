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
                if let machine { MachineEditor(machine: machine) } else { FreeWeightsEditor(gym: gym) }
            }
            .preferredColorScheme(.light)
        }
    }

    private var question: String {
        if let machine {
            return localized("\(machine.lightest.number) to \(machine.heaviest.formatted), every \(machine.step.formatted)?")
        }
        let equipment = gym.equipment
        if exercise.equipment == .dumbbell {
            return localized(
                "\(equipment.lightestDumbbell.number) to \(equipment.heaviestDumbbell.formatted), every \(equipment.dumbbellStep.formatted)?")
        }
        return localized("Plates: \(equipment.plates.map(\.number).joined(separator: " · "))?")
    }

    private var hint: String {
        switch exercise.equipment {
        case .machine, .cable: localized("Have a quick look at the stack. You are only asked once.")
        case .dumbbell: localized("Have a quick look at the shelf. You are only asked once.")
        case .barbell, .ezBar, .bodyWeight: localized("Have a quick look at the plates. You are only asked once.")
        }
    }

    /// Exercises at the same station share the weights.
    private func confirm() {
        model.save { store in
            guard let machine else {
                var gym = gym
                gym.checkedAt = .now
                return try store.save(gym)
            }
            for var same in model.setup.machines(in: gym.id) where same.id == machine.id || same.name == machine.name {
                same.checkedAt = .now
                try store.save(same)
            }
        }
    }

    private func remove() {
        guard let machine, model.save({ try $0.archive(machine) }) else { return }
        onMissing()
    }
}
