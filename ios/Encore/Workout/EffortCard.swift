import SwiftUI
import TrainingCore

/// One question that replaces a scale from 1 to 10.
struct EffortCard: View {
    let onAnswer: (Effort) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("How many more could you have done?").textStyle(.headline).padding(.horizontal, 4)
            HStack(spacing: 8) {
                answer(.easy, "Many", "too light")
                answer(.right, "2 or 3", "just right")
                answer(.hard, "Not one", "too heavy")
            }
        }
        .padding(12)
        .background(Palette.raised, in: .rect(cornerRadius: Metrics.Radius.card))
    }

    private func answer(_ effort: Effort, _ title: LocalizedStringKey, _ detail: LocalizedStringKey) -> some View {
        Button { onAnswer(effort) } label: {
            VStack(spacing: 2) {
                Text(title).textStyle(.headline)
                Text(detail).textStyle(.caption).foregroundStyle(Palette.steel)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .frame(maxWidth: .infinity, minHeight: Metrics.Height.training)
            .background(Palette.ink, in: .rect(cornerRadius: Metrics.Radius.group))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
    }
}
