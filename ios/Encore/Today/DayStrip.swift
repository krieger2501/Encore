import SwiftUI
import TrainingStore

/// Seven real days in a row: what was, what is up today, and what comes next.
struct DayStrip: View {
    let days: [StripDay]

    var body: some View {
        HStack(alignment: .top, spacing: 4) {
            ForEach(days) { day in
                VStack(spacing: 4) {
                    Text(weekday(of: day))
                        .textStyle(isToday(day) ? .dayStrong : .day)
                        .foregroundStyle(isToday(day) ? Palette.ink : Palette.quiet)
                    StripPlate(state: day.state)
                    Text(day.name)
                        .textStyle(isToday(day) ? .dayStrong : .day)
                        .foregroundStyle(isToday(day) ? Palette.ink : Palette.quiet)
                }
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .frame(maxWidth: .infinity)
                .accessibilityElement()
                .accessibilityLabel(Text(verbatim: "\(fullWeekday(of: day)): \(description(of: day))"))
            }
        }
        .frame(maxWidth: .infinity)
        .contentShape(.rect)
    }

    private func isToday(_ day: StripDay) -> Bool { Calendar.current.isDateInToday(day.date) }

    /// "Mo", or "Today"
    private func weekday(of day: StripDay) -> String {
        isToday(day) ? localized("Today") : String(day.date.formatted(style(.abbreviated)).prefix(AppLanguage.current == .german ? 2 : 3))
    }

    private func fullWeekday(of day: StripDay) -> String {
        isToday(day) ? localized("Today") : day.date.formatted(style(.wide))
    }

    private func style(_ weekday: Date.FormatStyle.Symbol.Weekday) -> Date.FormatStyle {
        .dateTime.weekday(weekday).locale(AppLanguage.current.locale)
    }

    private func description(of day: StripDay) -> String {
        switch day.state {
        case .done, .doneToday: localized("\(day.name), done")
        case .missed: localized("\(day.name), missed")
        case .off: localized("nothing planned")
        case .today, .open, .rest: day.name
        }
    }
}

private struct StripPlate: View {
    let state: StripDay.State

    var body: some View {
        let plate = RoundedRectangle(cornerRadius: Metrics.Radius.plate)
        ZStack {
            switch state {
            case .done: plate.fill(Palette.ink)
            case .today, .doneToday: plate.fill(Palette.pin)
            case .open: plate.strokeBorder(Palette.ink, lineWidth: 2)
            case .missed: plate.strokeBorder(Palette.darkSteel, style: .init(lineWidth: 2, dash: [4]))
            case .rest: plate.fill(Palette.darkSteel).frame(height: 4)
            case .off: plate.fill(Palette.steel).frame(height: 4)
            }
            if state == .done || state == .doneToday {
                Image(systemName: "checkmark")
                    .textStyle(.caption)
                    .imageScale(.small)
                    .foregroundStyle(state == .done ? Palette.card : Palette.ink)
            }
        }
        .frame(height: 20)
    }
}
