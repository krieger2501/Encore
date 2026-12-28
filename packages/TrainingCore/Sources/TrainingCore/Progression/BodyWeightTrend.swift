/// What the user wants to do with their body weight right now.
public enum Phase: String, CaseIterable, Codable, Sendable {
    case leaner, hold, build

    /// Change per week that fits, as a share of the body weight.
    public var weeklyChange: ClosedRange<Double> {
        switch self {
        case .leaner: -0.01 ... -0.0025
        case .hold: -0.0025...0.0025
        case .build: 0.0015...0.005
        }
    }

    /// How long before it is worth looking back.
    public static let usualWeeks = 12

    /// Cardio sessions per week to start with.
    public var cardioPerWeek: Int { self == .leaner ? 2 : 1 }

    /// Keeping the strength while the body gets lighter is what this phase is about.
    public var countsHeldAsWin: Bool { self == .leaner }
}

/// Looks through the daily ups and downs of the scale.
public struct BodyWeightTrend: Equatable, Sendable {
    public struct Entry: Hashable, Sendable {
        /// Whole days before today.
        public var daysAgo: Int
        public var weight: Weight

        public init(daysAgo: Int, weight: Weight) {
            self.daysAgo = daysAgo
            self.weight = weight
        }
    }

    public enum Verdict: Equatable, Sendable {
        /// Not enough values for a direction.
        case tooEarly
        case onTrack, tooLow, tooHigh
    }

    /// The direction is taken from this many days.
    public static let window = 28

    /// Oldest first.
    public let entries: [Entry]

    public init(_ entries: [Entry]) {
        self.entries = entries.sorted { $0.daysAgo > $1.daysAgo }
    }

    /// Only what happened since then. A new goal must not be judged by the weeks before it.
    public func since(daysAgo: Int) -> BodyWeightTrend {
        BodyWeightTrend(entries.filter { $0.daysAgo <= daysAgo })
    }

    /// Average of the seven days that end on this day.
    public func average(daysAgo: Int = 0) -> Weight? {
        let week = entries.filter { $0.daysAgo >= daysAgo && $0.daysAgo < daysAgo + 7 }
        guard !week.isEmpty else { return nil }
        return Weight(grams: week.reduce(0) { $0 + $1.weight.grams } / week.count)
    }

    /// Direction of the last four weeks. Needs four values over at least ten days.
    public var changePerWeek: Weight? {
        slope(values: 4, days: 10).map { Weight(grams: Int(($0.gramsPerDay * 7).rounded())) }
    }

    /// The line through the last four weeks, and how sure it is.
    func slope(values: Int, days: Int) -> (gramsPerDay: Double, error: Double)? {
        let recent = entries.filter { $0.daysAgo < Self.window }
        guard let first = recent.first, let last = recent.last, recent.count >= values,
            first.daysAgo - last.daysAgo >= days
        else { return nil }
        let count = Double(recent.count)
        let days = recent.map { -Double($0.daysAgo) }
        let grams = recent.map { Double($0.weight.grams) }
        let meanDay = days.reduce(0, +) / count
        let mean = grams.reduce(0, +) / count
        let shared = zip(days, grams).reduce(0) { $0 + ($1.0 - meanDay) * ($1.1 - mean) }
        let spread = days.reduce(0) { $0 + ($1 - meanDay) * ($1 - meanDay) }
        let slope = shared / spread
        let misses = zip(days, grams).reduce(0) { sum, point in
            let miss = point.1 - mean - slope * (point.0 - meanDay)
            return sum + miss * miss
        }
        return (slope, (misses / max(1, count - 2) / spread).squareRoot())
    }

    public func verdict(for phase: Phase) -> Verdict {
        guard let change = changePerWeek, let weight = entries.last?.weight, weight > .zero else { return .tooEarly }
        let share = Double(change.grams) / Double(weight.grams)
        if share < phase.weeklyChange.lowerBound { return .tooLow }
        if share > phase.weeklyChange.upperBound { return .tooHigh }
        return .onTrack
    }
}
