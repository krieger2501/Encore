/// How far away a goal for one exercise is, and when it could be reached.
public enum GoalForecast {
    public struct Point: Sendable {
        public var daysAgo: Int
        /// Estimated strength in kilograms, body weight included where it moves.
        public var strength: Double

        public init(daysAgo: Int, strength: Double) {
            self.daysAgo = daysAgo
            self.strength = strength
        }
    }

    /// Fewer sessions than this say nothing about the pace.
    static let neededSessions = 4
    /// Nobody can look further ahead than this.
    static let mostWeeks = 52

    /// Share of the way from the level at the start to the goal, between 0 and 1.
    public static func progress(start: Double, now: Double, goal: Double) -> Double {
        guard goal > start else { return now >= goal ? 1 : 0 }
        return min(1, max(0, (now - start) / (goal - start)))
    }

    /// Weeks until the goal at the pace of the last sessions. `nil` without a clear trend upwards.
    /// Strength slows down over time, so the pace counts only by two thirds.
    /// - Parameter points: Oldest first.
    public static func weeks(points: [Point], goal: Double) -> Int? {
        let recent = points.filter { $0.daysAgo <= 90 }
        guard recent.count >= neededSessions, let newest = recent.last, newest.strength < goal else { return nil }
        let count = Double(recent.count)
        let meanDay = recent.reduce(0) { $0 - Double($1.daysAgo) } / count
        let mean = recent.reduce(0) { $0 + $1.strength } / count
        let spread = recent.reduce(0) { $0 + square(-Double($1.daysAgo) - meanDay) }
        guard spread > 0 else { return nil }
        let slope = recent.reduce(0) { $0 + (-Double($1.daysAgo) - meanDay) * ($1.strength - mean) } / spread
        guard slope > 0 else { return nil }
        let weeks = (goal - newest.strength) / (slope * 7 * 2 / 3)
        return weeks > Double(mostWeeks) ? nil : max(1, Int(weeks.rounded(.up)))
    }

    private static func square(_ value: Double) -> Double { value * value }
}
