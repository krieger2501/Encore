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
    /// The load for the next set on a machine that is still new.
    public func nextLoad(after load: Weight, on ladder: LoadLadder) -> Weight {
        // Without any load a percentage leads nowhere, and with assistance less is harder.
        func scaled(_ up: Double, _ down: Double) -> Weight { Weight(grams: Int(Double(load.grams) * (load < .zero ? down : up))) }
        switch self {
        case .right:
            return load
        case .easy:
            let next = ladder.next(after: load) ?? load
            return max(next, ladder.closest(notAbove: scaled(1.35, 0.7)) ?? next)
        case .hard:
            // Nothing left means the guess was far off. A small step down would only be the next set to failure.
            let previous = ladder.previous(before: load) ?? load
            return min(previous, ladder.closest(notAbove: scaled(0.65, 1.35)) ?? previous)
        }
    }

    /// From here on a step is so large that it is worth asking first.
    static let largeStep = 0.1

    /// Whether the way from one load to the next one is a large one.
    public static func isLargeStep(from load: Weight, to next: Weight, baseLoad: Weight = .zero) -> Bool {
        let total = (load + baseLoad).grams
        return total > 0 && Double((next - load).grams) / Double(total) > largeStep
    }
}
