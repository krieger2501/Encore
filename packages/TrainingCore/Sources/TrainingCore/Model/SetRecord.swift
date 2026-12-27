/// One finished working set.
public struct SetRecord: Hashable, Codable, Sendable {
    public var load: Weight
    public var reps: Int
    /// Repetitions left in reserve, if the lifter tracks them.
    public var reserve: Double?

    public init(load: Weight, reps: Int, reserve: Double? = nil) {
        self.load = load
        self.reps = reps
        self.reserve = reserve
    }
}
