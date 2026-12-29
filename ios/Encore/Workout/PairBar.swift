import SwiftUI
import TrainingStore

/// Exercises done in turns, connected like links of a chain. A tap goes to the other one.
struct PairBar: View {
    let exercises: [WorkoutLog.Exercise]
    let currentID: UUID
    let onPick: (WorkoutLog.Exercise) -> Void

    var body: some View {
        HStack(spacing: 0) {
            ForEach(exercises.indices, id: \.self) { index in
                if index > 0 { Rectangle().fill(Palette.pin).frame(width: 12, height: 6) }
                link(exercises[index])
            }
        }
    }

    private func link(_ exercise: WorkoutLog.Exercise) -> some View {
        let isCurrent = exercise.id == currentID
        let round = exercises.first { $0.id == currentID }?.sets.count ?? 0
        // Already done in this round.
        let isAhead = exercise.sets.count > round || exercise.isDone
        return Button { onPick(exercise) } label: {
            HStack(spacing: 6) {
                Text(exercise.slot.name).textStyle(.headline)
                if isAhead { Image(systemName: "checkmark").textStyle(.caption).accessibilityLabel(Text("Done")) }
                Spacer(minLength: 0)
                Text("\(min(exercise.sets.count + (isAhead ? 0 : 1), exercise.slot.sets)) of \(exercise.slot.sets)")
                    .textStyle(.caption)
                    .foregroundStyle(Palette.steel)
                    .fixedSize()
            }
            .lineLimit(2)
            .minimumScaleFactor(0.7)
            .multilineTextAlignment(.leading)
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity, minHeight: Metrics.Height.touch)
            .background(Palette.raised, in: .rect(cornerRadius: Metrics.Radius.control))
            .overlay {
                RoundedRectangle(cornerRadius: Metrics.Radius.control)
                    .strokeBorder(isCurrent ? Palette.card : .clear, lineWidth: Metrics.selectionLine)
            }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isCurrent ? .isSelected : [])
        .accessibilityIdentifier("pair-\(exercise.slot.exerciseID)")
    }
}
