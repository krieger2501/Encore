import SwiftUI
import TrainingCore

/// The body from the front and from behind, built from plates. Blue muscles had enough work.
struct MuscleMap: View {
    let work: [Muscle: MuscleWork]

    var body: some View {
        HStack(spacing: 8) {
            MuscleFigure(work: work, isBack: false)
            MuscleFigure(work: work, isBack: true)
        }
        .accessibilityElement()
        .accessibilityLabel(Text(summary))
    }

    private var summary: String {
        func names(_ state: MuscleWork) -> String {
            Muscle.allCases.filter { work[$0] == state && WeekBalance.isWorthNaming($0) }.map(\.name)
                .formatted(.list(type: .and).locale(AppLanguage.current.locale))
        }
        return [(MuscleWork.enough, "Enough"), (.started, "Started"), (.open, "Still open")].compactMap { state, title in
            let names = names(state)
            return names.isEmpty ? nil : "\(localized(String.LocalizationValue(title))): \(names)"
        }
        .joined(separator: ". ")
    }
}

/// One side of the body.
struct MuscleFigure: View {
    let work: [Muscle: MuscleWork]
    let isBack: Bool

    /// A pair of plates left and right of the middle.
    private nonisolated struct Part {
        let x, y, width, height: CGFloat
        var radius: CGFloat = 5
        var tilt = 0.0
        /// `nil` for parts that are not trained on their own.
        var muscle: Muscle?
    }

    private nonisolated static let front: [Part] = [
        Part(x: 25, y: 34, width: 15, height: 19, radius: 7, muscle: .frontDelts),
        Part(x: 1.5, y: 31, width: 21.5, height: 25, muscle: .chest),
        Part(x: 1.5, y: 59, width: 12.5, height: 11, radius: 4, muscle: .abs),
        Part(x: 1.5, y: 72.5, width: 12.5, height: 11, radius: 4, muscle: .abs),
        Part(x: 1.5, y: 86, width: 12.5, height: 11, radius: 4, muscle: .abs),
        Part(x: 29, y: 56, width: 11, height: 27, tilt: -7, muscle: .biceps),
        Part(x: 2, y: 103, width: 18, height: 59, radius: 7, muscle: .quads),
        Part(x: 33.5, y: 86, width: 9, height: 27, radius: 4.5, tilt: -7),
        Part(x: 4, y: 166, width: 13, height: 34, radius: 6, muscle: .calves),
    ]

    private nonisolated static let back: [Part] = [
        Part(x: 25, y: 34, width: 15, height: 19, radius: 7, muscle: .rearDelts),
        Part(x: 1.5, y: 31, width: 21.5, height: 27, muscle: .upperBack),
        Part(x: 1.5, y: 61, width: 19, height: 25, muscle: .lats),
        Part(x: 1.5, y: 89, width: 14.5, height: 13, radius: 4, muscle: .lowerBack),
        Part(x: 29, y: 56, width: 11, height: 27, tilt: -7, muscle: .triceps),
        Part(x: 1.5, y: 105, width: 18, height: 20, radius: 7, muscle: .glutes),
        Part(x: 3, y: 128, width: 16, height: 35, radius: 6, muscle: .hamstrings),
        Part(x: 33.5, y: 86, width: 9, height: 27, radius: 4.5, tilt: -7),
        Part(x: 4, y: 166, width: 13, height: 34, radius: 6, muscle: .calves),
    ]

    var body: some View {
        let work = work
        let parts = isBack ? Self.back : Self.front
        Canvas { context, size in
            let scale = size.width / 92
            context.scaleBy(x: scale, y: scale)
            context.translateBy(x: 46, y: 0)
            context.fill(Path(ellipseIn: CGRect(x: -12.5, y: 2.5, width: 25, height: 25)), with: .color(Palette.ink))
            for part in parts {
                let color = part.muscle.map { Self.color(work[$0] ?? .open) } ?? Palette.ink
                for side in [1.0, -1.0] {
                    let x = side > 0 ? part.x : -part.x - part.width
                    let rect = CGRect(x: x, y: part.y, width: part.width, height: part.height)
                    var turned = context
                    turned.translateBy(x: rect.midX, y: rect.midY)
                    turned.rotate(by: .degrees(part.tilt * side))
                    let plate = CGRect(x: -part.width / 2, y: -part.height / 2, width: part.width, height: part.height)
                    turned.fill(Path(roundedRect: plate, cornerRadius: part.radius), with: .color(color))
                }
            }
        }
        .aspectRatio(92 / 202, contentMode: .fit)
    }

    private nonisolated static func color(_ work: MuscleWork) -> Color {
        switch work {
        case .open: Palette.track
        case .started: Palette.workLight
        case .enough: Palette.work
        }
    }
}
