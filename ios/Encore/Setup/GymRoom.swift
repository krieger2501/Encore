import SwiftUI

/// A look into the gym: dumbbells, a rack and as many machines as the choice has.
struct GymRoom: View {
    let isLarge: Bool

    var body: some View {
        Canvas { context, size in
            let scale = size.width / 350
            context.scaleBy(x: scale, y: scale)
            var room = Room(context: context)
            room.line([(0, 164), (350, 164)], Palette.raised, 4)
            if isLarge {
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
        .background(Palette.ink, in: .rect(cornerRadius: Metrics.Radius.card))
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
            line([(x, y), (x + width, y)], Palette.darkSteel, 4)
            let height = 12 - Double(row) * 2
            for index in 0..<Int(width / 17) {
                box(x + 4 + Double(index) * 17, y - 2 - height, 12, height, 3, Palette.steel)
            }
        }
        let top = floor - 14 - Double(rows - 1) * 30
        line([(x, floor), (x, top)], Palette.darkSteel, 4)
        line([(x + width, floor), (x + width, top)], Palette.darkSteel, 4)
    }

    mutating func rack(x: Double) {
        line([(x, floor), (x, 46), (x + 58, 46), (x + 58, floor)], Palette.darkSteel, 5)
        line([(x - 12, 86), (x + 70, 86)], Palette.steel, 4)
        box(x - 8, 66, 7, 40, 3, Palette.steel)
        box(x + 59, 66, 7, 40, 3, Palette.steel)
    }

    mutating func stack(x: Double, height: Double, pin: Int) {
        let top = floor - height
        box(x, top, 30, height, 4, Palette.raised)
        for index in 0..<Int((height - 22) / 9) {
            box(x + 4, top + 18 + Double(index) * 9, 22, 6, 2, index < pin ? Palette.steel : Palette.darkSteel)
        }
        line([(x + 15, top + 4), (x + 15, top + 18)], Palette.steel, 3)
        let y = top + 9 + Double(pin) * 9
        box(x + 22, y, 14, 5, 0, Palette.pin)
        box(x + 33, y - 2.5, 10, 10, 5, Palette.pin)
    }
}
