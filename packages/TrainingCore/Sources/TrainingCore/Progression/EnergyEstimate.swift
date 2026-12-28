/// What the scale says about eating, without anybody writing down food. Kilocalories per day, below zero means less than needed.
public struct EnergyEstimate: Equatable, Sendable {
    /// A kilogram of body weight is about this much energy. Rough, water and glycogen weigh something too.
    static let kilocaloriesPerKilogram = 7700.0
    /// Nobody can know it better than this.
    static let leastMargin = 150.0
    static let step = 50.0

    public let middle: Int
    /// Where the real value probably is.
    public let range: ClosedRange<Int>

    /// Needs eight values over at least 18 days. Before that, water moves the scale more than food.
    public init?(_ trend: BodyWeightTrend) {
        guard let slope = trend.slope(values: 8, days: 18) else { return nil }
        let perGram = Self.kilocaloriesPerKilogram / 1000
        let middle = slope.gramsPerDay * perGram
        let margin = max(Self.leastMargin, 2 * slope.error * perGram)
        self.middle = Self.rounded(middle)
        range = Self.rounded(middle - margin)...Self.rounded(middle + margin)
    }

    /// The range that fits a phase at this body weight.
    public static func range(for phase: Phase, at weight: Weight) -> ClosedRange<Int> {
        let perDay = weight.kilograms * kilocaloriesPerKilogram / 7
        return rounded(phase.weeklyChange.lowerBound * perDay)...rounded(phase.weeklyChange.upperBound * perDay)
    }

    private static func rounded(_ value: Double) -> Int { Int((value / step).rounded() * step) }
}

/// A day of protein in portions of about 30 g. Good enough, and nobody has to weigh anything.
public enum Protein {
    public static let gramsPerPortion = 30
    /// Grams per kilogram of body weight that are enough for building and keeping muscle.
    static let gramsPerKilogram = 1.6

    public static func portions(for weight: Weight) -> Int {
        min(6, max(3, Int((weight.kilograms * gramsPerKilogram / Double(gramsPerPortion)).rounded())))
    }
}
