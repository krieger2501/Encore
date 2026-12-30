import SwiftUI

/// The pin that holds a weight. Filled is now, hollow is the last time.
struct Pin: View {
    let isFilled: Bool

    var body: some View {
        HStack(spacing: 0) {
            Rectangle()
                .fill(isFilled ? Palette.pin : Palette.darkSteel)
                .frame(width: 16, height: isFilled ? 8 : 2)
            Circle()
                .strokeBorder(isFilled ? Palette.pin : Palette.darkSteel, lineWidth: isFilled ? 11 : 2)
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

    var body: some View {
        Text(label)
            .textStyle(.plate)
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .frame(minWidth: 0, maxWidth: 32)
            .frame(height: 64 + 88 * share)
            .background(isNew ? Palette.pin : Palette.steel, in: .rect(cornerRadius: Metrics.Radius.plate))
            .foregroundStyle(Palette.ink)
    }
}
