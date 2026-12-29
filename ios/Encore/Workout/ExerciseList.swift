import SwiftUI
import TrainingCore
import TrainingStore

/// All exercises of the running workout. The place to jump, add one, finish or give up.
struct ExerciseList: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let log: WorkoutLog
    let currentID: UUID
    let gym: Gym
    let onPick: (WorkoutLog.Exercise) -> Void
    let onFinish: () -> Void

    @State private var isConfirmingDiscard = false
    @State private var isAdding = false

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Button { dismiss() } label: { Text("Done").chip() }.buttonStyle(.plain)
                    Text(log.workout.name)
                        .textStyle(.display)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .accessibilityAddTraits(.isHeader)
                    VStack(spacing: 0) {
                        ForEach(log.exercises.indices, id: \.self) { index in
                            if index > 0 {
                                if log.exercises[index - 1].slot.pairsWithNext { PairDivider() } else { Divider() }
                            }
                            row(log.exercises[index])
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 4)
                    .card()
                    Button { isAdding = true } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "plus").imageScale(.small)
                            Text("Add exercise")
                        }
                        .textStyle(.headline)
                        .frame(maxWidth: .infinity, minHeight: Metrics.Height.row)
                        .overlay {
                            RoundedRectangle(cornerRadius: Metrics.Radius.card)
                                .strokeBorder(Palette.darkSteel, style: StrokeStyle(lineWidth: 2, dash: [6, 6]))
                        }
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    if !log.isFree {
                        Hint(text: Text("Only counts for today. Afterwards Encore asks if it should join the plan."))
                    }
                }
                .padding(Metrics.screenMargin)
            }
            .scrollIndicators(.hidden)
            VStack(spacing: 4) {
                Button("Finish workout") {
                    dismiss()
                    onFinish()
                }
                .buttonStyle(.quiet)
                Button("Discard workout", role: .destructive) { isConfirmingDiscard = true }
                    .textStyle(.headline)
                    .foregroundStyle(Palette.danger)
                    .frame(maxWidth: .infinity, minHeight: Metrics.Height.touch)
            }
            .padding(.horizontal, Metrics.screenMargin)
            .padding(.vertical, 8)
        }
        .foregroundStyle(Palette.ink)
        .background(Palette.ground)
        .confirmationDialog("Discard this workout?", isPresented: $isConfirmingDiscard, titleVisibility: .visible) {
            Button("Discard workout", role: .destructive) {
                model.save { try $0.discard(log.workout) }
                dismiss()
            }
        } message: {
            Text("All sets of today are deleted.")
        }
        .sheet(isPresented: $isAdding) {
            ExercisePicker(title: "Find an exercise", action: localized("Add for today"), near: log.exercises.last?.slot.exercise?.region) { exercise in
                let last = log.exercises.last?.slot
                let machine = model.setup.machines(for: exercise.id, in: gym.id).first
                model.save { try $0.add(exercise.id, machineID: machine?.id, to: log.workout, after: last) }
            }
        }
    }

    private func row(_ exercise: WorkoutLog.Exercise) -> some View {
        HStack(spacing: 8) {
            Button {
                onPick(exercise)
                dismiss()
            } label: {
                HStack(spacing: 12) {
                    plate(of: exercise).frame(width: 34)
                    TwoLineLabel(title: Text(exercise.slot.name), detail: Text(detail(of: exercise)))
                        .multilineTextAlignment(.leading)
                    Spacer(minLength: 0)
                    if exercise.isDone { Image(systemName: "checkmark").textStyle(.headline) }
                }
                .padding(.vertical, 8)
                .frame(minHeight: Metrics.Height.row)
                .contentShape(.rect)
            }
            .accessibilityIdentifier("today-\(exercise.slot.exerciseID)")
            if exercise.slot.isExtra, exercise.sets.isEmpty {
                Button { model.save { try $0.remove(exercise.slot) } } label: {
                    Image(systemName: "xmark")
                        .textStyle(.headline)
                        .frame(width: Metrics.Height.touch, height: Metrics.Height.touch)
                        .contentShape(.rect)
                }
                .accessibilityLabel(Text("Remove \(exercise.slot.name)"))
            }
        }
        .buttonStyle(.plain)
    }

    private func plate(of exercise: WorkoutLog.Exercise) -> some View {
        RoundedRectangle(cornerRadius: Metrics.Radius.plate)
            .fill(exercise.id == currentID ? Palette.pin : exercise.isDone ? Palette.ink : Palette.steel)
            .frame(height: 14)
    }

    private func detail(of exercise: WorkoutLog.Exercise) -> String {
        let slot = exercise.slot
        guard !exercise.sets.isEmpty else { return slot.target }
        let sets = setList(exercise.sets.map(\.record), of: slot.exercise)
        return exercise.sets.count > slot.sets ? localized("\(sets) with an encore") : sets
    }
}
