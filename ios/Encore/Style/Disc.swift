import SwiftUI

/// A round weight plate with a number on it. Full for something reached, an outline for something to reach.
struct Disc: View {
    let value: String
    var unit: String?
    let isEarned: Bool
    var size: CGFloat = 92

    var body: some View {
        ZStack {
            if isEarned {
                Circle().fill(Palette.ink)
                Circle().strokeBorder(Palette.line, lineWidth: 2).padding(size * 0.1)
            } else {
                Circle().strokeBorder(Palette.line, style: StrokeStyle(lineWidth: 3, dash: [6, 6]))
            }
            VStack(spacing: 0) {
                Text(value).textStyle(size > 160 ? .numberHero : size > 80 ? .numberMedium : .number).lineLimit(1).minimumScaleFactor(0.5)
                if let unit, size > 64 { Text(unit).textStyle(.caption) }
            }
            .padding(.horizontal, size * 0.16)
            .foregroundStyle(isEarned ? Palette.onInk : Palette.quiet)
        }
        .frame(width: size, height: size)
        .accessibilityElement(children: .combine)
    }
}
