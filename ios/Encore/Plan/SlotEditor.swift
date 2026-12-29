import SwiftUI
import TrainingCore
import TrainingStore

/// Sets, repetitions, rest and partner of one exercise in the plan.
struct SlotEditor: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State var slot: PlanSlot
    let dayName: String
    /// The exercises around it, if there are any.
    let next: PlanSlot?
    let previous: PlanSlot?
    @State private var isSwapping = false
    @State private var isWritingNote = false

    private var isTimed: Bool { slot.exercise?.isTimed == true }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Button { dismiss() } label: { Text("Cancel").chip() }.buttonStyle(.plain)
                    Spacer(minLength: 12)
                    Text(dayName).textStyle(.body).foregroundStyle(Palette.quiet).lineLimit(1)
                }
                HStack(spacing: 12) {
                    Text(slot.name).textStyle(.title).lineLimit(3).minimumScaleFactor(0.6).accessibilityAddTraits(.isHeader)
                    Spacer(minLength: 0)
                    ExerciseFigure(exerciseID: slot.exerciseID).frame(width: 120, height: 100)
                }
                VStack(spacing: 0) {
                    line("Sets", nil, "\(slot.sets)", id: "sets") { slot.sets = min(10, max(1, slot.sets + $0)) }
                    if !isTimed {
                        Divider()
                        line("Repetitions", Text("From"), "\(slot.minReps)", id: "from") {
                            slot.minReps = min(slot.maxReps, max(1, slot.minReps + $0))
                        }
                        Divider()
                        line("Repetitions", Text("Up to, then more weight"), "\(slot.maxReps)", id: "to") {
                            slot.maxReps = min(50, max(slot.minReps, slot.maxReps + $0))
                        }
                    }
                    Divider()
                    line("Rest", restDetail, clockLabel(rest), id: "rest") { slot.restSeconds = min(600, max(15, rest + 15 * $0)) }
                }
                .padding(.leading, 16)
                .padding(.trailing, 8)
                .card()
                if slot.restSeconds != nil {
                    Button { slot.restSeconds = nil } label: {
                        Text("Back to the usual rest of \(clockLabel(usualRest))")
                            .textStyle(.body)
                            .underline()
                            .frame(minHeight: Metrics.Height.touch)
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                }
                VStack(spacing: 0) {
                    if let next {
                        Toggle(isOn: $slot.pairsWithNext) {
                            TwoLineLabel(title: Text("In turns with \(next.name)"), detail: Text("One set each, then the rest"))
                        }
                        .padding(.vertical, 12)
                        Divider()
                    }
                    Button { isWritingNote = true } label: {
                        HStack {
                            TwoLineLabel(
                                title: Text("Note"), detail: Text(model.setup.notes[slot.exerciseID]?.text ?? localized("Nothing yet")))
                            Spacer(minLength: 0)
                            Image(systemName: "chevron.right").textStyle(.caption).foregroundStyle(Palette.darkSteel)
                        }
                        .padding(.vertical, 12)
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("slot-note")
                }
                .padding(.horizontal, 16)
                .card()
                HStack(spacing: 8) {
                    Button("Swap exercise") { isSwapping = true }.buttonStyle(.outlined)
                    Button("Remove", role: .destructive, action: remove)
                        .textStyle(.headline)
                        .foregroundStyle(Palette.danger)
                        .frame(maxWidth: .infinity, minHeight: Metrics.Height.primary)
                }
            }
            .padding(Metrics.screenMargin)
        }
        .foregroundStyle(Palette.ink)
        .background(Palette.ground)
        .safeAreaInset(edge: .bottom) {
            Button("Save") {
                if model.save({ try $0.update(slot) }) { dismiss() }
            }
            .buttonStyle(.primary)
            .padding(.horizontal, Metrics.screenMargin)
            .padding(.vertical, 12)
            .background(Palette.ground)
        }
        .sensoryFeedback(.selection, trigger: slot)
        .sheet(isPresented: $isSwapping) {
            ExercisePicker(title: "Swap exercise", replacing: slot.exercise) { slot.exerciseID = $0.id }
        }
        .sheet(isPresented: $isWritingNote) { if let exercise = slot.exercise { NoteSheet(exercise: exercise, machine: nil) } }
        // Smaller sheets float above the edge and only dock when pulled up.
        .presentationDetents([.large])
        .presentationBackground(Palette.ground)
    }

    private var isInTurns: Bool { slot.pairsWithNext || previous?.pairsWithNext == true }
    private var usualRest: Int { model.rest(of: slot.exerciseID, own: nil, isInTurns: isInTurns) }
    private var rest: Int { slot.restSeconds ?? usualRest }

    private var restDetail: Text {
        isInTurns ? Text("After both exercises") : slot.restSeconds == nil ? Text("Fits the exercise") : Text("Your own")
    }

    private func line(
        _ title: LocalizedStringKey, _ detail: Text?, _ value: String, id: String, onChange: @escaping (Int) -> Void
    ) -> some View {
        HStack(spacing: 8) {
            TwoLineLabel(title: Text(title), detail: detail)
            Spacer(minLength: 0)
            ValueStepper(value: value, onLess: { onChange(-1) }, onMore: { onChange(1) })
        }
        .padding(.vertical, 12)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(id)
    }

    private func remove() {
        if model.save({ try $0.delete(slot) }) { dismiss() }
    }
}
