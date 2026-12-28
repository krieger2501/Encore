/// Something heavy to compare the moved weight with.
public enum Yardstick: String, CaseIterable, Sendable {
    case car, elephant, bus, locomotive, whale, jumbo, rocket

    /// Rounded values that are easy to believe.
    public var tonnes: Double {
        switch self {
        case .car: 1.5
        case .elephant: 6
        case .bus: 18
        case .locomotive: 84
        case .whale: 150
        case .jumbo: 400
        case .rocket: 2900
        }
    }

    /// The largest thing that fits at least once, and how often.
    public static func fitting(_ tonnes: Double) -> (yardstick: Yardstick, count: Int)? {
        allCases.last { $0.tonnes <= tonnes * 1.05 }.map { ($0, max(1, Int((tonnes / $0.tonnes).rounded()))) }
    }
}

/// Turns loads into a staircase of plates.
public enum Staircase {
    public static let lowest = 4
    public static let highest = 11

    /// Plates per load. The lowest load stands on a base, every step of the machine adds one plate.
    /// If that gets too high, several steps share a plate.
    public static func plates(for loads: [Weight], step: Weight) -> [Int] {
        guard let low = loads.min(), let high = loads.max() else { return [] }
        let steps = max(1, (high - low).grams / max(1, step.grams))
        let scale = min(1, Double(highest - lowest) / Double(steps))
        return loads.map { load in
            lowest + Int((Double((load - low).grams) / Double(max(1, step.grams)) * scale).rounded())
        }
    }
}
