/// How many repetitions would have been left. Only asked when the numbers alone do not tell enough.
public enum Effort: String, CaseIterable, Codable, Sendable {
    /// Many more
    case easy
    /// Two or three more
    case right
    /// None
    case hard
}

extension Effort {
    /// From here on a step is so large that it is worth asking first.
    static let largeStep = 0.1

    /// Whether the way from one load to the next one is a large one.
    public static func isLargeStep(from load: Weight, to next: Weight, baseLoad: Weight = .zero) -> Bool {
        let total = (load + baseLoad).grams
        return total > 0 && Double((next - load).grams) / Double(total) > largeStep
    }
}
