import SwiftUI
import TrainingCore
import TrainingStore

/// Finds something else when a machine is taken. Only what this gym has, the closest first.
struct SwapSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let exercise: WorkoutLog.Exercise
    let gym: Gym
    let onSwap: (WorkoutLog.Exercise) -> Void

    private struct Option: Identifiable {
        let exercise: ExerciseDefinition
        let machine: Machine?
        var id: String { exercise.id + (machine?.id.uuidString ?? "") }
    }

    @State private var pickedID: String?
    @State private var isSearching = false
    @State private var isAdding = false
    /// Entered just now. The swap waits until its sheet is gone.
    @State private var added: Machine?

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Button { dismiss() } label: { Text("Cancel").chip() }
                Spacer(minLength: 0)
                Button { isSearching = true } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass").imageScale(.small)
                        Text("All exercises")
                    }
                    .chip()
                }
            }
            .buttonStyle(.plain)
            VStack(alignment: .leading, spacing: 4) {
                Text("What instead?").textStyle(.title).accessibilityAddTraits(.isHeader)
                Text("Only for today").textStyle(.body).foregroundStyle(Palette.quiet)
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(close) { card($0) }
                    if !further.isEmpty {
                        Text(close.isEmpty ? "Nothing here for exactly these muscles. Close to it:" : "Close to it")
                            .textStyle(.headline)
                            .foregroundStyle(Palette.quiet)
                            .padding(.top, close.isEmpty ? 0 : 12)
                        ForEach(further) { card($0) }
                    }
                    if station != nil {
                        OneMoreButton(title: "Other machine, same exercise") { isAdding = true }
                            .padding(.top, options.isEmpty ? 0 : 4)
                    }
                }
            }
            .scrollIndicators(.hidden)
            Button("Swap") {
                if let picked = options.first(where: { $0.id == pickedID }) ?? options.first {
                    swap(to: picked.exercise.id, picked.machine)
                }
            }
            .buttonStyle(.training)
            .disabled(options.isEmpty)
            // The button that opened this has the same name.
            .accessibilityIdentifier("swap-now")
        }
        .padding(.horizontal, Metrics.screenMargin)
        .padding(.vertical, 8)
        .trainingScreen()
        .sheet(isPresented: $isAdding, onDismiss: useAdded) {
            if let station {
                NewVariant(like: station, gym: gym) { machines in
                    added = machines.first { $0.exerciseID == exercise.slot.exerciseID }
                }
            }
        }
        .sheet(isPresented: $isSearching) {
            ExercisePicker(title: "Swap exercise", replacing: exercise.slot.exercise) { other in
                swap(to: other.id, model.setup.machines(for: other.id, in: gym.id).first)
            }
        }
    }

    /// Free weights and own exercises have none.
    private var station: Station? { .station(for: exercise.slot.exerciseID) }

    private func useAdded() {
        guard let added else { return }
        swap(to: added.exerciseID, added)
    }

    private func card(_ option: Option) -> some View {
        let isOn = option.id == (pickedID ?? options.first?.id)
        return Button { pickedID = option.id } label: {
            HStack(spacing: 12) {
                ExerciseFigure(exerciseID: option.exercise.id).frame(width: 84, height: 70)
                TwoLineLabel(title: .hyphenated(option.exercise.localizedName), detail: Text(detail(of: option)))
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                Text(suggestion(for: option)).textStyle(.number).foregroundStyle(Palette.ink).fixedSize()
            }
            .padding(12)
            .environment(\.surface, .card)
            .background(Palette.card, in: .rect(cornerRadius: Metrics.Radius.card))
            .overlay {
                RoundedRectangle(cornerRadius: Metrics.Radius.card)
                    .strokeBorder(isOn ? Palette.ink : .clear, lineWidth: Metrics.selectionLine)
            }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    private var options: [Option] { close + further }

    /// The same muscles: other machines for the same exercise first, then the closest exercises that this gym has.
    private var close: [Option] {
        guard let current = exercise.slot.exercise else { return [] }
        let sameExercise = model.setup.machines(for: current.id, in: gym.id)
            .filter { $0.id != exercise.slot.machineID }
            .map { Option(exercise: current, machine: $0) }
        return sameExercise + available(ExerciseCatalog.alternatives(to: current, among: model.setup.exercises)).prefix(6)
    }

    /// The same part of the body. Only shown if there is little else.
    private var further: [Option] {
        guard let current = exercise.slot.exercise, close.count < 3 else { return [] }
        return Array(available(ExerciseCatalog.neighbours(of: current, among: model.setup.exercises)).prefix(6 - close.count))
    }

    /// What this gym has and what is not part of today anyway.
    private func available(_ exercises: [ExerciseDefinition]) -> [Option] {
        let today = Set(model.setup.activeWorkout?.exercises.map(\.slot.exerciseID) ?? [])
        return exercises.filter { !today.contains($0.id) }.compactMap { other in
            let machine = model.setup.machines(for: other.id, in: gym.id).first
            return other.needsMachine && machine == nil ? nil : Option(exercise: other, machine: machine)
        }
    }

    private func detail(of option: Option) -> String {
        if option.exercise.id == exercise.slot.exerciseID {
            // With two cable towers, the name says which one it is.
            return option.machine.map { localized("Same exercise, \($0.name)") } ?? localized("Same exercise, other machine")
        }
        return option.exercise.equipment.name
    }

    private func suggestion(for option: Option) -> String {
        let slot = exercise.slot
        let session = model.nextSession(
            of: option.exercise, on: option.machine, in: gym, sets: slot.sets, reps: slot.minReps...slot.maxReps)
        return session.reason == .firstTime
            ? localized("New") : option.exercise.label(for: session.load, in: Loading(exercise: option.exercise, machine: option.machine, equipment: gym.equipment).unit)
    }

    private func swap(to exerciseID: String, _ machine: Machine?) {
        guard model.save({ try $0.swap(exercise.slot, to: exerciseID, machineID: machine?.id) }) else { return }
        onSwap(exercise)
        dismiss()
    }
}
