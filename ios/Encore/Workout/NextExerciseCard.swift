import SwiftUI
import TrainingCore
import TrainingStore

/// After the last set of an exercise: where to go next and what to set up there, because that happens during the rest.
struct NextExerciseCard: View {
    @Environment(AppModel.self) private var model
    /// `nil` after the last exercise.
    let next: WorkoutLog.Exercise?
    let isFree: Bool
    let onTap: () -> Void

    /// As high as weight and repetitions, whose place it takes.
    static let height = 2 * Metrics.Height.stepper + 8

    var body: some View {
        Group {
            if let next, let preview = model.preview(of: next) {
                Button(action: onTap) { card(next, preview) }.buttonStyle(.plain).accessibilityElement(children: .combine)
            } else {
                closing
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: Self.height)
        .environment(\.surface, .card)
        .background(Palette.card, in: .rect(cornerRadius: Metrics.Radius.group))
        .accessibilityIdentifier("next-card")
    }

    private func card(_ next: WorkoutLog.Exercise, _ preview: ExercisePreview) -> some View {
        HStack(spacing: 12) {
            ExerciseFigure(exerciseID: next.slot.exerciseID).frame(width: 104, height: 96)
            VStack(alignment: .leading, spacing: 2) {
                Text("Up next").textStyle(.caption).foregroundStyle(Palette.quiet)
                Text.hyphenated(next.slot.name).textStyle(.section).lineLimit(2).multilineTextAlignment(.leading)
                Text(preview.place).textStyle(.caption).foregroundStyle(Palette.quiet).lineLimit(1)
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    if let load = preview.load { Text(load).textStyle(.number) }
                    Text(next.slot.target).textStyle(.caption).foregroundStyle(Palette.quiet)
                }
                .lineLimit(1)
            }
            .minimumScaleFactor(0.6)
            Spacer(minLength: 0)
        }
        .padding(.leading, 8)
        .padding(.trailing, 16)
        .contentShape(.rect)
    }

    private var closing: some View {
        let log = model.setup.activeWorkout
        return VStack(alignment: .leading, spacing: 4) {
            Text(isFree ? "What do you do next?" : "Everything done").textStyle(.section)
            if let log {
                let minutes = max(1, Int(Date.now.timeIntervalSince(log.workout.startedAt) / 60))
                Text("\(log.setCount) sets in \(minutes) min").textStyle(.body).foregroundStyle(Palette.quiet)
            }
        }
        .padding(16)
        .accessibilityElement(children: .combine)
    }
}

/// What to set up for an exercise that comes later.
struct ExercisePreview {
    /// "The blue one, seat 4"
    let place: String
    /// `nil` the first time
    let load: String?
}

extension AppModel {
    func preview(of exercise: WorkoutLog.Exercise) -> ExercisePreview? {
        guard let definition = exercise.slot.exercise, let gym = setup.gyms.first(where: { $0.id == setup.activeWorkout?.workout.gymID })
        else { return nil }
        let machine = machine(of: exercise)
        guard machine != nil || !definition.needsMachine else {
            return ExercisePreview(place: localized("No machine here yet"), load: nil)
        }
        let name = machine.flatMap { $0.name == definition.localizedName ? nil : $0.name } ?? definition.equipment.name
        let place = [name, machine?.setup ?? ""].filter { !$0.isEmpty }.joined(separator: ". ")
        let session = nextSession(
            of: definition, on: machine, in: gym, sets: exercise.slot.sets, reps: exercise.slot.minReps...exercise.slot.maxReps)
        let load = exercise.sets.last?.load ?? (session.reason == .firstTime ? nil : session.load)
        let unit = unit(of: definition, on: machine, in: gym)
        return ExercisePreview(
            place: place, load: load.flatMap { $0 == .zero && definition.movesBodyWeight ? nil : definition.label(for: $0, in: unit) })
    }
}
