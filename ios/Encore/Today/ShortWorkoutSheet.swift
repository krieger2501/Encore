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
            Text("Fits into \(ShortWorkout.total(blocks)) minutes, the most important first")
                .textStyle(.body)
                .foregroundStyle(Palette.quiet)
            ScrollView {
                let blocks = blocks
                VStack(spacing: 6) { ForEach(blocks, id: \.indices) { row($0) } }
                if !leftOut.isEmpty {
                    Text("Left out today: \(leftOut)")
                        .textStyle(.body)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, 12)
                }
            }
            .scrollIndicators(.hidden)
            Button("Train like this", action: start).buttonStyle(.primary).disabled(blocks.isEmpty)
        }
        .foregroundStyle(Palette.ink)
        .animation(.snappy, value: minutes)
        .padding(.horizontal, Metrics.screenMargin)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Palette.ground)
    }

    private func row(_ block: ShortWorkout.Block) -> some View {
        let slots = block.indices.map { known[$0] }
        return HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 8) {
                ForEach(slots) { slot in
                    HStack(spacing: 12) {
                        ExerciseFigure(exerciseID: slot.exerciseID, isOnDark: true).frame(width: 60, height: 52)
                        TwoLineLabelOnDark(title: Text(slot.name), detail: Text("\(slot.sets) sets"))
                    }
                }
                if slots.count > 1 {
                    PairLabel(text: Text("In turns, saves a rest")).foregroundStyle(Palette.steel)
                }
            }
            Spacer(minLength: 0)
            Text("\(block.minutes) min").textStyle(.number).fixedSize()
        }
        .foregroundStyle(Palette.card)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Palette.ink, in: .rect(cornerRadius: Metrics.Radius.control))
        .accessibilityElement(children: .combine)
    }

    private var known: [PlanSlot] { day.slots.filter { $0.exercise != nil } }

    private var blocks: [ShortWorkout.Block] {
        ShortWorkout.selection(from: model.exercises(in: known), minutes: minutes, restInTurns: model.restInTurns)
    }

    private var leftOut: String {
        let chosen = Set(blocks.flatMap(\.indices).map { known[$0].id })
        return day.slots.filter { !chosen.contains($0.id) }.map(\.name)
            .formatted(.list(type: .and).locale(AppLanguage.current.locale))
    }

    private func start() {
        let slots = blocks.flatMap(\.indices).map { known[$0] }
        let pairs = blocks.flatMap { $0.indices.dropLast() }.map { known[$0].id }
        if model.start(day, in: gym, only: slots, pairs: Set(pairs)) { dismiss() }
    }
}

extension AppModel {
    /// For estimating the time. Exercises that Encore does not know are left out.
    func exercises(in slots: [PlanSlot]) -> [ShortWorkout.Exercise] {
        slots.compactMap { slot in
            slot.exercise.map {
                .init(
                    definition: $0, sets: slot.sets, pairsWithNext: slot.pairsWithNext,
                    rest: rest(of: slot.exerciseID, own: slot.restSeconds))
            }
        }
    }
}
