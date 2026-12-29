import SwiftUI
import TrainingCore

/// Shows which plates go on one side of a bar or a machine, step by step from the warm-up.
struct BarbellPicture<Figure: View>: View {
    let load: Loading.PlateLoad
    let stages: [PlatePlanner.Stage]
    /// The stage that is on the bar.
    let shown: Int
    /// The first stage whose plates still have to go on, or `nil` when the bar is ready.
    let firstNew: Int?
    var isCompact = false
    /// Machines show how to sit in them. For a bar it is in the header.
    @ViewBuilder let figure: Figure

    var body: some View {
        VStack(alignment: .leading, spacing: isCompact ? 8 : 12) {
            HStack(spacing: 20) {
                drawing.scaleEffect(y: isCompact ? 0.7 : 1).frame(height: isCompact ? 106 : 152)
                if load.isMachine { figure.frame(width: 132) }
            }
            instruction
        }
    }

    private var drawing: some View {
        HStack(spacing: 2) {
            if load.isMachine {
                RoundedRectangle(cornerRadius: Metrics.Radius.plate).fill(Palette.darkSteel).frame(width: 10, height: 110)
            } else {
                Capsule().fill(Palette.darkSteel).frame(width: 64, height: 12)
            }
            RoundedRectangle(cornerRadius: Metrics.Radius.plate).fill(Palette.steel).frame(width: 10, height: 34)
            ForEach(Array(stages[...shown].enumerated()), id: \.offset) { index, stage in
                ForEach(Array(stage.added.enumerated()), id: \.offset) { _, plate in
                    BarPlate(
                        share: plate.kilograms / (load.plates.max()?.kilograms ?? 25), label: plate.number(in: load.unit),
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
                    load.isMachine ? Text("No plates") : Text("Only the bar")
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
            Text(place).textStyle(.caption).foregroundStyle(Palette.steel)
        }
    }

    private var place: String {
        let empty = load.empty.formatted(in: load.unit)
        guard load.isMachine else { return localized("Each side, the bar weighs \(empty)") }
        if load.empty == .zero {
            return load.sides == 1
                ? localized("Altogether, the machine does not count") : localized("Each side, the machine does not count")
        }
        return load.sides == 1
            ? localized("Altogether, the machine weighs \(empty)") : localized("Each side, the machine weighs \(empty)")
    }

    private func list(_ plates: [Weight]) -> String {
        plates.map { $0.number(in: load.unit) }.joined(separator: " + ") + " " + load.unit.label
    }
}
