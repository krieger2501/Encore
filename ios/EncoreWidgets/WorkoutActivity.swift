import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit

/// The running workout on the Lock Screen and in the Dynamic Island. The set can be finished right there.
struct WorkoutActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: WorkoutAttributes.self) { context in
            WorkoutBanner(context: context)
                .activityBackgroundTint(Palette.ground)
                .activitySystemActionForegroundColor(Palette.ink)
        } dynamicIsland: { context in
            let rest = context.runningRest
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    NameAndDetail(name: context.state.name, detail: rest == nil ? context.state.detail : context.state.restDetail)
                        .padding(.leading, 8)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    BigValue(rest: rest, value: context.state.value, size: 32).padding(.trailing, 8)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    Actions(context: context)
                }
            } compactLeading: {
                Image(systemName: "dumbbell.fill").foregroundStyle(Palette.pin)
            } compactTrailing: {
                BigValue(rest: rest, value: context.state.value, size: 16).frame(maxWidth: 64)
            } minimal: {
                if let rest {
                    Countdown(time: rest, isOver: false, size: 13)
                } else {
                    Image(systemName: "dumbbell.fill").foregroundStyle(Palette.pin)
                }
            }
            .keylineTint(Palette.pin)
        }
    }
}

extension ActivityViewContext<WorkoutAttributes> {
    /// When the rest is over, iOS marks the content as stale and draws it again. Then the next set shows.
    fileprivate var runningRest: ClosedRange<Date>? { isStale ? nil : state.rest }
}

private struct WorkoutBanner: View {
    let context: ActivityViewContext<WorkoutAttributes>

    var body: some View {
        let rest = context.runningRest
        // iOS cuts everything above 160 points, and a long name needs two lines.
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .center) {
                NameAndDetail(name: context.state.name, detail: rest == nil ? context.state.detail : context.state.restDetail)
                Spacer(minLength: 12)
                BigValue(rest: rest, value: context.state.value, size: 44)
            }
            if let rest { TimeBar(time: rest) }
            Actions(context: context)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .foregroundStyle(Palette.ink)
    }
}

/// The time left, or what to lift.
private struct BigValue: View {
    let rest: ClosedRange<Date>?
    let value: String
    let size: CGFloat

    var body: some View {
        if let rest {
            // The clock takes all the room it gets.
            Countdown(time: rest, isOver: false, size: size).frame(maxWidth: size * 2.2)
        } else {
            Text(value).font(.system(size: size, weight: .heavy).width(.condensed)).lineLimit(1).minimumScaleFactor(0.6)
        }
    }
}

private struct Actions: View {
    let context: ActivityViewContext<WorkoutAttributes>

    var body: some View {
        HStack(spacing: 8) {
            if context.runningRest != nil {
                Button(intent: ExtendRestIntent()) { label("+30 s", isMain: false) }.frame(maxWidth: 112)
                Button(intent: EndRestIntent()) { label(context.attributes.endRest, isMain: false) }
            } else if let set = context.state.set {
                Button(intent: FinishSetIntent(set)) { label(set.button, isMain: true) }
            }
        }
        .buttonStyle(.plain)
    }

    private func label(_ text: String, isMain: Bool) -> some View {
        Text(text)
            .font(.headline.weight(.heavy))
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(isMain ? Palette.pin : Palette.card, in: .rect(cornerRadius: 16))
            .foregroundStyle(isMain ? Palette.onPin : Palette.ink)
    }
}
