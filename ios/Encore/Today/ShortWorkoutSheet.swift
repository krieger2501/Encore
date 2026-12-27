import SwiftUI
import TrainingCore
import TrainingStore

/// Cuts today's workout down to the time there is.
struct ShortWorkoutSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let day: TrainingSetup.Day
    let gym: Gym

    private static let choices = [30, 45, 60]
    @State private var minutes = 45

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Button { dismiss() } label: { Text("Cancel").chip() }.buttonStyle(.plain)
            Text("How much time do you have?").textStyle(.title).accessibilityAddTraits(.isHeader)
            SegmentBar(options: Self.choices.map { ($0, "\($0)") }, selection: $minutes)
            Text("Fits into \(total) minutes, the most important first")
                .textStyle(.body)
                .foregroundStyle(Palette.quiet)
            ScrollView {
                VStack(spacing: 6) { ForEach(chosen) { row($0) } }
                if chosen.count < day.slots.count {
                    Text("Left out today: \(leftOut)")
                        .textStyle(.body)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, 12)
                }
            }
            .scrollIndicators(.hidden)
            Button("Train like this", action: start).buttonStyle(.primary).disabled(chosen.isEmpty)
        }
        .foregroundStyle(Palette.ink)
        .animation(.snappy, value: minutes)
        .padding(.horizontal, Metrics.screenMargin)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Palette.ground)
    }

    private func row(_ slot: PlanSlot) -> some View {
        HStack(spacing: 12) {
            ExerciseFigure(exerciseID: slot.exerciseID, isOnDark: true).frame(width: 60, height: 52)
            TwoLineLabelOnDark(title: Text(slot.name), detail: Text("\(slot.sets) sets"))
            Spacer(minLength: 0)
            Text("\(needed(slot)) min").textStyle(.number).fixedSize()
        }
        .foregroundStyle(Palette.card)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Palette.ink, in: .rect(cornerRadius: Metrics.Radius.control))
        .accessibilityElement(children: .combine)
    }

    private var known: [PlanSlot] { day.slots.filter { $0.exercise != nil } }

    private var chosen: [PlanSlot] {
        let exercises = known.compactMap { slot in
            slot.exercise.map { ShortWorkout.Exercise(definition: $0, sets: slot.sets) }
        }
        return ShortWorkout.selection(from: exercises, minutes: minutes, restSeconds: model.restSeconds).map { known[$0] }
    }

    private var leftOut: String {
        day.slots.filter { !chosen.contains($0) }.map(\.name)
            .formatted(.list(type: .and).locale(AppLanguage.current.locale))
    }

    private var total: Int { chosen.reduce(0) { $0 + needed($1) } }

    private func needed(_ slot: PlanSlot) -> Int {
        ShortWorkout.minutes(sets: slot.sets, restSeconds: model.restSeconds)
    }

    private func start() {
        let sets = Dictionary(uniqueKeysWithValues: chosen.map { ($0.id, $0.sets) })
        guard model.save({ try $0.startWorkout(on: day.day, in: gym, sets: sets) }) else { return }
        dismiss()
        model.isTraining = true
    }
}
