import SwiftUI
import TrainingStore

/// All exercises of the running workout. The place to jump, finish or give up.
struct ExerciseList: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let log: WorkoutLog
    let currentID: UUID
    let onPick: (WorkoutLog.Exercise) -> Void
    let onFinish: () -> Void

    @State private var isConfirmingDiscard = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(log.exercises) { exercise in
                        Button {
                            onPick(exercise)
                            dismiss()
                        } label: {
                            HStack(spacing: 12) {
                                RhythmPlate(isCurrent: exercise.id == currentID, isRest: !exercise.isDone)
                                    .frame(width: 34)
                                VStack(alignment: .leading, spacing: 2) {
                                    TwoLineLabel(title: Text(exercise.slot.name), detail: Text(detail(of: exercise)))
                                    if log.group(of: exercise.id).count > 1 { PairLabel().foregroundStyle(Palette.quiet) }
                                }
                                Spacer(minLength: 0)
                                if exercise.isDone { Image(systemName: "checkmark").textStyle(.headline) }
                            }
                        }
                    }
                }
                Section {
                    Button("Finish workout", systemImage: "flag.checkered") {
                        dismiss()
                        onFinish()
                    }
                    Button("Discard workout", systemImage: "trash", role: .destructive) { isConfirmingDiscard = true }
                }
                .textStyle(.headline)
            }
            .groundedList()
            .navigationTitle(log.workout.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Done") { dismiss() } }
            }
            .confirmationDialog("Discard this workout?", isPresented: $isConfirmingDiscard, titleVisibility: .visible) {
                Button("Discard workout", role: .destructive) {
                    RestAlarm.cancel()
                    model.save { try $0.discard(log.workout) }
                    dismiss()
                }
            } message: {
                Text("All sets of today are deleted.")
            }
        }
    }

    private func detail(of exercise: WorkoutLog.Exercise) -> String {
        if exercise.sets.isEmpty {
            let slot = exercise.slot
            return targetLabel(sets: slot.sets, minReps: slot.minReps, maxReps: slot.maxReps)
        }
        return exercise.sets.map { "\($0.load.number) × \($0.reps)" }.joined(separator: ", ")
    }
}
