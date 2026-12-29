/// What is printed on plates and stacks. Everything is stored in grams, whatever the unit is.
public enum WeightUnit: String, CaseIterable, Codable, Sendable {
    case kilograms = "kg"
    case pounds = "lb"

    static let gramsPerPound = 453.59237

    public func weight(_ value: Double) -> Weight {
        switch self {
        case .kilograms: .kilograms(value)
        case .pounds: Weight(grams: Int((value * Self.gramsPerPound).rounded()))
        }
    }

    /// Adding up pounds in whole grams drifts by a gram or two. This takes the gram back, so equal weights stay equal.
    public func exact(_ weight: Weight) -> Weight {
        self == .kilograms ? weight : self.weight(value(of: weight))
    }

    /// The number to show. Pounds are rounded to a tenth, so 45 lb never read as 44.99. What was made for pounds gets one
    /// decimal in kilograms too.
    public func value(of weight: Weight) -> Double {
        switch self {
        case .kilograms: weight.grams % 10 == 0 ? Double(weight.grams) / 1000 : (Double(weight.grams) / 100).rounded() / 10
        case .pounds: (Double(weight.grams) / Self.gramsPerPound * 10).rounded() / 10
        }
    }
}
