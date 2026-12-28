import SwiftUI

/// Counts down on its own. The app does not have to run for it.
///
/// Widgets cannot load the variable font of the app, so this uses the narrow width of the system font.
struct Countdown: View {
    let time: ClosedRange<Date>
    let isOver: Bool
    let size: CGFloat

    var body: some View {
        Text(timerInterval: time, countsDown: true, showsHours: false)
            .font(.system(size: size, weight: .heavy).width(.condensed))
            .monospacedDigit()
            .multilineTextAlignment(.trailing)
            .foregroundStyle(isOver ? Palette.pin : Palette.card)
    }
}

struct TimeBar: View {
    let time: ClosedRange<Date>

    var body: some View {
        ProgressView(timerInterval: time, countsDown: false) {
            EmptyView()
        } currentValueLabel: {
            EmptyView()
        }
        .tint(Palette.pin)
    }
}

struct NameAndDetail: View {
    let name: String
    let detail: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(name).font(.headline.weight(.heavy)).lineLimit(2).minimumScaleFactor(0.8)
            Text(detail).font(.subheadline).foregroundStyle(Palette.steel).lineLimit(1)
        }
    }
}
