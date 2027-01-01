/// What a training day is for, for a picture of one body. Muscles that only work along do not count.
public struct DayMuscles: Equatable, Sendable {
    public let trained: Set<Muscle>

    public init(_ exercises: [ExerciseDefinition]) {
        trained = exercises.reduce(into: []) { $0.formUnion($1.direct) }
    }

    /// A day for the back, without the chest, is better seen from behind. So is one with nothing to see at the front.
    public var isSeenFromBehind: Bool {
        guard trained.isDisjoint(with: [.chest]) else { return false }
        if !trained.isDisjoint(with: [.lats, .upperBack]) { return true }
        return !trained.isEmpty && trained.isDisjoint(with: [.frontDelts, .sideDelts, .biceps, .abs, .quads, .calves])
    }
}
