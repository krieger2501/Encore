import SwiftUI
import TrainingCore

/// A look into the gym: dumbbells, a rack and as many machines as the choice has.
struct GymRoom: View {
    let preset: GymPreset

    var body: some View {
        Canvas { context, size in
            let scale = size.width / 350
            context.scaleBy(x: scale, y: scale)
            var room = Room(context: context)
            room.line([(0, 164), (350, 164)], Palette.card, 4)
            if preset == .home {
                room.home()
            } else if preset == .large {
                room.dumbbells(x: 16, width: 92, rows: 3)
                room.rack(x: 134)
                room.stack(x: 214, height: 96, pin: 4)
                room.stack(x: 258, height: 84, pin: 3)
                room.stack(x: 302, height: 104, pin: 6)
            } else {
                room.dumbbells(x: 24, width: 76, rows: 2)
                room.rack(x: 136)
                room.stack(x: 250, height: 100, pin: 4)
            }
        }
        .aspectRatio(350 / 190, contentMode: .fit)
        .featureCard()
        .accessibilityHidden(true)
    }
}

private struct Room {
    let context: GraphicsContext
    private let floor = 164.0

    init(context: GraphicsContext) {
        self.context = context
    }

    func line(_ points: [(Double, Double)], _ color: Color, _ width: Double) {
        var path = Path()
        path.addLines(points.map { CGPoint(x: $0.0, y: $0.1) })
        context.stroke(path, with: .color(color), style: .init(lineWidth: width, lineJoin: .round))
    }

    func box(_ x: Double, _ y: Double, _ width: Double, _ height: Double, _ radius: Double, _ color: Color) {
        let rect = CGRect(x: x, y: y, width: width, height: height)
        context.fill(Path(roundedRect: rect, cornerRadius: radius), with: .color(color))
    }

    mutating func dumbbells(x: Double, width: Double, rows: Int) {
        for row in 0..<rows {
            let y = floor - 14 - Double(row) * 30
            line([(x, y), (x + width, y)], Palette.line, 4)
            let height = 12 - Double(row) * 2
            for index in 0..<Int(width / 17) {
                box(x + 4 + Double(index) * 17, y - 2 - height, 12, height, 3, Palette.quiet)
            }
        }
        let top = floor - 14 - Double(rows - 1) * 30
        line([(x, floor), (x, top)], Palette.line, 4)
        line([(x + width, floor), (x + width, top)], Palette.line, 4)
    }

    /// A window, a bench, and what lies next to it.
    func home() {
        line([(34, 34), (100, 34), (100, 96), (34, 96), (34, 31.5)], Palette.card, 5)
        line([(67, 34), (67, 96)], Palette.card, 5)
        line([(34, 65), (100, 65)], Palette.card, 5)
        line([(134, 129), (134, floor)], Palette.line, 6)
        line([(218, 129), (218, floor)], Palette.line, 6)
        box(118, 116, 116, 13, 6, Palette.quiet)
        for (x, width, height) in [(38.0, 26.0, 16.0), (80, 26, 22), (258, 34, 30)] {
            line([(x, floor - height / 2), (x + width, floor - height / 2)], Palette.line, 5)
            box(x - 5, floor - height, 11, height, 3, Palette.quiet)
            box(x + width - 6, floor - height, 11, height, 3, Palette.quiet)
        }
        box(300, floor - 36, 36, 36, 18, Palette.pin)
        box(313, floor - 23, 10, 10, 5, Palette.card)
    }

    mutating func rack(x: Double) {
        line([(x, floor), (x, 46), (x + 58, 46), (x + 58, floor)], Palette.line, 5)
        line([(x - 12, 86), (x + 70, 86)], Palette.quiet, 4)
        box(x - 8, 66, 7, 40, 3, Palette.quiet)
        box(x + 59, 66, 7, 40, 3, Palette.quiet)
    }

    mutating func stack(x: Double, height: Double, pin: Int) {
        let top = floor - height
        box(x, top, 30, height, 4, Palette.card)
        for index in 0..<Int((height - 22) / 9) {
            box(x + 4, top + 18 + Double(index) * 9, 22, 6, 2, index < pin ? Palette.quiet : Palette.line)
        }
        line([(x + 15, top + 4), (x + 15, top + 18)], Palette.quiet, 3)
        let y = top + 9 + Double(pin) * 9
        box(x + 22, y, 14, 5, 0, Palette.pin)
        box(x + 33, y - 2.5, 10, 10, 5, Palette.pin)
    }
}
