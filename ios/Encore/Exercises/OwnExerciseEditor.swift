import SwiftUI
import TrainingCore
import TrainingStore

/// An exercise that is being added or changed.
struct OwnExerciseDraft: Identifiable {
    var id = "own-" + UUID().uuidString.lowercased()
    var name: String
    var equipment = Equipment.barbell
    var direct: Set<Muscle> = []
    var indirect: Set<Muscle> = []
    var isTimed = false
    var isOneSided = false
    /// `nil` until somebody chose one. The closest exercise stands in for it.
    var figure: String?
    var createdAt = Date.now
    /// Only a new one goes straight into the plan or the workout.
    var isNew = true

    init(name: String) {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        self.name = name.prefix(1).uppercased() + name.dropFirst()
    }

    init(_ exercise: OwnExercise) {
        (id, name, equipment) = (exercise.id, exercise.name, exercise.equipment)
        (direct, indirect) = (Set(exercise.direct), Set(exercise.indirect))
        (isTimed, isOneSided, figure, createdAt) = (exercise.isTimed, exercise.isOneSided, exercise.figure, exercise.createdAt)
        isNew = false
    }

    var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

    /// Exercises that look alike: the same muscles, and first those with the same equipment.
    var lookalikes: [ExerciseDefinition] {
        let own = ExerciseDefinition(
            ownID: id, name: name, equipment: equipment, direct: direct, indirect: indirect, isTimed: isTimed, isOneSided: isOneSided,
            figure: "")
        let close = ExerciseCatalog.alternatives(to: own)
        return close.filter { $0.equipment == equipment } + close.filter { $0.equipment != equipment }
    }

    var shownFigure: String { figure ?? lookalikes.first?.id ?? "barbell-squat" }

    var exercise: OwnExercise {
        func sorted(_ muscles: Set<Muscle>) -> [Muscle] { Muscle.allCases.filter(muscles.contains) }
        return OwnExercise(
            id: id, name: trimmedName, equipment: equipment, direct: sorted(direct), indirect: sorted(indirect.subtracting(direct)),
            isTimed: isTimed, isOneSided: isOneSided, figure: shownFigure, createdAt: createdAt)
    }
}

/// Two questions about an own exercise: what works, and with what. The rest is set to what is usual.
struct OwnExerciseEditor: View {
    private enum Page: Hashable {
        case equipment, picture
    }

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State var draft: OwnExerciseDraft
    /// "Add to Torso B"
    var action: String?
    let onSave: (ExerciseDefinition) -> Void

    @State private var path: [Page] = []

