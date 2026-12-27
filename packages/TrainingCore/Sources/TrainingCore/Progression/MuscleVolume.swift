/// Counts hard sets per muscle. A set counts fully for the muscles an exercise targets
/// and half for the ones that help.
public enum MuscleVolume {
    public static func sets(_ done: [(exercise: ExerciseDefinition, sets: Int)]) -> [Muscle: Double] {
        var volume: [Muscle: Double] = [:]
        for (exercise, sets) in done {
            for muscle in exercise.direct { volume[muscle, default: 0] += Double(sets) }
            for muscle in exercise.indirect { volume[muscle, default: 0] += Double(sets) / 2 }
        }
        return volume
    }
}
