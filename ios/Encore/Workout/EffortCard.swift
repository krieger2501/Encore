import SwiftUI
import TrainingCore

/// One question that replaces a scale from 1 to 10. Only before a large step.
struct EffortCard: View {
    /// The rest goes on while somebody thinks.
    let secondsLeft: Int
    let onAnswer: (Effort) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text("How many more were in you?").textStyle(.headline).lineLimit(2).minimumScaleFactor(0.7)
                Spacer(minLength: 0)
                if secondsLeft > 0 {
                    Text(clockLabel(secondsLeft))
                        .textStyle(.number)
                        .monospacedDigit()
                        .fixedSize()
                        .accessibilityLabel(Text("Rest \(clockLabel(secondsLeft))"))
                }
            }
            .padding(.horizontal, 4)
            HStack(spacing: 8) {
                answer(.easy, "Many", "too light")
                answer(.right, "2 or 3", "just right")
                answer(.hard, "Not one", "too heavy")
            }
        }
        .padding(8)
        .background(Palette.card, in: .rect(cornerRadius: Metrics.Radius.group))
    }

    private func answer(_ effort: Effort, _ title: LocalizedStringKey, _ detail: LocalizedStringKey) -> some View {
        Button { onAnswer(effort) } label: {
            VStack(spacing: 2) {
                Text(title).textStyle(.headline)
                Text(detail).textStyle(.caption).foregroundStyle(Palette.quiet)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Palette.ground, in: .rect(cornerRadius: Metrics.Radius.group))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
    }
}
