import SwiftUI

/// Tells machines apart in charts by shape instead of color.
struct MachineMark: View {
    let index: Int

    var body: some View {
        Group {
            switch index % 3 {
            case 0: Circle().fill(Palette.ink)
            case 1: Rectangle().fill(Palette.card).stroke(Palette.ink, lineWidth: 3)
            default: Triangle().fill(Palette.card).stroke(Palette.ink, lineWidth: 3)
            }
        }
        .frame(width: 11, height: 11)
        .accessibilityHidden(true)
    }
}

/// `nonisolated`, because shapes may be drawn outside of the main thread. Some Xcode versions insist on it.
nonisolated private struct Triangle: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: rect.midX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
            path.closeSubpath()
        }
    }
}
