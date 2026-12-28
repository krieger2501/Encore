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
                Section {
                    Toggle(isOn: hasOwnRest) {
                        TwoLineLabel(title: Text("Own rest"), detail: Text("Otherwise \(clockLabel(usualRest))"))
                    }
                    if let rest = slot.restSeconds {
                        Stepper {
                            HStack {
                                Text("Rest").textStyle(.body)
                                Spacer()
                                Text(clockLabel(rest)).textStyle(.number).monospacedDigit()
                            }
                        } onIncrement: {
                            slot.restSeconds = min(600, rest + 15)
                        } onDecrement: {
                            slot.restSeconds = max(15, rest - 15)
                        }
                    }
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
        // Smaller sheets float above the edge and only dock when pulled up.
        .presentationDetents([.large])
        .presentationBackground(Palette.ground)
    }

    private var usualRest: Int {
        model.rest(of: slot.exerciseID, own: nil, isInTurns: slot.pairsWithNext)
    }

    private var hasOwnRest: Binding<Bool> {
        Binding { slot.restSeconds != nil } set: { slot.restSeconds = $0 ? usualRest : nil }
    }

    private func value(_ title: LocalizedStringKey, _ number: Int) -> some View {
        HStack {
            Text(title).textStyle(.body)
            Spacer()
            Text(number, format: .number).textStyle(.number)
        }
    }
}
