/// A plan with fixed weekdays. Weekdays are counted from Monday, which is 0.
public struct WeekPlan: Equatable, Sendable {
    public enum Status: Equatable, Sendable {
        case free, open, done, missed
    }

    /// The plan day of each weekday, `nil` for free ones.
    public let days: [Int?]
    /// How far each weekday of this week is.
    public let status: [Status]
    public let today: Int

    /// - Parameters:
    ///   - days: Seven values, Monday first.
    ///   - today: The weekday of today.
    ///   - trained: What was trained this week, oldest first.
    ///   - excused: Weekdays nobody waits for, for example during time off.
    public init(days: [Int?], today: Int, trained: [(weekday: Int, day: Int)], excused: Set<Int> = []) {
        var status = days.map { $0 == nil ? Status.free : .open }
        var others: [Int] = []
        for workout in trained {
            if days.indices.contains(workout.weekday), days[workout.weekday] == workout.day, status[workout.weekday] == .open {
                status[workout.weekday] = .done
            } else {
                others.append(workout.day)
            }
        }
        // Caught up or done early: it counts for the first weekday that still waits for it.
        for day in others {
            if let weekday = days.indices.first(where: { days[$0] == day && status[$0] == .open }) { status[weekday] = .done }
        }
        for weekday in days.indices where weekday < today && status[weekday] == .open {
            status[weekday] = excused.contains(weekday) ? .free : .missed
        }
        self.days = days
        self.status = status
        self.today = today
    }

    /// The plan day that is up today. `nil` if today is free, or if it was done early.
    public var due: Int? { status.indices.contains(today) && status[today] == .open ? days[today] : nil }

    /// Plan days of this week that were missed, oldest first.
    public var missed: [Int] { status.indices.filter { status[$0] == .missed }.compactMap { days[$0] } }

    /// Good weekdays for a number of workouts, with rest in between as far as possible.
    public static func spread(_ count: Int) -> [Int] {
        switch count {
        case ...0: []
        case 1: [0]
        case 2: [0, 3]
        case 3: [0, 2, 4]
        case 4: [0, 1, 3, 4]
        case 5: [0, 1, 3, 4, 5]
        case 6: [0, 1, 2, 3, 4, 5]
        default: Array(0..<7)
        }
    }
}
