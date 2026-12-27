/// A wall-clock time without a time zone.
///
/// Exports from other apps rarely state a zone, so the importer keeps what the file says
/// and leaves the conversion to the caller.
public struct LocalTimestamp: Hashable, Comparable, Codable, Sendable, CustomStringConvertible {
    public let year, month, day, hour, minute: Int

    public init(year: Int, month: Int, day: Int, hour: Int, minute: Int) {
        self.year = year
        self.month = month
        self.day = day
        self.hour = hour
        self.minute = minute
    }

    public static func < (lhs: Self, rhs: Self) -> Bool {
        (lhs.year, lhs.month, lhs.day, lhs.hour, lhs.minute) < (rhs.year, rhs.month, rhs.day, rhs.hour, rhs.minute)
    }

    public var description: String {
        func padded(_ value: Int) -> String { value < 10 ? "0\(value)" : "\(value)" }
        return "\(year)-\(padded(month))-\(padded(day)) \(padded(hour)):\(padded(minute))"
    }
}
