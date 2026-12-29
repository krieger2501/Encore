/// Light sets before the first real one. They are never saved and never count.
public enum WarmUp {
    public struct Stage: Equatable, Sendable {
        public var load: Weight
        public var reps: Int

        public init(load: Weight, reps: Int) {
            (self.load, self.reps) = (load, reps)
        }
    }

    /// Share of the working load and the repetitions with it.
    static let shares = [(0.55, 8), (0.75, 4)]

    public static let reps = shares.map(\.1)

    /// Below this, the first set is a warm-up by itself.
    static let lightest = Weight.kilograms(15)

    /// - Returns: One or two stages, or none if the load is light already.
    public static func stages(for load: Weight, on ladder: LoadLadder) -> [Stage] {
        guard load >= lightest else { return [] }
        var stages: [Stage] = []
        for (share, reps) in shares {
            let wanted = Weight(grams: Int(Double(load.grams) * share))
            guard let warm = ladder.closest(notAbove: wanted), warm <= wanted, warm > stages.last?.load ?? .zero else { continue }
            stages.append(Stage(load: warm, reps: reps))
        }
        return stages
    }

    /// The first exercise for its muscles needs one. Muscles that helped before are warm.
    public static func isUseful(for exercise: ExerciseDefinition, after done: [ExerciseDefinition]) -> Bool {
        guard exercise.region != .core, !exercise.isAssisted else { return false }
        let warm = done.reduce(into: Set<Muscle>()) { $0.formUnion($1.direct.union($1.indirect)) }
        // The shoulder is one joint, whichever part of it worked.
        if exercise.region == .shoulders { return !warm.contains { $0.region == .shoulders } }
        return warm.isDisjoint(with: exercise.direct)
    }
}
