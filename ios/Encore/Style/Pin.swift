import SwiftUI

/// The pin that holds a weight. Filled is now, hollow is the last time.
struct Pin: View {
    let isFilled: Bool

    var body: some View {
        HStack(spacing: 0) {
            Rectangle()
                .fill(isFilled ? Palette.pin : Palette.line)
                .frame(width: 16, height: isFilled ? 8 : 2)
            Circle()
                .strokeBorder(isFilled ? Palette.pin : Palette.line, lineWidth: isFilled ? 11 : 2)
                .frame(width: isFilled ? 22 : 18, height: isFilled ? 22 : 18)
        }
    }
}

/// One plate seen from the side, as on a loaded bar. Larger plates are taller.
struct BarPlate: View {
    /// Between 0 for the smallest and 1 for the largest plate.
    let share: Double
    let label: String
    let isNew: Bool
    /// More than one stands for a pile of the same plates. The others only show their edge.
    var count = 1

    var body: some View {
        HStack(spacing: 1) {
            ForEach(1..<max(min(count, 3), 1), id: \.self) { _ in
                shape.fill(color).frame(width: 3)
            }
            VStack(spacing: 0) {
                if count > 1 { Text(verbatim: "\(count) ×").textStyle(.caption) }
                Text(label).textStyle(.plate)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .frame(minWidth: count > 1 ? 28 : 0, maxWidth: 32, maxHeight: .infinity)
            .background(color, in: shape)
            .foregroundStyle(isNew ? Palette.onPin : Palette.onPlate)
        }
        .frame(height: 64 + 88 * share)
    }

    private var color: Color { isNew ? Palette.pin : Palette.plate }
    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: Metrics.Radius.plate) }
}
