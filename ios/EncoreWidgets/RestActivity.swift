import ActivityKit
import SwiftUI
import WidgetKit

/// The rest timer on the Lock Screen and in the Dynamic Island.
struct RestActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: RestAttributes.self) { context in
            RestBanner(context: context)
                .activityBackgroundTint(Palette.ink)
                .activitySystemActionForegroundColor(Palette.card)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    NextSet(state: context.state).padding(.leading, 8)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Countdown(context: context, size: 40).padding(.trailing, 8)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    RestBar(state: context.state).padding(.horizontal, 8)
                }
            } compactLeading: {
                Image(systemName: context.attributes.symbol).foregroundStyle(Palette.pin)
            } compactTrailing: {
                Countdown(context: context, size: 16).frame(maxWidth: 44)
            } minimal: {
                Countdown(context: context, size: 13)
            }
            .keylineTint(Palette.pin)
        }
    }
}

private struct RestBanner: View {
    let context: ActivityViewContext<RestAttributes>

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(context.isStale ? context.attributes.overTitle : context.attributes.title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(context.isStale ? Palette.pin : Palette.steel)
            HStack(alignment: .center) {
                NextSet(state: context.state)
                Spacer(minLength: 12)
                Countdown(context: context, size: 52)
            }
            RestBar(state: context.state)
        }
        .padding(16)
        .foregroundStyle(Palette.card)
    }
}

private struct NextSet: View {
    let state: RestAttributes.ContentState

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(state.next).font(.headline.weight(.heavy)).lineLimit(2)
            Text(state.detail).font(.subheadline).foregroundStyle(Palette.steel)
        }
    }
}

/// Counts down on its own. The app does not have to run for it.
///
/// Widgets cannot load the variable font of the app, so this uses the narrow width of the system font.
private struct Countdown: View {
    let context: ActivityViewContext<RestAttributes>
    let size: CGFloat

    var body: some View {
        Text(timerInterval: context.state.start...context.state.end, countsDown: true, showsHours: false)
            .font(.system(size: size, weight: .heavy).width(.condensed))
            .monospacedDigit()
            .multilineTextAlignment(.trailing)
            .foregroundStyle(context.isStale ? Palette.pin : Palette.card)
    }
}

private struct RestBar: View {
    let state: RestAttributes.ContentState

    var body: some View {
        ProgressView(timerInterval: state.start...state.end, countsDown: false) {
            EmptyView()
        } currentValueLabel: {
            EmptyView()
        }
        .tint(Palette.pin)
    }
}
