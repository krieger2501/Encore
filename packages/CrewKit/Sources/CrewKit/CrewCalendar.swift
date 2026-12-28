import Foundation

/// Weeks and months as the server counts them: Monday first, everywhere.
extension Calendar {
    public static var crew: Calendar { crew(in: .current) }

    static func crew(in timeZone: TimeZone) -> Calendar {
        var calendar = Calendar(identifier: .iso8601)
        calendar.timeZone = timeZone
        return calendar
    }

    public func monday(of date: Date) -> Date { dateInterval(of: .weekOfYear, for: date)?.start ?? date }
    public func firstOfMonth(of date: Date) -> Date { dateInterval(of: .month, for: date)?.start ?? date }

    /// "2026-12-28", in the time zone of this calendar
    public func crewDay(_ date: Date) -> String {
        date.formatted(Date.ISO8601FormatStyle(timeZone: timeZone).year().month().day())
    }
}

extension CrewProgress.Week {
    public init(starting monday: Date, plates: Int, days: TrainingDays, isAway: Bool = false) {
        self.init(monday: Calendar.crew.crewDay(monday), plates: plates, days: days, isAway: isAway)
    }
}

extension CrewProgress.Month {
    public init(starting first: Date, kilograms: Int) {
        self.init(first: Calendar.crew.crewDay(first), kilograms: kilograms)
    }
}
