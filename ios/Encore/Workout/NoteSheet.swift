import SwiftUI
import TrainingCore
import TrainingStore

/// What should be there again next time: how this machine is set up, and a note for the exercise.
struct NoteSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let exercise: ExerciseDefinition
    let machine: Machine?

    @State private var setup = ""
    @State private var text = ""
    @State private var isOnce = true
    @State private var isLoaded = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Button { dismiss() } label: { Text("Cancel").darkChip() }.buttonStyle(.plain)
                Spacer(minLength: 12)
                Text(exercise.localizedName).textStyle(.body).foregroundStyle(Palette.steel).lineLimit(1)
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text("What do you want to remember?")
                        .textStyle(.title)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                    if let machine {
                        field("Settings on this machine", prompt: "Seat 4, narrow grip", $setup).accessibilityIdentifier("machine-setup")
                        hint(Text("Always there when you train on “\(machine.name)”.")).padding(.bottom, 12)
                    }
                    field("Note for the exercise", prompt: "Elbows closer", $text).accessibilityIdentifier("note")
                    SegmentBar(
                        options: [(true, localized("Only next time")), (false, localized("Always"))], selection: $isOnce, isOnDark: true)
                    hint(isOnce ? Text("After that it disappears on its own.") : Text("In every gym, until you delete it."))
                }
            }
            .scrollIndicators(.hidden)
            Button("Save", action: save).buttonStyle(.training)
        }
        .padding(.horizontal, Metrics.screenMargin)
        .padding(.vertical, 16)
        .trainingScreen()
        .onAppear {
            guard !isLoaded else { return }
            isLoaded = true
            setup = machine?.setup ?? ""
            guard let note = model.setup.notes[exercise.id] else { return }
            (text, isOnce) = (note.text, note.isOnce)
        }
    }

    private func field(_ title: LocalizedStringKey, prompt: LocalizedStringKey, _ value: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).textStyle(.caption).foregroundStyle(Palette.steel)
            TextField(text: value, prompt: Text(prompt).foregroundStyle(Palette.quiet), axis: .vertical) { Text(title) }
                .textStyle(.headline)
                .lineLimit(1...3)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(Palette.raised, in: .rect(cornerRadius: Metrics.Radius.card))
    }

    private func hint(_ text: Text) -> some View {
        text.textStyle(.caption).foregroundStyle(Palette.steel).fixedSize(horizontal: false, vertical: true)
    }

    private func save() {
        let (setup, text) = (setup.trimmingCharacters(in: .whitespacesAndNewlines), text.trimmingCharacters(in: .whitespacesAndNewlines))
        let old = model.setup.notes[exercise.id]
        let isSaved = model.save { store in
            if var machine, machine.setup != setup {
                machine.setup = setup
                try store.save(machine)
            }
            // An unchanged note keeps its date, otherwise it would hide until the next workout.
            guard text != old?.text ?? "" || !text.isEmpty && isOnce != old?.isOnce else { return }
            try store.save(ExerciseNote(exerciseID: exercise.id, text: text, isOnce: isOnce))
        }
        if isSaved { dismiss() }
    }
}

/// A note above the picture, for example from the last workout.
struct NoteBar: View {
    let note: ExerciseNote
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 10) {
                Image(systemName: "pencil").imageScale(.small).foregroundStyle(Palette.pin).accessibilityHidden(true)
                Text(note.text).textStyle(.headline).lineLimit(2)
                Spacer(minLength: 0)
                if note.isOnce { Text("from last time").textStyle(.caption).foregroundStyle(Palette.steel).fixedSize() }
            }
            .multilineTextAlignment(.leading)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: Metrics.Height.touch)
            .background(Palette.raised, in: .rect(cornerRadius: Metrics.Radius.control))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("note-bar")
    }
}
