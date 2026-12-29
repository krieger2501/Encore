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

    /// The number to show. Pounds are rounded to a tenth, so 45 lb never read as 44.99.
    public func value(of weight: Weight) -> Double {
        switch self {
        case .kilograms: Double(weight.grams / 10) / 100
        case .pounds: (Double(weight.grams) / Self.gramsPerPound * 10).rounded() / 10
        }
    }
}
