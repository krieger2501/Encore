/// How long to rest, if the exercise decides. Many tired muscles need longer than one.
public enum Rest {
    public static let large = 180
    public static let medium = 150
    public static let small = 90
    /// After a round of exercises in turns. The partner was a rest already.
    public static let inTurns = 90
    /// After the last light set, until the first real one.
    public static let afterWarmUp = 60
    /// What one tap adds.
    public static let extra = 30

    public static func seconds(for exercise: ExerciseDefinition) -> Int {
        let muscles = exercise.direct.count + exercise.indirect.count
        if exercise.region == .legs, muscles >= 3 || exercise.direct.contains(.quads) && muscles >= 2 { return large }
        return muscles >= 3 ? medium : small
    }
}
