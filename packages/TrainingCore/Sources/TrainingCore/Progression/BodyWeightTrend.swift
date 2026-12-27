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

    /// Average of the seven days that end on this day.
    public func average(daysAgo: Int = 0) -> Weight? {
        let week = entries.filter { $0.daysAgo >= daysAgo && $0.daysAgo < daysAgo + 7 }
        guard !week.isEmpty else { return nil }
        return Weight(grams: week.reduce(0) { $0 + $1.weight.grams } / week.count)
    }

    /// Slope of the last four weeks. Needs four values over at least ten days.
    public var changePerWeek: Weight? {
        let recent = entries.filter { $0.daysAgo < Self.window }
        guard let first = recent.first, let last = recent.last, recent.count >= 4,
            first.daysAgo - last.daysAgo >= 10
        else { return nil }
        let count = Double(recent.count)
        let days = recent.map { -Double($0.daysAgo) }
        let grams = recent.map { Double($0.weight.grams) }
        let meanDay = days.reduce(0, +) / count
        let mean = grams.reduce(0, +) / count
        let shared = zip(days, grams).reduce(0) { $0 + ($1.0 - meanDay) * ($1.1 - mean) }
        let spread = days.reduce(0) { $0 + ($1 - meanDay) * ($1 - meanDay) }
        return Weight(grams: Int((shared / spread * 7).rounded()))
    }

    public func verdict(for phase: Phase) -> Verdict {
        guard let change = changePerWeek, let weight = entries.last?.weight, weight > .zero else { return .tooEarly }
        let share = Double(change.grams) / Double(weight.grams)
        if share < phase.weeklyChange.lowerBound { return .tooLow }
        if share > phase.weeklyChange.upperBound { return .tooHigh }
        return .onTrack
    }
}
