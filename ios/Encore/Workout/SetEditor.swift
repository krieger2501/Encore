import SwiftUI
import TrainingCore
import TrainingStore

/// Corrects the sets of one exercise, today or long after the workout. Nothing changes before "Save".
struct SetEditor: View {
    private struct Draft: Identifiable, Equatable {
        /// `nil` for a set that was forgotten.
        let entry: SetEntry?
        var record: SetRecord
        let id: UUID
    }

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let exercise: WorkoutLog.Exercise
    let gym: Gym?
    let day: Date
    /// The set to start with, otherwise the first one.
    var selected: SetEntry.ID?

    @State private var drafts: [Draft] = []
    @State private var selectedID: UUID?

    private var exerciseID: String { exercise.sets.first?.exerciseID ?? exercise.slot.exerciseID }
    private var definition: ExerciseDefinition? { ExerciseCatalog.definition(id: exerciseID) }
    private var index: Int? { drafts.firstIndex { $0.id == selectedID } }

    private var loading: Loading? {
        guard let definition else { return nil }
        let machine = model.setup.machines.first { $0.id == exercise.sets.first?.machineID }
        return Loading(exercise: definition, machine: machine, equipment: gym?.equipment ?? .init())
    }
    private var ladder: LoadLadder? { loading?.ladder }
    private var unit: WeightUnit { loading?.unit ?? .current }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Button { dismiss() } label: { Text("Cancel").chip() }.buttonStyle(.plain)
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(day.longDay).textStyle(.caption).foregroundStyle(Palette.quiet)
                    Text(exerciseName(exerciseID))
                        .textStyle(.title)
                        .lineLimit(2)
                        .minimumScaleFactor(0.55)
                        .accessibilityAddTraits(.isHeader)
                }
                Spacer(minLength: 0)
                ExerciseFigure(exerciseID: exerciseID).frame(width: 84, height: 70)
            }
            VStack(alignment: .leading, spacing: 12) {
                ScrollView(.horizontal) {
                    HStack(spacing: 8) {
                        ForEach(drafts) { draft in
                            Button { selectedID = draft.id } label: {
                                Text(setLabel(draft.record, of: definition, in: unit))
                                    .textStyle(.headline)
                                    .padding(.horizontal, 12)
                                    .frame(minHeight: Metrics.Height.touch)
                                    .background(
                                        draft.id == selectedID ? Palette.ink : Palette.ground,
                                        in: .rect(cornerRadius: Metrics.Radius.control))
                                    .foregroundStyle(draft.id == selectedID ? Palette.card : Palette.ink)
                            }
                            .accessibilityAddTraits(draft.id == selectedID ? .isSelected : [])
                        }
                        Button(action: add) {
                            Image(systemName: "plus")
                                .textStyle(.headline)
                                .frame(minWidth: Metrics.Height.touch, minHeight: Metrics.Height.touch)
                                .background(Palette.ground, in: .rect(cornerRadius: Metrics.Radius.control))
                        }
                        .accessibilityLabel(Text("Add a set"))
                    }
                    .buttonStyle(.plain)
                }
                .scrollIndicators(.hidden)
                if let index {
                    let record = drafts[index].record
                    Divider()
                    stepper(
                        record.load.number(in: unit), unit.label, less: Text("Lighter"), more: Text("Heavier"),
                        { drafts[index].record.load = ladder?.previous(before: record.load) ?? record.load },
                        { drafts[index].record.load = ladder?.next(after: record.load) ?? record.load })
                    Divider()
                    stepper(
                        "\(record.reps)", definition?.countUnit ?? localized("reps"),
                        less: definition?.isTimed == true ? Text("Shorter") : Text("One rep less"),
                        more: definition?.isTimed == true ? Text("Longer") : Text("One rep more"),
                        { drafts[index].record.reps = definition?.count(before: record.reps) ?? max(1, record.reps - 1) },
                        { drafts[index].record.reps = definition?.count(after: record.reps) ?? min(99, record.reps + 1) })
                }
            }
            .padding(16)
            .card()
            Text("Suggestions, records and goals follow along. Your crew only sees the total.")
                .textStyle(.body)
                .foregroundStyle(Palette.quiet)
            Spacer(minLength: 0)
            Button("Save", action: save).buttonStyle(.primary)
            Button("Delete set", role: .destructive, action: remove)
                .textStyle(.headline)
                .foregroundStyle(Palette.danger)
                .frame(maxWidth: .infinity, minHeight: Metrics.Height.touch)
                .disabled(index == nil)
        }
        .foregroundStyle(Palette.ink)
        .padding(.horizontal, Metrics.screenMargin)
        .padding(.vertical, 16)
        .background(Palette.ground)
        .sensoryFeedback(.selection, trigger: drafts)
        .onAppear {
            guard drafts.isEmpty else { return }
            drafts = exercise.sets.map { Draft(entry: $0, record: $0.record, id: $0.id) }
            selectedID = selected ?? drafts.first?.id
        }
    }

    private func stepper(
        _ value: String, _ unit: String, less: Text, more: Text, _ onLess: @escaping () -> Void, _ onMore: @escaping () -> Void
    ) -> some View {
        HStack {
            RoundStepButton(systemImage: "minus", label: less, isOnDark: false, action: onLess)
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(value).textStyle(.numberLarge).contentTransition(.numericText())
                Text(unit).textStyle(.number).foregroundStyle(Palette.quiet)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .frame(maxWidth: .infinity)
            RoundStepButton(systemImage: "plus", label: more, isOnDark: false, action: onMore)
        }
    }

    private func add() {
        let new = Draft(entry: nil, record: drafts.last?.record ?? SetRecord(load: .zero, reps: 8), id: UUID())
        drafts.append(new)
        selectedID = new.id
    }

    private func remove() {
        guard let index else { return }
        drafts.remove(at: index)
        selectedID = drafts.isEmpty ? nil : drafts[min(index, drafts.count - 1)].id
    }

    private func save() {
        let kept = Set(drafts.compactMap { $0.entry?.id })
        let isSaved = model.save { store in
            for draft in drafts where draft.entry == nil { try store.add(draft.record, to: exercise) }
            for draft in drafts {
                guard var entry = draft.entry, entry.record != draft.record else { continue }
                (entry.load, entry.reps) = (draft.record.load, draft.record.reps)
                try store.update(entry)
            }
            for entry in exercise.sets where !kept.contains(entry.id) { try store.delete(entry) }
        }
        if isSaved { dismiss() }
    }
}
