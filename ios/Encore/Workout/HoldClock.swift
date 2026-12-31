import SwiftUI
import TrainingCore

/// An exercise that is held right now. The first seconds are for getting into position.
struct Hold: Equatable {
    let slotID: UUID
    let startedAt: Date

    /// Negative while getting ready.
    func seconds(at date: Date) -> Int {
        Int(date.timeIntervalSince(startedAt).rounded(.down)) - HoldAdvisor.secondsToGetReady
    }
}

/// The time so far in large, readable from the floor.
struct HoldClock: View {
    let hold: Hold
    let goal: Int

    private static let steps = 10

    var body: some View {
        TimelineView(.periodic(from: hold.startedAt, by: 1)) { context in
            let seconds = hold.seconds(at: context.date)
            VStack(alignment: .leading, spacing: 16) {
                Text(seconds < 0 ? "\(-seconds)" : clockLabel(seconds))
                    .textStyle(.numberHero)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .foregroundStyle(seconds >= goal ? Palette.pinText : Palette.ink)
                HStack(spacing: 4) {
                    ForEach(0..<Self.steps, id: \.self) { step in
                        RoundedRectangle(cornerRadius: Metrics.Radius.plate)
                            .fill(color(of: step, after: seconds))
                            .frame(height: Metrics.Height.touch)
                    }
                }
                .accessibilityHidden(true)
                Text(hint(seconds)).textStyle(.body).foregroundStyle(Palette.quiet)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .sensoryFeedback(trigger: seconds) { _, new in
                new == 0 ? .start : new == goal ? .success : new < 0 ? .selection : nil
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("hold")
    }

    /// The bar that fills right now is yellow.
    private func color(of step: Int, after seconds: Int) -> Color {
        let filled = Double(max(0, seconds)) / Double(max(1, goal)) * Double(Self.steps)
        if seconds >= goal || Double(step + 1) <= filled { return Palette.plate }
        return seconds >= 0 && step == Int(filled) ? Palette.pin : Palette.track
    }

    private func hint(_ seconds: Int) -> String {
        if seconds < 0 { return localized("Get into position, the time starts in a moment") }
        return seconds < goal ? localized("\(goal - seconds) s to your goal") : localized("That's your goal. Hold on as long as you can")
    }
}
