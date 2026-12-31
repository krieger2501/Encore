/// How heavy an exercise is done. One choice instead of a lower and an upper end. Encore picks it, the user can change it.
public enum RepLevel: String, CaseIterable, Codable, Sendable {
    case heavy, medium, light

    public var range: ClosedRange<Int> {
        switch self {
        case .heavy: 5...8
        case .medium: 8...12
        case .light: 10...15
        }
    }

    /// The level closest to a range, for plans from friends and from older versions.
    public init(closestTo range: ClosedRange<Int>) {
        func distance(_ level: RepLevel) -> Int {
            abs(level.range.lowerBound - range.lowerBound) + abs(level.range.upperBound - range.upperBound)
        }
        self = Self.allCases.min { distance($0) < distance($1) } ?? .medium
    }

    /// Whatever needs a long rest is worth heavy sets. Small muscles that tire a joint quickly are better off light.
    public static func usual(for exercise: ExerciseDefinition) -> RepLevel {
        if Rest.seconds(for: exercise) >= Rest.medium { return .heavy }
        let small: Set<Muscle> = [.sideDelts, .rearDelts, .calves, .abs, .forearms]
        return exercise.direct.isSubset(of: small) ? .light : .medium
    }

    /// Another load for the same muscles, when nothing moves any more.
    public var other: RepLevel {
        switch self {
        case .heavy, .light: .medium
        case .medium: .heavy
        }
    }
}
