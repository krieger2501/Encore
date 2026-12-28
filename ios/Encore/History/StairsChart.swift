import SwiftUI
import TrainingCore

/// The loads of the last sessions as stairs of plates, with the next step and the goal above.
struct StairsChart: View {
    struct Step {
        let date: Date
        let load: Weight
    }

    let steps: [Step]
    let next: Weight?
    let goal: Weight?
    /// How much one more plate on the machine weighs.
    let plate: Weight

    private static let plateHeight: CGFloat = 16

    var body: some View {
        let last = steps.last?.load ?? .zero
        let upcoming = next.map { max($0, last + plate) } ?? last + plate
        let counts = Staircase.plates(for: steps.map(\.load) + [upcoming], step: plate)
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .bottom, spacing: 4) {
                ForEach(steps.indices, id: \.self) { index in
                    let isLast = index == steps.count - 1
                    column(
                        counts[index], top: isLast ? Palette.pin : Palette.ink, color: Palette.ink,
                        label: isLast || index == 0 || steps[index].load != steps[index - 1].load ? steps[index].load.number : nil)
                }
                VStack(spacing: 2) {
                    label(upcoming.number)
                    RoundedRectangle(cornerRadius: Metrics.Radius.plate)
                        .strokeBorder(Palette.ink, style: StrokeStyle(lineWidth: 2, dash: [4, 4]))
                        .frame(height: Self.plateHeight)
                    ForEach(0..<max(0, (counts.last ?? 1) - 1), id: \.self) { _ in bar(Palette.steel) }
                }
            }
            HStack {
                if let first = steps.first { Text(day(first.date)) }
                Spacer()
                if let last = steps.last { Text(day(last.date)) }
                Text("next").frame(width: 44, alignment: .trailing)
            }
            .textStyle(.caption)
            .foregroundStyle(Palette.quiet)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement()
        .accessibilityLabel(Text("From \(steps.first?.load.formatted ?? "") to \(last.formatted), next \(upcoming.formatted)"))
    }

    private func column(_ count: Int, top: Color, color: Color, label text: String?) -> some View {
        VStack(spacing: 2) {
            if let text { label(text) }
            ForEach(0..<count, id: \.self) { index in bar(index == 0 ? top : color) }
        }
    }

    private func label(_ text: String) -> some View {
        Text(text).textStyle(.caption).lineLimit(1).minimumScaleFactor(0.6)
    }

    private func bar(_ color: Color) -> some View {
        RoundedRectangle(cornerRadius: Metrics.Radius.plate).fill(color).frame(height: Self.plateHeight)
    }

    private func day(_ date: Date) -> String {
        date.formatted(.dateTime.day().month(.abbreviated).locale(AppLanguage.current.locale))
    }
}
