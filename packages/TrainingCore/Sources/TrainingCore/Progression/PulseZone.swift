/// How hard the heart works, compared to what is usual for the age.
public enum PulseZone: Sendable {
    case easy, moderate, hard

    /// Shares of the highest pulse, as in the guidelines for moderate and vigorous activity.
    static let moderateShare = 0.64
    static let hardShare = 0.77
    /// Where the scale on the screen starts and ends.
    static let scale = 0.51...0.90

    /// An average for the age. Single people can be ten beats away from it, so this is a rough guide only.
    public static func highestPulse(age: Int) -> Double { 208 - 0.7 * Double(age) }

    public init(pulse: Int, age: Int) {
        let share = Double(pulse) / Self.highestPulse(age: age)
        self = share < Self.moderateShare ? .easy : share < Self.hardShare ? .moderate : .hard
    }

    /// Where the pulse is on the scale, from 0 to 1. The three zones have the same width.
    public static func position(pulse: Int, age: Int) -> Double {
        let share = Double(pulse) / highestPulse(age: age)
        return min(1, max(0, (share - scale.lowerBound) / (scale.upperBound - scale.lowerBound)))
    }
}
