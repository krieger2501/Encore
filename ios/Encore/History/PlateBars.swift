import SwiftUI

/// Small stacks next to each other that show how something grows.
struct PlateSpark: View {
    /// Plates per column.
    let columns: [Int]
    var color = Palette.ink

    /// Spreads values over one to five plates.
    static func columns(for values: [Double]) -> [Int] {
        guard let low = values.min(), let high = values.max() else { return [] }
        guard high - low > 0.005 else { return values.map { _ in 3 } }
        return values.map { 1 + Int((($0 - low) / (high - low) * 4).rounded()) }
    }

    var body: some View {
        HStack(alignment: .bottom, spacing: 4) {
            ForEach(columns.indices, id: \.self) { column in
                VStack(spacing: 2) {
                    ForEach(0..<columns[column], id: \.self) { _ in
                        RoundedRectangle(cornerRadius: Metrics.Radius.plate / 2).fill(color).frame(height: 7)
                    }
                }
                .frame(maxWidth: .infinity)
            }
        }
        .frame(height: Metrics.sparkHeight, alignment: .bottom)
        .accessibilityHidden(true)
    }
}

/// Plates in a row, filled up to a point.
struct PlateProgress: View {
    let filled: Int
    let total: Int
    var color = Palette.ink
    var height: CGFloat = 12

    var body: some View {
        HStack(spacing: 4) {
            ForEach(0..<total, id: \.self) { index in
                RoundedRectangle(cornerRadius: Metrics.Radius.plate).fill(index < filled ? color : Palette.ground)
            }
        }
        .frame(height: height)
        .accessibilityHidden(true)
    }
}

/// Columns of plates with a label below, like the days of a week or the months of a year.
struct PlateColumns: View {
    struct Column: Identifiable {
        let id: Int
        let label: String
        var plates = 0
        /// Blue plates on top.
        var cardio = 0
        var isNow = false
        var accessibilityText = ""
    }

    let columns: [Column]
    let height: CGFloat
    let onPick: (Int) -> Void

    var body: some View {
        let most = max(1, columns.map { $0.plates + $0.cardio }.max() ?? 1)
        let plate = min(12, (height - CGFloat(most - 1) * 2) / CGFloat(most))
        // A week with little in it does not need all the room.
        let height = min(height, max(56, CGFloat(most) * 14))
        HStack(alignment: .bottom, spacing: 6) {
            ForEach(columns) { column in
                Button { onPick(column.id) } label: {
                    VStack(spacing: 4) {
                        VStack(spacing: 2) {
                            Spacer(minLength: 0)
                            if column.plates + column.cardio == 0 {
                                bar(column.isNow ? Palette.pin : Palette.ground, plate)
                            }
                            ForEach(0..<column.cardio, id: \.self) { _ in bar(Palette.work, plate) }
                            ForEach(0..<column.plates, id: \.self) { index in
                                bar(column.isNow && index == 0 ? Palette.pin : Palette.ink, plate)
                            }
                        }
                        .frame(height: height)
                        Text(column.label)
                            .textStyle(.caption)
                            .foregroundStyle(column.isNow ? Palette.ink : Palette.quiet)
                            .lineLimit(1)
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                // Not `disabled`, that would fade the label.
                .allowsHitTesting(column.plates + column.cardio > 0)
                .accessibilityLabel(Text(column.accessibilityText))
            }
        }
    }

    private func bar(_ color: Color, _ height: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: Metrics.Radius.plate).fill(color).frame(height: height)
    }
}
