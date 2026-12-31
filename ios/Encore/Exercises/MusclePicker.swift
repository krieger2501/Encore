import SwiftUI
import TrainingCore

/// The body from the front and from behind. Every muscle can be tapped: it works, it helps, or it does nothing.
struct MusclePicker: View {
    @Binding var direct: Set<Muscle>
    @Binding var indirect: Set<Muscle>

    var body: some View {
        HStack(spacing: 8) {
            MuscleButtons(parts: MusclePart.front, direct: $direct, indirect: $indirect)
            MuscleButtons(parts: MusclePart.back, direct: $direct, indirect: $indirect)
        }
        .sensoryFeedback(.selection, trigger: direct)
        .sensoryFeedback(.selection, trigger: indirect)
    }
}

/// A pair of plates left and right of the middle.
nonisolated private struct MusclePart: Identifiable {
    let muscle: Muscle
    let x, y, width, height: CGFloat
    var radius: CGFloat = 5
    var tilt = 0.0
    var id: String { "\(muscle.rawValue)-\(y)" }

    static let front: [MusclePart] = [
        .init(muscle: .frontDelts, x: 25, y: 34, width: 15, height: 19, radius: 7),
        .init(muscle: .sideDelts, x: 41.5, y: 36, width: 5, height: 15, radius: 2.5),
        .init(muscle: .chest, x: 1.5, y: 31, width: 21.5, height: 25),
        .init(muscle: .abs, x: 1.5, y: 59, width: 12.5, height: 11, radius: 4),
        .init(muscle: .abs, x: 1.5, y: 72.5, width: 12.5, height: 11, radius: 4),
        .init(muscle: .abs, x: 1.5, y: 86, width: 12.5, height: 11, radius: 4),
        .init(muscle: .biceps, x: 29, y: 56, width: 11, height: 27, tilt: -7),
        .init(muscle: .forearms, x: 33.5, y: 86, width: 9, height: 27, radius: 4.5, tilt: -7),
        .init(muscle: .adductors, x: 1.5, y: 103, width: 6, height: 38, radius: 3),
        .init(muscle: .quads, x: 9, y: 103, width: 11.5, height: 59),
        .init(muscle: .abductors, x: 22, y: 104, width: 5, height: 26, radius: 2.5),
        .init(muscle: .calves, x: 4, y: 166, width: 13, height: 34, radius: 6),
    ]

    static let back: [MusclePart] = [
        .init(muscle: .rearDelts, x: 25, y: 34, width: 15, height: 19, radius: 7),
        .init(muscle: .upperBack, x: 1.5, y: 31, width: 21.5, height: 27),
        .init(muscle: .lats, x: 1.5, y: 61, width: 19, height: 25),
        .init(muscle: .lowerBack, x: 1.5, y: 89, width: 14.5, height: 13, radius: 4),
        .init(muscle: .triceps, x: 29, y: 56, width: 11, height: 27, tilt: -7),
        .init(muscle: .forearms, x: 33.5, y: 86, width: 9, height: 27, radius: 4.5, tilt: -7),
        .init(muscle: .glutes, x: 1.5, y: 105, width: 18, height: 20, radius: 7),
        .init(muscle: .hamstrings, x: 3, y: 128, width: 16, height: 35, radius: 6),
        .init(muscle: .calves, x: 4, y: 166, width: 13, height: 34, radius: 6),
    ]
}

private struct MuscleButtons: View {
    let parts: [MusclePart]
    @Binding var direct: Set<Muscle>
    @Binding var indirect: Set<Muscle>

    private static let size = CGSize(width: 100, height: 202)
    /// Narrow muscles are easier to hit with some room around them.
    private static let slack: CGFloat = 2

    var body: some View {
        GeometryReader { geometry in
            let scale = geometry.size.width / Self.size.width
            ZStack(alignment: .topLeading) {
                Circle().fill(Palette.ink).frame(width: 25 * scale, height: 25 * scale).position(x: 50 * scale, y: 15 * scale)
                ForEach(parts) { part in
                    plate(part, side: 1, scale)
                    plate(part, side: -1, scale)
                }
            }
        }
        .aspectRatio(Self.size.width / Self.size.height, contentMode: .fit)
        .accessibilityElement(children: .contain)
    }

    private func plate(_ part: MusclePart, side: CGFloat, _ scale: CGFloat) -> some View {
        Button { tap(part.muscle) } label: {
            RoundedRectangle(cornerRadius: part.radius * scale)
                .fill(direct.contains(part.muscle) ? Palette.work : indirect.contains(part.muscle) ? Palette.workLight : Palette.track)
                .frame(width: part.width * scale, height: part.height * scale)
                .rotationEffect(.degrees(part.tilt * side))
                .padding(Self.slack)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .position(x: (50 + side * (part.x + part.width / 2)) * scale, y: (part.y + part.height / 2) * scale)
        // Left and right are the same muscle.
        .accessibilityHidden(side < 0)
        .accessibilityLabel(Text(part.muscle.name))
        .accessibilityValue(
            direct.contains(part.muscle) ? Text("Works fully") : indirect.contains(part.muscle) ? Text("Helps") : Text("Does nothing"))
        .accessibilityIdentifier("muscle-\(part.muscle.rawValue)")
    }

    private func tap(_ muscle: Muscle) {
        if direct.remove(muscle) != nil {
            indirect.insert(muscle)
        } else if indirect.remove(muscle) == nil {
            direct.insert(muscle)
        }
    }
}
