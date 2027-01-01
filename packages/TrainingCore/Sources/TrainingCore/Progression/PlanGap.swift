/// Closes a gap in a plan: which training a muscle fits into, and which exercise to start with.
public enum PlanGap {
    /// The training that suits the muscle, as an index into `days`. `nil` without any.
    ///
    /// A training fits if much of it is for the same part of the body: calves belong to the legs. Among those, one that
    /// does not train the muscle yet comes first, then the one with fewer exercises, then the earlier one.
    public static func day(for muscle: Muscle, in days: [[ExerciseDefinition]]) -> Int? {
        let fits = days.map { fit(of: muscle, in: $0) }
        guard let best = fits.max() else { return nil }
        func rank(_ index: Int) -> (Int, Int, Int) {
            (days[index].contains { $0.direct.contains(muscle) } ? 1 : 0, days[index].count, index)
        }
        return days.indices.filter { fits[$0] >= best / 2 }.min { rank($0) < rank($1) }
    }

    /// An exercise for the muscle that suits most people: one from our own plans, and one that trains little else.
    /// - Parameter planned: Exercises that are in the plan already. They only come last.
    public static func exercise(
        for muscle: Muscle, among exercises: [ExerciseDefinition], planned: Set<String> = []
    ) -> ExerciseDefinition? {
        func rank(_ entry: (offset: Int, element: ExerciseDefinition)) -> (Int, Int, Int, Int) {
            let id = entry.element.id
            let known = suggested.firstIndex(of: id)
            return (planned.contains(id) ? 1 : 0, known == nil ? 1 : 0, entry.element.direct.count, known ?? entry.offset)
        }
        return exercises.enumerated().filter { $0.element.direct.contains(muscle) }.min { rank($0) < rank($1) }?.element
    }

    /// The share of a training that goes to the muscle or to its part of the body. The muscle itself counts twice.
    private static func fit(of muscle: Muscle, in day: [ExerciseDefinition]) -> Double {
        guard !day.isEmpty else { return 0 }
        let points = day.reduce(0) { sum, exercise in
            sum + (exercise.direct.union(exercise.indirect).contains(muscle) ? 2 : exercise.region == muscle.region ? 1 : 0)
        }
        return Double(points) / Double(day.count)
    }

    private static let suggested = PlanTemplate.all.flatMap(\.days).flatMap(\.slots).map(\.exerciseID)
}
