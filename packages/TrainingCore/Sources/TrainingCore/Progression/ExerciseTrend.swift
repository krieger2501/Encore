/// One strength trend for an exercise that is trained on several machines.
///
/// Loads on different machines cannot be compared. Each machine therefore joins the trend at its
/// current level and afterwards only contributes its own relative change.
public enum ExerciseTrend {
    public struct Entry: Sendable {
        public var machineID: String
        public var estimatedStrength: Double

        public init(machineID: String, estimatedStrength: Double) {
            self.machineID = machineID
            self.estimatedStrength = estimatedStrength
        }
    }

    /// Returns one index value per entry. The first entry is 1.0, so 1.12 means 12 % stronger.
    /// Entries without a positive strength leave the index unchanged.
    /// - Parameter entries: Best estimated strength per session, oldest first.
    public static func index(for entries: [Entry]) -> [Double] {
        var level = 1.0
        var scale: [String: Double] = [:]
        return entries.map { entry in
            guard entry.estimatedStrength > 0 else { return level }
            let factor = scale[entry.machineID] ?? level / entry.estimatedStrength
            scale[entry.machineID] = factor
            level = entry.estimatedStrength * factor
            return level
        }
    }
}

extension ExerciseTrend {
    /// A little below still counts as held. Good and bad days differ by about this much.
    static let heldTolerance = 0.03

    /// Whether the newest value keeps up with the last one before the period. `nil` without a value to compare with.
    public static func isHeld(index: [Double], daysAgo: [Int], period: Int = 21) -> Bool? {
        guard index.count == daysAgo.count, let newest = index.last, let newestDay = daysAgo.last, newestDay < period,
            let before = daysAgo.lastIndex(where: { $0 >= period })
        else { return nil }
        return newest >= index[before] * (1 - heldTolerance)
    }

    /// The same since a point in time. Without a session before it, the first one after it counts.
    public static func isHeld(index: [Double], daysAgo: [Int], since start: Int) -> Bool? {
        guard index.count == daysAgo.count, let newest = index.last, let newestDay = daysAgo.last, newestDay < start else { return nil }
        let before = daysAgo.lastIndex { $0 >= start } ?? 0
        guard before < index.count - 1 else { return nil }
        return newest >= index[before] * (1 - heldTolerance)
    }
}
