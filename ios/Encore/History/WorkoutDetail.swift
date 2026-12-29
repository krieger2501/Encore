import SwiftUI
import TrainingCore
import TrainingStore

extension WorkoutLog {
    var minutes: Int? {
        workout.finishedAt.map { max(1, Int($0.timeIntervalSince(workout.startedAt) / 60)) }
    }
}

/// One finished workout with every set, compared with the time before.
struct WorkoutDetail: View {
    private struct Item: Identifiable {
        let id: UUID
        let exerciseID: String
        let load: String
        let sets: [(text: String, isBetter: Bool)]
        let result: SessionResult
        let exercise: WorkoutLog.Exercise
    }

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var log: WorkoutLog
    /// Cardio on the same day.
    let cardio: [CardioEntry]
    let onCardio: ((CardioEntry) -> Void)?

    @State private var items: [Item] = []
    @State private var edited: WorkoutLog.Exercise?
    @State private var isConfirmingRemoval = false

    init(log: WorkoutLog, cardio: [CardioEntry] = [], onCardio: ((CardioEntry) -> Void)? = nil) {
        _log = State(initialValue: log)
        self.cardio = cardio
        self.onCardio = onCardio
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(log.workout.name)
                    .textStyle(.display)
                    .lineLimit(2)
                    .minimumScaleFactor(0.5)
                    .accessibilityAddTraits(.isHeader)
                LoadedBar(results: items.map(\.result), countsHeld: countsHeld).padding(.horizontal, -Metrics.screenMargin)
                HStack(alignment: .top, spacing: 8) {
                    number("\(items.count { $0.result.isWin(countsHeld: countsHeld) })", countsHeld ? "held or better" : "better than before")
                    number(tonnesLabel(model.moved(in: log)), "moved")
                    if let minutes = log.minutes { number("\(minutes)", minutes == 1 ? "minute" : "minutes") }
                }
                VStack(spacing: 0) {
                    ForEach(items) { item in
                        if item.id != items.first?.id { Divider() }
                        row(item)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 4)
                .card()
                Hint(text: Text("Tap the numbers to correct a set."))
                if items.contains(where: { $0.sets.contains(where: \.isBetter) }) {
                    HStack(spacing: 8) {
                        RoundedRectangle(cornerRadius: Metrics.Radius.plate).fill(Palette.ink).frame(width: 16, height: 16)
                        Text("better than the time before").textStyle(.caption).foregroundStyle(Palette.quiet)
                    }
                }
                ForEach(cardio) { entry in
                    Button { onCardio?(entry) } label: {
                        HStack(spacing: 12) {
                            TwoLineLabel(title: Text(entry.kind.name), detail: Text(entry.load.summary))
                            Spacer(minLength: 0)
                            Text(verbatim: "\(entry.minutes) min").textStyle(.number).foregroundStyle(Palette.workText)
                        }
                        .padding(.horizontal, 16)
                        .frame(minHeight: Metrics.Height.row)
                        .card()
                    }
                    .buttonStyle(.plain)
                }
                Button("Delete workout", role: .destructive) { isConfirmingRemoval = true }
                    .textStyle(.headline)
                    .foregroundStyle(Palette.danger)
                    .frame(maxWidth: .infinity, minHeight: Metrics.Height.touch)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(Metrics.screenMargin)
        }
        .foregroundStyle(Palette.ink)
        .background(Palette.ground)
        .navigationTitle(log.workout.startedAt.longDay)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear(perform: load)
        .sheet(item: $edited, onDismiss: reload) { exercise in
            SetEditor(
                exercise: exercise, gym: model.setup.gyms.first { $0.id == log.workout.gymID }, day: log.workout.startedAt)
        }
        .confirmationDialog("Delete this workout?", isPresented: $isConfirmingRemoval, titleVisibility: .visible) {
            Button("Delete workout", role: .destructive) {
                if model.save({ try $0.discard(log.workout) }) {
                    model.deleted(log.id)
                    dismiss()
                }
            }
        } message: {
            Text("Its sets no longer count for your next weights.")
        }
    }

    @ViewBuilder
    private func row(_ item: Item) -> some View {
        // Many or long numbers need a line of their own.
        let layout = item.sets.count > 2 || item.sets.contains { $0.text.count > 2 }
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4)) : AnyLayout(HStackLayout(spacing: 12))
        layout {
            NavigationLink(value: ExercisePage(exerciseID: item.exerciseID)) {
                HStack(spacing: 12) {
                    ExerciseFigure(exerciseID: item.exerciseID).frame(width: 52, height: 45)
                    TwoLineLabel(title: Text(exerciseName(item.exerciseID)), detail: Text(item.load))
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .contentShape(.rect)
            }
            Button { edited = item.exercise } label: {
                HStack(spacing: 4) {
                    ForEach(item.sets.indices, id: \.self) { index in
                        let set = item.sets[index]
                        Text(set.text)
                            .textStyle(.plate)
                            .padding(.horizontal, 8)
                            .frame(minWidth: 36, minHeight: 32)
                            .background(
                                set.isBetter ? Palette.ink : Palette.ground, in: .rect(cornerRadius: Metrics.Radius.plate * 2))
                            .foregroundStyle(set.isBetter ? Palette.card : Palette.ink)
                    }
                }
                .frame(minHeight: Metrics.Height.touch)
                .contentShape(.rect)
                .accessibilityElement(children: .combine)
            }
            .accessibilityHint(Text("Change sets"))
            .accessibilityIdentifier("sets-\(item.exerciseID)")
            .fixedSize()
        }
        .buttonStyle(.plain)
        .padding(.vertical, 8)
        .frame(minHeight: Metrics.Height.row)
    }

    private func number(_ value: String, _ title: LocalizedStringKey) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value).textStyle(.numberTitle).lineLimit(1).minimumScaleFactor(0.6)
            Text(title).textStyle(.caption).foregroundStyle(Palette.quiet)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private var countsHeld: Bool { model.countsHeld(on: log.workout.startedAt) }

    private func load() {
        items = log.exercises.compactMap { exercise in
            guard let first = exercise.sets.first, let mark = SessionMark(exercise.sets.map(\.record)) else { return nil }
            let before = model.sets(before: log.workout.startedAt, like: exercise)
            let isSameLoad = Set(exercise.sets.map(\.load)).count == 1
            let definition = ExerciseCatalog.definition(id: first.exerciseID)
            return Item(
                id: exercise.id, exerciseID: first.exerciseID,
                load: isSameLoad ? definition?.label(for: mark.load) ?? mark.load.formatted : localized("Different weights"),
                sets: exercise.sets.enumerated().map { index, set in
                    let isBetter = before.indices.contains(index)
                        && (set.load, set.reps) > (before[index].load, before[index].reps)
                    return (isSameLoad ? "\(set.reps)" : setLabel(set.record, of: definition), isBetter)
                },
                result: SessionResult(today: mark, before: SessionMark(before)), exercise: exercise)
        }
    }

    private func reload() {
        if let new = model.read({ try $0.log(of: log.workout) }) { log = new }
        load()
    }
}

/// "5.2 t", or kilograms below a tonne
func tonnesLabel(_ kilograms: Double) -> String {
    guard kilograms >= 1000 else { return Weight.kilograms(kilograms.rounded()).formatted(in: .kilograms) }
    let tonnes = kilograms / 1000
    return tonnes.formatted(
        .number.precision(.fractionLength(tonnes >= 100 ? 0 : 1)).locale(AppLanguage.current.locale)) + " t"
}
