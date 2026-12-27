import SwiftUI
import TrainingCore
import TrainingStore

/// Ways out when an exercise has not moved for a while.
struct StallView: View {
    private enum Way: Hashable {
        case heavier, other, light, leave
    }

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let slot: PlanSlot
    let machine: Machine?

    @State private var way = Way.heavier
    @State private var isPicking = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Button { dismiss() } label: { Text("Cancel").chip() }.buttonStyle(.plain)
            VStack(alignment: .leading, spacing: 8) {
                Text("\(slot.name) is on a plateau")
                    .textStyle(.title)
                    .lineLimit(3)
                    .minimumScaleFactor(0.6)
                    .accessibilityAddTraits(.isHeader)
                Text("Three sessions without a step forward. That is normal and usually easy to solve.")
                    .textStyle(.body)
                    .foregroundStyle(Palette.quiet)
            }
            chart
            ScrollView {
                VStack(spacing: 8) {
                    choice(
                        .heavier, slot.minReps > 5 ? localized("Heavier and shorter") : localized("Lighter and longer"),
                        localized("Now \(newTarget) instead of \(slot.target)"))
                    choice(.other, localized("Another exercise"), localized("Same muscles, new movement"))
                    choice(.light, localized("One light session"), localized("Same weight, only one set next time"))
                    choice(.leave, localized("Leave it"), localized("Encore looks again after three sessions"))
                }
            }
            .scrollIndicators(.hidden)
            Button("Try it", action: apply).buttonStyle(.primary)
        }
        .foregroundStyle(Palette.ink)
        .padding(.horizontal, Metrics.screenMargin)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Palette.ground)
        .sheet(isPresented: $isPicking, onDismiss: { dismiss() }) {
            ExercisePicker(title: "Swap exercise", replacing: slot.exercise) { other in
                var changed = slot
                changed.exerciseID = other.id
                model.save { try $0.update(changed) }
            }
        }
    }

    private func choice(_ option: Way, _ title: String, _ detail: String) -> some View {
        ChoiceCard(title: title, detail: detail, isOn: way == option, action: { way = option }, extra: {})
    }

    /// Best set of the last five sessions. The ones without progress are gray.
    private var chart: some View {
        let sessions = model.history(of: slot.exerciseID, on: machine).prefix(5).reversed().filter { !$0.sets.isEmpty }
        let marks = sessions.compactMap { SessionMark($0.sets) }
        let body = slot.exercise?.movesBodyWeight == true ? model.bodyWeight : .zero
        let bestSets = sessions.map { $0.sets.max { ($0.load, $0.reps) < ($1.load, $1.reps) }! }
        let strengths = bestSets.map { Strength.estimatedOneRepMax(load: $0.load + body, reps: $0.reps) }
        let best = strengths.max() ?? 1
        return HStack(alignment: .bottom, spacing: 8) {
            ForEach(marks.indices, id: \.self) { index in
                let isRecord = index == 0 || marks[index] > marks[..<index].max()!
                VStack(spacing: 4) {
                    Text("\(bestSets[index].load.number) × \(bestSets[index].reps)")
                        .textStyle(.caption)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                    RoundedRectangle(cornerRadius: Metrics.Radius.plate)
                        .fill(isRecord ? Palette.ink : Palette.darkSteel)
                        .frame(height: 24 + 56 * max(0, (strengths[index] / best - 0.7) / 0.3))
                }
                .frame(maxWidth: .infinity)
            }
        }
        .accessibilityHidden(true)
    }

    /// Three to four repetitions lower, but never below five.
    private var newRange: ClosedRange<Int> {
        let low = max(5, slot.minReps - 4)
        return slot.minReps > 5 ? low...max(low + 3, slot.maxReps - 4) : 8...12
    }

    private var newTarget: String {
        targetLabel(sets: slot.sets, minReps: newRange.lowerBound, maxReps: newRange.upperBound)
    }

    private func apply() {
        switch way {
        case .heavier:
            var changed = slot
            (changed.minReps, changed.maxReps) = (newRange.lowerBound, newRange.upperBound)
            model.save { try $0.update(changed) }
            model.snoozeStall(of: slot.exerciseID, on: machine)
        case .other:
            isPicking = true
            return
        case .light:
            model.lightSlotIDs.insert(slot.id)
            model.snoozeStall(of: slot.exerciseID, on: machine)
        case .leave:
            model.snoozeStall(of: slot.exerciseID, on: machine)
        }
        dismiss()
    }
}