    var body: some View {
        NavigationStack(path: $path) {
            page(isReady: !draft.direct.isEmpty, title: localized("Continue"), action: { path.append(.equipment) }) { muscles }
                .navigationTitle(Text("\(1) of \(2)"))
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                }
                .navigationDestination(for: Page.self) { page in
                    switch page {
                    case .equipment:
                        self.page(isReady: !draft.trimmedName.isEmpty, title: draft.isNew ? action ?? localized("Save exercise") : localized("Save exercise"), action: save) { equipment }
                            .navigationTitle(Text("\(2) of \(2)"))
                    case .picture: PicturePage(draft: $draft) { path.removeLast() }
                    }
                }
        }
        .foregroundStyle(Palette.ink)
    }

    private func page(
        isReady: Bool, title: String, action: @escaping () -> Void, @ViewBuilder content: () -> some View
    ) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) { content() }.padding(Metrics.screenMargin)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Palette.ground)
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) {
            Button(title, action: action)
                .buttonStyle(.primary)
                .disabled(!isReady)
                .accessibilityIdentifier("continue")
                .padding(.horizontal, Metrics.screenMargin)
                .padding(.vertical, 12)
                .background(Palette.ground)
        }
    }

    @ViewBuilder
    private var muscles: some View {
        StepHeader(title: "What works in “\(draft.trimmedName)”?", text: "Tap once: works fully. Twice: helps.")
        MusclePicker(direct: $draft.direct, indirect: $draft.indirect)
            .frame(maxHeight: 340)
            .padding(12)
            .frame(maxWidth: .infinity)
            .card()
        Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 12, verticalSpacing: 8) {
            legend("Fully", Palette.work, draft.direct, none: localized("Nothing yet"))
            legend("Helps", Palette.workLight, draft.indirect, none: localized("Nothing"))
        }
    }

    private func legend(_ title: LocalizedStringKey, _ color: Color, _ muscles: Set<Muscle>, none: String) -> some View {
        GridRow {
            HStack(spacing: 8) {
                RoundedRectangle(cornerRadius: Metrics.Radius.plate).fill(color).frame(width: 16, height: 16)
                Text(title).textStyle(.body)
            }
            Text(muscles.isEmpty ? none : Muscle.allCases.filter(muscles.contains).map(\.name).joined(separator: ", "))
                .textStyle(.headline)
        }
    }

    @ViewBuilder
    private var equipment: some View {
        StepHeader(title: "What do you do it with?")
        ChipGrid(
            options: [Equipment.barbell, .dumbbell, .ezBar, .machine, .cable, .bodyWeight].map { ($0, $0.name) },
            selection: $draft.equipment)
        HStack(spacing: 12) {
            ExerciseFigure(exerciseID: draft.shownFigure, isOnDark: true).frame(width: 140, height: 116)
            VStack(alignment: .leading, spacing: 8) {
                TextField("Name", text: $draft.name, axis: .vertical)
                    .textStyle(.headline)
                    .lineLimit(1...3)
                    .accessibilityIdentifier("own-name")
                Text("This is how it looks in the app").textStyle(.caption).foregroundStyle(Palette.steel)
                Button { path.append(.picture) } label: { Text("Change picture").frame(maxWidth: .infinity).darkChip() }.buttonStyle(.plain)
            }
        }
        .foregroundStyle(Palette.card)
        .padding(16)
        .background(Palette.ink, in: .rect(cornerRadius: Metrics.Radius.card))
        .environment(\.colorScheme, .dark)
        Text("What counts").textStyle(.section).accessibilityAddTraits(.isHeader)
        SegmentBar(options: [(false, localized("Repetitions")), (true, localized("Seconds"))], selection: $draft.isTimed)
        Toggle(isOn: $draft.isOneSided) {
            TwoLineLabel(title: Text("Each side on its own"), detail: Text("Left and right together are one set."))
        }
        .padding(16)
        .card()
    }

    private func save() {
        let exercise = draft.exercise
        guard model.save({ try $0.save(exercise) }) else { return }
        dismiss()
        onSave(exercise.definition)
    }
}

/// The figure of a built-in exercise stands in for the own one.
private struct PicturePage: View {
    @Binding var draft: OwnExerciseDraft
    let onDone: () -> Void
    @State private var picked: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                StepHeader(title: "What comes closest?")
                LazyVGrid(columns: Array(repeating: GridItem(spacing: 8), count: 3), spacing: 8) {
                    ForEach(draft.lookalikes.prefix(18)) { exercise in
                        let isOn = exercise.id == picked ?? draft.shownFigure
                        Button { picked = exercise.id } label: {
                            ExerciseFigure(exerciseID: exercise.id)
                                .frame(maxWidth: .infinity)
                                .frame(height: 92)
                                .padding(4)
                                .card()
                                .overlay {
                                    RoundedRectangle(cornerRadius: Metrics.Radius.card)
                                        .strokeBorder(isOn ? Palette.ink : .clear, lineWidth: Metrics.selectionLine)
                                }
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(Text(exercise.localizedName))
                        .accessibilityAddTraits(isOn ? .isSelected : [])
                    }
                }
            }
            .padding(Metrics.screenMargin)
        }
        .background(Palette.ground)
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) {
            Button("Take this picture") {
                draft.figure = picked ?? draft.shownFigure
                onDone()
            }
            .buttonStyle(.primary)
            .padding(.horizontal, Metrics.screenMargin)
            .padding(.vertical, 12)
            .background(Palette.ground)
        }
    }
}
