import SwiftUI
import TrainingCore

/// One small body per kind of training day. Blue is what gets trained.
struct BodyMaps: View {
    let days: [(name: String, exerciseIDs: [String])]

    private struct Map: Identifiable {
        let name: String
        let parts: Set<BodyPart>
        var id: String { name }
    }

    var body: some View {
        HStack(alignment: .bottom, spacing: maps.count > 4 ? 8 : 24) {
            if maps.isEmpty {
                map(Map(name: "", parts: []))
            } else {
                ForEach(maps) { map($0) }
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityHidden(true)
    }

    private func map(_ map: Map) -> some View {
        VStack(spacing: 8) {
            BodyMap(parts: map.parts).aspectRatio(80 / 134, contentMode: .fit)
            if !map.name.isEmpty { Text(map.name).textStyle(.caption).lineLimit(1).minimumScaleFactor(0.7) }
        }
    }

    /// Days that train the same are shown once: "Torso A" and "Torso B" become "Torso".
    private var maps: [Map] {
        var maps: [Map] = []
        for day in days {
            var name = day.name
            for suffix in [" A", " B", " C"] where name.hasSuffix(suffix) { name.removeLast(2) }
            guard !maps.contains(where: { $0.name == name }) else { continue }
            maps.append(Map(name: name, parts: BodyPart.parts(of: day.exerciseIDs)))
        }
        return Array(maps.prefix(5))
    }
}

nonisolated enum BodyPart {
    case torso, arms, legs

    static func parts(of exerciseIDs: [String]) -> Set<BodyPart> {
        Set(exerciseIDs.compactMap { ExerciseCatalog.definition(id: $0)?.region }.map { region in
            switch region {
            case .chest, .back, .shoulders, .core: BodyPart.torso
            case .arms: .arms
            case .legs: .legs
            }
        })
    }
}

struct BodyMap: View {
    let parts: Set<BodyPart>

    var body: some View {
        Canvas { context, size in
            let scale = size.width / 80
            context.scaleBy(x: scale, y: scale)
            context.translateBy(x: -10, y: 0)

            func line(_ points: [(Double, Double)], _ width: Double, _ part: BodyPart, isFilled: Bool = false) {
                var path = Path()
                path.addLines(points.map { CGPoint(x: $0.0, y: $0.1) })
                let color = GraphicsContext.Shading.color(parts.contains(part) ? Palette.work : Palette.ink)
                if isFilled {
                    path.closeSubpath()
                    context.fill(path, with: color)
                }
                context.stroke(path, with: color, style: .init(lineWidth: width, lineCap: .round, lineJoin: .round))
            }

            context.fill(Path(ellipseIn: CGRect(x: 40, y: 3, width: 20, height: 20)), with: .color(Palette.ink))
            line([(36, 32), (64, 32), (60, 66), (40, 66)], 9, .torso, isFilled: true)
            for side in [-1.0, 1] {
                line([(50 + side * 22, 34), (50 + side * 28, 54), (50 + side * 29, 74)], 9, .arms)
                line([(50 + side * 8, 79), (50 + side * 10, 101)], 13, .legs)
                line([(50 + side * 10, 101), (50 + side * 11, 126)], 9, .legs)
            }
        }
    }
}
