import SwiftUI
import TrainingCore

/// The course of a session: wide is long, high is fast. Fast parts are blue, the current one is yellow.
struct IntervalBars: View {
    let load: CardioLoad
    /// The phase that is running. Without one, everything is shown as planned.
    var current: Int?

    var body: some View {
        let phases = load.phases
        let total = Double(max(1, phases.reduce(0) { $0 + $1.seconds }))
        GeometryReader { area in
            let gap = 3.0
            let width = area.size.width - gap * Double(phases.count - 1)
            HStack(alignment: .bottom, spacing: gap) {
                ForEach(phases.indices, id: \.self) { index in
                    RoundedRectangle(cornerRadius: Metrics.Radius.plate)
                        .fill(color(index, phases[index]))
                        .frame(
                            width: width * Double(phases[index].seconds) / total,
                            height: area.size.height * height(phases[index]))
                }
            }
            .frame(maxHeight: .infinity, alignment: .bottom)
        }
        .accessibilityElement()
        .accessibilityLabel(Text("Course: \(load.summary)"))
    }

    private func height(_ phase: CardioPhase) -> Double {
        if phase.kind == .fast { return 1 }
        guard let speed = phase.speed, let fast = load.speed, fast > 0 else { return 0.45 }
        return min(0.85, max(0.2, 0.82 * Double(speed) / Double(fast)))
    }

    private func color(_ index: Int, _ phase: CardioPhase) -> Color {
        if let current {
            if index == current { return Palette.pin }
            if index > current { return Palette.raised }
        }
        return phase.kind == .fast ? Palette.work : Palette.darkSteel
    }
}
