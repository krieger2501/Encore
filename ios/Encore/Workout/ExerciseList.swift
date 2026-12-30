import SwiftUI
import TrainingCore
import TrainingStore

/// All exercises of the running workout. The place to jump, and to change anything just for today: the number of sets, the
/// order, what is left out and what is new.
struct ExerciseList: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let log: WorkoutLog
    let currentID: UUID
    let gym: Gym
    let onPick: (WorkoutLog.Exercise) -> Void
    let onFinish: () -> Void

    @State private var isDiscarding = false
    @State private var isAdding = false

    /// More than any exercise needs.
    private static let mostSets = 10

    var body: some View {
        VStack(spacing: 0) {
            List {
                Section {
                    ForEach(log.exercises) { exercise in
                        row(exercise)
                            .swipeActions(edge: .trailing, allowsFullSwipe: false) { drop(exercise) }
                    }
                    .onMove(perform: move)
                } header: {
                    VStack(alignment: .leading, spacing: 16) {
                        CloseButton { dismiss() }
                        Text(log.workout.name)
                            .textStyle(.display)
                            .foregroundStyle(Palette.ink)
                            .lineLimit(1)
                            .minimumScaleFactor(0.5)
                            .accessibilityAddTraits(.isHeader)
                    }
                    .listHeader()
                }
                .listRowInsets(EdgeInsets(top: 0, leading: 16, bottom: 0, trailing: 8))
                .listRowSeparatorTint(Palette.ground)
                .listRowBackground(Palette.card)
                Section {
                    VStack(alignment: .leading, spacing: 12) {
                        addButton
                        Hint(text: Text("Everything here only counts for today. Swipe to delete, hold to move."))
                    }
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Rectangle().fill(.clear))
                }
            }
            .listSectionSpacing(12)
            .contentMargins(.horizontal, Metrics.screenMargin, for: .scrollContent)
            .contentMargins(.top, Metrics.screenMargin, for: .scrollContent)
            .scrollContentBackground(.hidden)
            .scrollIndicators(.hidden)
            VStack(spacing: 4) {
                Button("Finish workout", action: finish).buttonStyle(.quiet)
                Button("Discard workout", role: .destructive, action: discard).buttonStyle(.danger)
            }
            .padding(.horizontal, Metrics.screenMargin)
            .padding(.vertical, 8)
        }
        .foregroundStyle(Palette.ink)
        .background(Palette.ground)
        .sensoryFeedback(.selection, trigger: log.exercises.map(\.slot.sets))
        .sheet(isPresented: $isDiscarding) {
            DiscardSheet(sets: log.setCount, onSave: finish) {
                if model.save({ try $0.discard(log.workout) }) { dismiss() }
            }
        }
        .sheet(isPresented: $isAdding) {
            ExercisePicker(title: "Find an exercise", action: localized("Add for today"), near: log.exercises.last?.slot.exercise?.region) { exercise in
                let last = log.exercises.last?.slot
                let machine = model.setup.machines(for: exercise.id, in: gym.id).first
                model.save {
                    try $0.add(exercise.id, machineID: machine?.id, reps: RepLevel.usual(for: exercise).range, to: log.workout, after: last)
                }
            }
        }
    }

    private var addButton: some View {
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
    }

    // MARK: - Rows

    private func row(_ exercise: WorkoutLog.Exercise) -> some View {
        HStack(spacing: 8) {
            Button {
                onPick(exercise)
                dismiss()
            } label: {
                HStack(spacing: 12) {
                    plate(of: exercise)
                    TwoLineLabel(title: .hyphenated(exercise.slot.name), detail: Text(detail(of: exercise)))
                        .multilineTextAlignment(.leading)
                        .padding(.vertical, 8)
                    Spacer(minLength: 0)
                    if exercise.isDone, exercise.id != currentID {
                        Image(systemName: "checkmark").textStyle(.headline).padding(.trailing, 8).accessibilityLabel(Text("Done"))
                    }
                }
                .frame(minHeight: Metrics.Height.row)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("today-\(exercise.slot.exerciseID)")
            if exercise.id == currentID { steps(of: exercise) }
        }
    }

    /// Only the exercise on the screen can get another number of sets, so the list stays calm.
    private func steps(of exercise: WorkoutLog.Exercise) -> some View {
        let sets = max(exercise.slot.sets, exercise.sets.count)
        return ValueStepper(
            value: "\(sets)", lessLabel: Text("One set less"), moreLabel: Text("One set more"), width: 52,
            caption: sets == 1 ? Text("Set") : Text("Sets")
        ) {
            if sets > max(1, exercise.sets.count) { model.save { try $0.setSets(sets - 1, of: exercise.slot) } }
        } onMore: {
            if sets < Self.mostSets { model.save { try $0.setSets(sets + 1, of: exercise.slot) } }
        }
    }

    /// Exercises in turns hang on one line, like two plates on a chain.
    private func plate(of exercise: WorkoutLog.Exercise) -> some View {
        let group = log.group(of: exercise.id)
        return RoundedRectangle(cornerRadius: Metrics.Radius.plate)
            .fill(exercise.id == currentID ? Palette.pin : exercise.isDone ? Palette.ink : Palette.steel)
            .frame(width: 34, height: 14)
            .frame(maxHeight: .infinity)
            .background {
                VStack(spacing: 0) {
                    link(exercise.id != group.first?.id)
                    link(exercise.id != group.last?.id)
                }
            }
    }

    private func link(_ isShown: Bool) -> some View {
        Rectangle().fill(isShown ? Palette.darkSteel : .clear).frame(width: 4).frame(maxHeight: .infinity)
    }

    private func detail(of exercise: WorkoutLog.Exercise) -> String {
        let slot = exercise.slot
        guard !exercise.sets.isEmpty else {
            return log.group(of: exercise.id).count > 1 ? localized("\(slot.target), in turns") : slot.target
        }
        let sets = setList(exercise.sets.map(\.record), of: slot.exercise)
        return exercise.sets.count > slot.sets ? localized("\(sets) with an encore") : sets
    }

    // MARK: - Changes for today

    @ViewBuilder
    private func drop(_ exercise: WorkoutLog.Exercise) -> some View {
        if exercise.sets.isEmpty {
            Button("Delete", role: .destructive) { model.save { try $0.drop(exercise.slot) } }.tint(Palette.danger)
        } else if !exercise.isDone {
            // What was done stays, so nothing is deleted.
            Button("End here") { model.save { try $0.drop(exercise.slot) } }.tint(Palette.ink)
        }
    }

    private func move(from source: IndexSet, to destination: Int) {
        guard let index = source.first else { return }
        let target = destination > index ? destination - 1 : destination
        animate { _ = model.save { try $0.move(log.exercises[index].slot, to: target, in: log) } }
    }

    private func finish() {
        dismiss()
        onFinish()
    }

    /// Without any set there is nothing to lose.
    private func discard() {
        if log.setCount > 0 {
            isDiscarding = true
        } else if model.save({ try $0.discard(log.workout) }) {
            dismiss()
        }
    }
}

/// Giving up a workout does not have to mean losing it.
private struct DiscardSheet: View {
    @Environment(\.dismiss) private var dismiss
    let sets: Int
    let onSave: () -> Void
    let onDelete: () -> Void

    @State private var height: CGFloat = 320

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            (sets == 1 ? Text("What should happen to your set?") : Text("What should happen to your \(sets) sets?"))
                .textStyle(.title)
                .lineLimit(3)
                .minimumScaleFactor(0.6)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .padding(.bottom, 12)
            Button("Save and finish", action: onSave).buttonStyle(.primary)
            Button("Keep training") { dismiss() }.buttonStyle(.outlined)
            Button("Delete everything", role: .destructive, action: onDelete).buttonStyle(.danger)
        }
        .foregroundStyle(Palette.ink)
        .padding(.horizontal, Metrics.screenMargin)
        .padding(.top, 24)
        .onGeometryChange(for: CGFloat.self, of: \.size.height) { height = $0 + 16 }
        .frame(maxHeight: .infinity, alignment: .top)
        .presentationDetents([.height(height)])
        .presentationBackground(Palette.ground)
    }
}
