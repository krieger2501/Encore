import SwiftUI
import TrainingCore

/// The picture of an exercise. Blue shows the working muscle.
struct ExerciseFigure: View {
    @Environment(\.accessibilityReduceMotion) private var reducesMotion
    let exerciseID: String
    var isOnDark = false
    /// The outline of the arms has to match the background.
    var isOnYellow = false
    /// Shows a few repetitions, then stops. A tap starts them again.
    var isMoving = false
    /// Points per unit of the drawing. The pictures are cut differently, so without it the person is larger in some of them.
    var scale: CGFloat?

    @State private var start = Date.now
    @State private var isPaused = false

    private static let secondsPerRep = 2.8
    private static let reps = 5.0
    /// Moving pictures keep UI tests waiting.
    private static let isStill = ProcessInfo.processInfo.arguments.contains("-inMemory")

    var body: some View {
        let definition = ExerciseCatalog.definition(id: exerciseID)
        if let figure = Figure.all[definition?.figureID ?? exerciseID] {
            let muscles = definition?.direct ?? []
            let rests = !isMoving || isPaused || reducesMotion || Self.isStill
            TimelineView(.animation(minimumInterval: 1 / 30, paused: rests)) { context in
                let time = context.date.timeIntervalSince(start) / Self.secondsPerRep
                let t = rests ? 0.35 * (isMoving ? 0 : 1) : (1 - cos(time * 2 * .pi)) / 2
                FigureCanvas(figure: figure, muscles: muscles, t: t, isOnDark: isOnDark, isOnYellow: isOnYellow)
            }
            .aspectRatio(figure.bounds.width / figure.bounds.height, contentMode: .fit)
            .frame(maxWidth: scale.map { figure.bounds.width * $0 })
            .contentShape(.rect)
            .task(id: start) {
                guard isMoving, !Self.isStill else { return }
                isPaused = false
                try? await Task.sleep(for: .seconds(Self.secondsPerRep * Self.reps))
                isPaused = true
            }
            .accessibilityHidden(true)
        }
    }
}

private struct FigureCanvas: View {
    let figure: Figure
    let muscles: Set<Muscle>
    let t: Double
    let isOnDark: Bool
    let isOnYellow: Bool

    var body: some View {
        Canvas { context, size in
            let bounds = figure.bounds
            let scale = size.width / bounds.width
            context.scaleBy(x: scale, y: scale)
            context.translateBy(x: -bounds.minX, y: -bounds.minY)
            for stroke in FigureRig(figure, muscles: muscles, t: t).strokes {
                draw(stroke, in: &context)
            }
        }
    }

    private func draw(_ stroke: FigureRig.Stroke, in context: inout GraphicsContext) {
        let color = color(for: stroke.role)
        guard stroke.points.count > 1 else {
            let center = stroke.points[0]
            let radius = stroke.width / 2
            let circle = CGRect(x: center.x - radius, y: center.y - radius, width: 2 * radius, height: 2 * radius)
            context.fill(Path(ellipseIn: circle), with: .color(color))
            if stroke.role == .plate {
                context.stroke(Path(ellipseIn: circle.insetBy(dx: 2, dy: 2)), with: .color(Palette.darkSteel), lineWidth: 4)
            }
            return
        }
        var path = Path()
        path.addLines(stroke.points)
        if stroke.isFilled {
            path.closeSubpath()
            context.fill(path, with: .color(color))
        }
        context.stroke(
            path, with: .color(color), style: StrokeStyle(lineWidth: stroke.width, lineCap: .round, lineJoin: .round))
    }

    private func color(for role: FigureRig.Role) -> Color {
        switch role {
        case .frame: isOnDark || isOnYellow ? Palette.quiet : Palette.steel
        case .pad: isOnYellow ? Palette.quiet : Palette.darkSteel
        case .move: isOnDark ? Palette.steel : isOnYellow ? Palette.quiet : Palette.darkSteel
        case .farLimb: isOnDark ? Palette.quiet : Palette.darkSteel
        case .body: isOnDark ? Palette.card : Palette.ink
        case .outline: isOnDark ? Palette.ink : isOnYellow ? Palette.pin : Palette.card
        case .muscle: Palette.work
        case .load: isOnDark ? Palette.steel : Palette.darkSteel
        case .plate: Palette.steel
        case .hub: Palette.ink
        }
    }
}
