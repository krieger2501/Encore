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
                    Text(DayName.short(day.name))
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

/// Days like "Full Body A" and "Full Body B" only differ in their last letter, so that one always has to be seen.
enum DayName {
    /// "A" in "Full Body A"
    static func mark(of name: String) -> String? {
        let words = name.split(separator: " ")
        guard words.count > 1, let last = words.last, last.count <= 2 else { return nil }
        return String(last)
    }

    /// "Ganzk. A", for a seventh of the screen. Names in several long words stay, any part could be the one that matters.
    static func short(_ name: String) -> String {
        let mark = mark(of: name)
        let words = name.split(separator: " ")
        guard name.count > 8, let first = words.first, mark != nil || words.count == 1 else { return name }
        let start = first.count > 6 ? first.prefix(5) + "." : first
        return mark.map { "\(start) \($0)" } ?? String(start)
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
            case .missed: plate.strokeBorder(Palette.line, style: .init(lineWidth: 2, dash: [4]))
            case .rest: plate.fill(Palette.line).frame(height: 4)
            case .off: plate.fill(Palette.track).frame(height: 4)
            }
            if state == .done || state == .doneToday {
                Image(systemName: "checkmark")
                    .textStyle(.caption)
                    .imageScale(.small)
                    .foregroundStyle(state == .done ? Palette.onInk : Palette.onPin)
            }
        }
        .frame(height: 20)
    }
}
