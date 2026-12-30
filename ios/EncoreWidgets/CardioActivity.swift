import ActivityKit
import SwiftUI
import WidgetKit

/// Cardio with the clock on, on the Lock Screen and in the Dynamic Island.
struct CardioActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: CardioAttributes.self) { context in
            CardioBanner(context: context)
                .activityBackgroundTint(Palette.ground)
                .activitySystemActionForegroundColor(Palette.ink)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    NameAndDetail(name: context.state.name, detail: context.state.detail).padding(.leading, 8)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    countdown(context, size: 40).padding(.trailing, 8)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    TimeBar(time: context.state.time).padding(.horizontal, 8)
                }
            } compactLeading: {
                Image(systemName: "figure.run").foregroundStyle(Palette.pin)
            } compactTrailing: {
                countdown(context, size: 16).frame(maxWidth: 44)
            } minimal: {
                countdown(context, size: 13)
            }
            .keylineTint(Palette.pin)
        }
    }

    private func countdown(_ context: ActivityViewContext<CardioAttributes>, size: CGFloat) -> Countdown {
        Countdown(time: context.state.time, isOver: context.isStale, size: size)
    }
}

private struct CardioBanner: View {
    let context: ActivityViewContext<CardioAttributes>

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(context.isStale ? context.attributes.overTitle : context.attributes.title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(context.isStale ? Palette.pin : Palette.quiet)
            HStack(alignment: .center) {
                NameAndDetail(name: context.state.name, detail: context.state.detail)
                Spacer(minLength: 12)
                Countdown(time: context.state.time, isOver: context.isStale, size: 52)
            }
            TimeBar(time: context.state.time)
        }
        .padding(16)
        .foregroundStyle(Palette.ink)
    }
}

extension CardioAttributes.ContentState {
    fileprivate var time: ClosedRange<Date> { start...max(start, end) }
}
