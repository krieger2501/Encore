import SwiftUI
import TrainingCore
import TrainingStore

/// Sets, repetitions and partner of one exercise in the plan. Rest and weight follow from the exercise.
struct SlotEditor: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State var slot: PlanSlot
    let dayName: String
    /// The exercise behind it, if there is one.
    let next: PlanSlot?
    @State private var isSwapping = false
    @State private var isWritingNote = false

    private var isTimed: Bool { slot.exercise?.isTimed == true }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    CloseButton(kind: .cancel) { dismiss() }
                    Spacer(minLength: 12)
                    Text(dayName).textStyle(.body).foregroundStyle(Palette.quiet).lineLimit(1)
                }
                HStack(spacing: 12) {
                    Text.hyphenated(slot.name).textStyle(.title).lineLimit(3).minimumScaleFactor(0.6).accessibilityAddTraits(.isHeader)
                    Spacer(minLength: 0)
                    ExerciseFigure(exerciseID: slot.exerciseID).frame(width: 120, height: 100)
                }
                HStack(spacing: 8) {
                    Text("Sets").textStyle(.headline)
                    Spacer(minLength: 0)
                    ValueStepper(value: "\(slot.sets)") { slot.sets = max(1, slot.sets - 1) } onMore: { slot.sets = min(10, slot.sets + 1) }
                }
                .padding(.vertical, 12)
                .padding(.leading, 16)
                .padding(.trailing, 8)
                .card()
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("sets")
                if !isTimed {
                    VStack(alignment: .leading, spacing: 8) {
                        SectionTitle("Repetitions")
                        LevelBar(range: $slot.reps)
                        Hint(text: Text("Encore picks one, you can change it. It takes care of the weight by itself."))
                    }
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
                            Chevron()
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
                        .buttonStyle(.danger)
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

    private func remove() {
        if model.save({ try $0.delete(slot) }) { dismiss() }
    }
}

/// Heavy, medium or light: one choice instead of two numbers.
private struct LevelBar: View {
    @Binding var range: ClosedRange<Int>

    var body: some View {
        let chosen = RepLevel(closestTo: range)
        HStack(spacing: 4) {
            ForEach(RepLevel.allCases, id: \.self) { level in
                let isOn = level == chosen
                Button { range = level.range } label: {
                    VStack(spacing: 0) {
                        Text(level.name).textStyle(.headline)
                        Text(level.label).textStyle(.plate).foregroundStyle(isOn ? Palette.onInkQuiet : Palette.ink)
                    }
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .frame(maxWidth: .infinity, minHeight: Metrics.Height.row)
                    .background(isOn ? Palette.ink : .clear, in: .rect(cornerRadius: Metrics.Radius.control))
                    .foregroundStyle(isOn ? Palette.onInk : Palette.ink)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(isOn ? [.isButton, .isSelected] : .isButton)
                .accessibilityIdentifier("level-\(level.rawValue)")
            }
        }
        .padding(4)
        .background(Palette.track, in: .rect(cornerRadius: Metrics.Radius.group))
    }
}

extension RepLevel {
    var name: String {
        switch self {
        case .heavy: localized("Heavy")
        case .medium: localized("Medium")
        case .light: localized("Light")
        }
    }

    /// "5–8"
    var label: String { "\(range.lowerBound)–\(range.upperBound)" }
}
