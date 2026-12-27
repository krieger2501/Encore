import SwiftUI
import TrainingCore

/// Shows which plates go on one side of the bar, step by step from the warm-up.
struct BarbellPicker: View {
    let bar: Weight
    let plates: [Weight]
    let ladder: LoadLadder
    @Binding var load: Weight
    @Binding var stage: Int
    let showsWarmUp: Bool
    var isCompact = false

    var body: some View {
        let stages = stages
        let shown = showsWarmUp ? min(stage, stages.count - 1) : stages.count - 1
        VStack(alignment: .leading, spacing: isCompact ? 12 : 16) {
            drawing(stages, upTo: shown).scaleEffect(y: isCompact ? 0.8 : 1).frame(height: isCompact ? 122 : 152)
            instruction(stages, shown)
            if showsWarmUp, stages.count > 1 { stageCards(stages, shown) }
            LoadStepper(
                label: load.number, unit: "kg",
                onLess: { change(to: ladder.previous(before: load)) },
                onMore: { change(to: ladder.next(after: load)) },
                lessLabel: Text("Lighter"), moreLabel: Text("Heavier"))
        }
    }

    private var stages: [PlatePlanner.Stage] {
        PlatePlanner(bar: bar, plates: plates).plan(for: load)?.stages ?? [.init(total: load, added: [])]
    }

    private func change(to load: Weight?) {
        guard let load else { return }
        self.load = load
        stage = 0
    }

    private func drawing(_ stages: [PlatePlanner.Stage], upTo shown: Int) -> some View {
        HStack(spacing: 2) {
            Capsule().fill(Palette.darkSteel).frame(width: 64, height: 12)
            RoundedRectangle(cornerRadius: Metrics.Radius.plate).fill(Palette.steel).frame(width: 10, height: 34)
            ForEach(Array(stages[...shown].enumerated()), id: \.offset) { index, stage in
                ForEach(Array(stage.added.enumerated()), id: \.offset) { _, plate in
                    BarPlate(
                        share: plate.kilograms / (plates.max()?.kilograms ?? 25), label: plate.number,
                        isNew: index == shown && showsWarmUp)
                }
            }
            Rectangle().fill(Palette.darkSteel).frame(height: 18)
        }
        .frame(height: 152)
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private func instruction(_ stages: [PlatePlanner.Stage], _ shown: Int) -> some View {
        let added = stages[shown].added
        let all = stages[...shown].flatMap(\.added)
        VStack(alignment: .leading, spacing: 2) {
            Group {
                if all.isEmpty {
                    Text("Only the bar")
                } else if showsWarmUp, shown > 0 {
                    Text("Add \(list(added))")
                } else {
                    Text("Put on \(list(all))")
                }
            }
            .textStyle(.numberMedium)
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .foregroundStyle(showsWarmUp ? Palette.pin : Palette.card)
            Text("Each side, the bar weighs \(bar.formatted)").textStyle(.caption).foregroundStyle(Palette.steel)
        }
    }

    private func list(_ plates: [Weight]) -> String {
        plates.map(\.number).joined(separator: " + ") + " kg"
    }

    private func stageCards(_ stages: [PlatePlanner.Stage], _ shown: Int) -> some View {
        HStack(spacing: 8) {
            ForEach(stages.indices, id: \.self) { index in
                Button { stage = index } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(index == stages.count - 1 ? "Work" : "Warm-up").textStyle(.caption)
                        Text(stages[index].total.formatted).textStyle(.number).lineLimit(1).minimumScaleFactor(0.6)
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        index == shown ? Palette.card : Palette.raised, in: .rect(cornerRadius: Metrics.Radius.group))
                    .foregroundStyle(index == shown ? Palette.ink : Palette.card)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(index == shown ? .isSelected : [])
            }
        }
    }
}
