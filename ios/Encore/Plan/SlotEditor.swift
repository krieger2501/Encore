import SwiftUI
import TrainingCore
import TrainingStore

/// Sets, repetitions and the exercise itself.
struct SlotEditor: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State var slot: PlanSlot
    /// The exercise behind it, if there is one.
    let next: PlanSlot?
    @State private var isSwapping = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Stepper(value: $slot.sets, in: 1...10) { value("Sets", slot.sets) }
                    Stepper(value: $slot.minReps, in: 1...slot.maxReps) { value("Reps from", slot.minReps) }
                    Stepper(value: $slot.maxReps, in: slot.minReps...50) { value("Reps to", slot.maxReps) }
                } footer: {
                    Hint(text: Text("Reach the upper number in every set, and more weight is next."))
                }
                if let next {
                    Section {
                        Toggle(isOn: $slot.pairsWithNext) {
                            TwoLineLabel(title: Text("In turns with the next one"), detail: Text(next.name))
                        }
                    } footer: {
                        Hint(text: Text("One set of each, then the rest. Saves time with small muscles that do not tire each other."))
                    }
                }
                Section {
                    Button("Swap exercise", systemImage: "arrow.left.arrow.right") { isSwapping = true }
                        .textStyle(.headline)
                }
            }
            .groundedList()
            .safeAreaInset(edge: .bottom) {
                Button("Save") {
                    if model.save({ try $0.update(slot) }) { dismiss() }
                }
                .buttonStyle(.primary)
                .padding(Metrics.screenMargin)
            }
            .navigationTitle(slot.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
            .sheet(isPresented: $isSwapping) {
                ExercisePicker(title: "Swap exercise", replacing: slot.exercise) { slot.exerciseID = $0.id }
            }
        }
        .presentationDetents([.fraction(0.7), .large])
        .presentationBackground(Palette.ground)
    }

    private func value(_ title: LocalizedStringKey, _ number: Int) -> some View {
        HStack {
            Text(title).textStyle(.body)
            Spacer()
            Text(number, format: .number).textStyle(.number)
        }
    }
}
