import SwiftUI
import TrainingCore

/// Shows which plates go on one side of the bar, step by step from the warm-up.
struct BarbellPicture: View {
    let bar: Weight
    let plates: [Weight]
    let stages: [PlatePlanner.Stage]
    /// The stage that is on the bar.
    let shown: Int
    /// The first stage whose plates still have to go on, or `nil` when the bar is ready.
    let firstNew: Int?
    var isCompact = false

    var body: some View {
        VStack(alignment: .leading, spacing: isCompact ? 8 : 12) {
            drawing.scaleEffect(y: isCompact ? 0.7 : 1).frame(height: isCompact ? 106 : 152)
            instruction
        }
    }

    private var drawing: some View {
        HStack(spacing: 2) {
            Capsule().fill(Palette.darkSteel).frame(width: 64, height: 12)
            RoundedRectangle(cornerRadius: Metrics.Radius.plate).fill(Palette.steel).frame(width: 10, height: 34)
            ForEach(Array(stages[...shown].enumerated()), id: \.offset) { index, stage in
                ForEach(Array(stage.added.enumerated()), id: \.offset) { _, plate in
                    BarPlate(
                        share: plate.kilograms / (plates.max()?.kilograms ?? 25), label: plate.number,
                        isNew: index >= firstNew ?? stages.count)
                }
            }
            Rectangle().fill(Palette.darkSteel).frame(height: 18)
        }
        .frame(height: 152)
        .accessibilityHidden(true)
    }

    private var instruction: some View {
        let all = stages[...shown].flatMap(\.added)
        let start = min(firstNew ?? 0, shown)
        return VStack(alignment: .leading, spacing: 2) {
            Group {
                if all.isEmpty {
                    Text("Only the bar")
                } else if start > 0 {
                    Text("Add \(list(stages[start...shown].flatMap(\.added)))")
                } else {
                    Text("Put on \(list(all))")
                }
            }
            .textStyle(.numberMedium)
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .foregroundStyle(firstNew != nil ? Palette.pin : Palette.card)
            Text("Each side, the bar weighs \(bar.formatted)").textStyle(.caption).foregroundStyle(Palette.steel)
        }
    }

    private func list(_ plates: [Weight]) -> String {
        plates.map(\.number).joined(separator: " + ") + " kg"
    }
}
