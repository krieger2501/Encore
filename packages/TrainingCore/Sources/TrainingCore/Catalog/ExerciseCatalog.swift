/// The built-in exercises. The selection follows real training history: these cover most of what gets logged.
public enum ExerciseCatalog {
    public static let all: [ExerciseDefinition] = [
        .init(
            id: "pec-deck", name: "Pec Deck", equipment: .machine,
            direct: [.chest], indirect: [.frontDelts]),
        .init(
            id: "incline-dumbbell-press", name: "Incline Dumbbell Press", equipment: .dumbbell,
            direct: [.chest], indirect: [.frontDelts, .triceps]),
        .init(
            id: "dumbbell-bench-press", name: "Dumbbell Bench Press", equipment: .dumbbell,
            direct: [.chest], indirect: [.frontDelts, .triceps]),
        .init(
            id: "barbell-bench-press", name: "Barbell Bench Press", equipment: .barbell,
            direct: [.chest], indirect: [.frontDelts, .triceps]),
        .init(
            id: "incline-barbell-press", name: "Incline Barbell Press", equipment: .barbell,
            direct: [.chest], indirect: [.frontDelts, .triceps]),
        .init(
            id: "close-grip-bench-press", name: "Close-Grip Bench Press", equipment: .barbell,
            direct: [.triceps], indirect: [.chest, .frontDelts]),
        .init(
            id: "chest-press-machine", name: "Chest Press Machine", equipment: .machine,
            direct: [.chest], indirect: [.frontDelts, .triceps]),
        .init(
            id: "incline-chest-press-machine", name: "Incline Chest Press Machine", equipment: .machine,
            direct: [.chest], indirect: [.frontDelts, .triceps]),
        .init(
            id: "low-to-high-cable-fly", name: "Low-to-High Cable Fly", equipment: .cable,
            direct: [.chest], indirect: [.frontDelts]),
        .init(
            id: "chest-dip", name: "Chest Dip", equipment: .bodyWeight,
            direct: [.chest], indirect: [.triceps, .frontDelts]),
        .init(
            id: "assisted-chest-dip", name: "Assisted Chest Dip", equipment: .machine,
            direct: [.chest], indirect: [.triceps, .frontDelts]),
        .init(
            id: "chest-supported-row-wide", name: "Chest-Supported Row, Wide", equipment: .machine,
            direct: [.upperBack], indirect: [.rearDelts, .lats, .biceps]),
        .init(
            id: "chest-supported-row-narrow", name: "Chest-Supported Row, Narrow", equipment: .machine,
            direct: [.upperBack, .lats], indirect: [.rearDelts, .biceps]),
        .init(
            id: "cable-row-narrow", name: "Seated Cable Row, Narrow", equipment: .cable,
            direct: [.upperBack, .lats], indirect: [.rearDelts, .biceps]),
        .init(
            id: "cable-row-wide-neutral", name: "Seated Cable Row, Wide Neutral", equipment: .cable,
            direct: [.upperBack], indirect: [.lats, .rearDelts, .biceps]),
        .init(
            id: "one-arm-dumbbell-row", name: "One-Arm Dumbbell Row", equipment: .dumbbell,
            direct: [.lats, .upperBack], indirect: [.rearDelts, .biceps]),
        .init(
            id: "cable-row-underhand", name: "Seated Cable Row, Underhand", equipment: .cable,
            direct: [.lats, .upperBack], indirect: [.biceps, .rearDelts]),
        .init(
            id: "lat-pulldown-wide", name: "Lat Pulldown, Wide", equipment: .cable,
            direct: [.lats], indirect: [.upperBack, .biceps]),
        .init(
            id: "lat-pulldown-machine", name: "Lat Pulldown Machine", equipment: .machine,
            direct: [.lats], indirect: [.upperBack, .biceps]),
        .init(
            id: "lat-pulldown-close-neutral", name: "Lat Pulldown, Close Neutral", equipment: .cable,
            direct: [.lats], indirect: [.upperBack, .biceps]),
        .init(
            id: "pull-up-wide", name: "Pull-Up, Wide", equipment: .bodyWeight,
            direct: [.lats], indirect: [.upperBack, .biceps]),
        .init(
            id: "assisted-pull-up-wide", name: "Assisted Pull-Up, Wide", equipment: .machine,
            direct: [.lats], indirect: [.upperBack, .biceps]),
        .init(
            id: "reverse-pec-deck", name: "Reverse Pec Deck", equipment: .machine,
            direct: [.rearDelts], indirect: [.upperBack]),
        .init(
            id: "incline-reverse-fly", name: "Incline Reverse Fly", equipment: .dumbbell,
            direct: [.rearDelts], indirect: [.upperBack]),
        .init(
            id: "face-pull-rope", name: "Face Pull, Rope", equipment: .cable,
            direct: [.rearDelts], indirect: [.upperBack, .sideDelts]),
        .init(
            id: "cable-lateral-raise", name: "Cable Lateral Raise", equipment: .cable,
            direct: [.sideDelts], indirect: []),
        .init(
            id: "leaning-cable-lateral-raise", name: "Leaning Cable Lateral Raise", equipment: .cable,
            direct: [.sideDelts], indirect: []),
        .init(
            id: "lateral-raise-machine", name: "Lateral Raise Machine", equipment: .machine,
            direct: [.sideDelts], indirect: []),
        .init(
            id: "dumbbell-lateral-raise", name: "Dumbbell Lateral Raise", equipment: .dumbbell,
            direct: [.sideDelts], indirect: []),
        .init(
            id: "cable-upright-row", name: "Cable Upright Row", equipment: .cable,
            direct: [.sideDelts], indirect: [.upperBack, .biceps]),
        .init(
            id: "seated-dumbbell-press", name: "Seated Dumbbell Shoulder Press", equipment: .dumbbell,
            direct: [.frontDelts], indirect: [.sideDelts, .triceps]),
        .init(
            id: "arnold-press", name: "Arnold Press", equipment: .dumbbell,
            direct: [.frontDelts], indirect: [.sideDelts, .triceps]),
        .init(
            id: "shoulder-press-machine", name: "Shoulder Press Machine", equipment: .machine,
            direct: [.frontDelts], indirect: [.sideDelts, .triceps]),
        .init(
            id: "triceps-pushdown", name: "Triceps Pushdown", equipment: .cable,
            direct: [.triceps], indirect: []),
        .init(
            id: "triceps-pushdown-rope", name: "Triceps Pushdown, Rope", equipment: .cable,
            direct: [.triceps], indirect: []),
        .init(
            id: "cable-overhead-extension", name: "Cable Overhead Extension", equipment: .cable,
            direct: [.triceps], indirect: []),
        .init(
            id: "dumbbell-overhead-extension", name: "Dumbbell Overhead Extension", equipment: .dumbbell,
            direct: [.triceps], indirect: []),
        .init(
            id: "ez-bar-skullcrusher", name: "EZ-Bar Skullcrusher", equipment: .ezBar,
            direct: [.triceps], indirect: []),
        .init(
            id: "triceps-press-machine", name: "Triceps Press Machine", equipment: .machine,
            direct: [.triceps], indirect: [.chest]),
        .init(
            id: "dumbbell-preacher-curl", name: "Dumbbell Preacher Curl", equipment: .dumbbell,
            direct: [.biceps], indirect: []),
        .init(
            id: "preacher-curl-machine", name: "Preacher Curl Machine", equipment: .machine,
            direct: [.biceps], indirect: []),
        .init(
            id: "incline-dumbbell-curl", name: "Incline Dumbbell Curl", equipment: .dumbbell,
            direct: [.biceps], indirect: []),
        .init(
            id: "behind-back-cable-curl", name: "Behind-the-Back Cable Curl", equipment: .cable,
            direct: [.biceps], indirect: []),
        .init(
            id: "hammer-curl", name: "Hammer Curl", equipment: .dumbbell,
            direct: [.biceps], indirect: []),
        .init(
            id: "kneeling-cable-crunch", name: "Kneeling Cable Crunch", equipment: .cable,
            direct: [.abs], indirect: []),
        .init(
            id: "ab-crunch-machine", name: "Ab Crunch Machine", equipment: .machine,
            direct: [.abs], indirect: []),
        .init(
            id: "decline-crunch", name: "Decline Crunch", equipment: .bodyWeight,
            direct: [.abs], indirect: []),
        .init(
            id: "hanging-leg-raise", name: "Hanging Leg Raise", equipment: .bodyWeight,
            direct: [.abs], indirect: []),
        .init(
            id: "barbell-squat", name: "Barbell Squat", equipment: .barbell,
            direct: [.quads, .glutes], indirect: [.lowerBack]),
        .init(
            id: "hack-squat", name: "Hack Squat", equipment: .machine,
            direct: [.quads], indirect: [.glutes]),
        .init(
            id: "leg-press", name: "Leg Press", equipment: .machine,
            direct: [.quads], indirect: [.glutes]),
        .init(
            id: "leg-press-dual", name: "Leg Press, Independent Legs", equipment: .machine,
            direct: [.quads], indirect: [.glutes]),
        .init(
            id: "bulgarian-split-squat", name: "Bulgarian Split Squat", equipment: .dumbbell,
            direct: [.quads, .glutes], indirect: [.hamstrings]),
        .init(
            id: "leg-extension", name: "Leg Extension", equipment: .machine,
            direct: [.quads], indirect: []),
        .init(
            id: "lying-leg-curl", name: "Lying Leg Curl", equipment: .machine,
            direct: [.hamstrings], indirect: []),
        .init(
            id: "seated-leg-curl", name: "Seated Leg Curl", equipment: .machine,
            direct: [.hamstrings], indirect: []),
        .init(
            id: "leg-curl-on-extension", name: "Leg Curl on the Leg Extension", equipment: .machine,
            direct: [.hamstrings], indirect: []),
        .init(
            id: "barbell-deadlift", name: "Barbell Deadlift", equipment: .barbell,
            direct: [.glutes, .hamstrings, .lowerBack], indirect: [.upperBack, .quads]),
        .init(
            id: "barbell-romanian-deadlift", name: "Barbell Romanian Deadlift", equipment: .barbell,
            direct: [.hamstrings, .glutes], indirect: [.lowerBack]),
        .init(
            id: "dumbbell-romanian-deadlift", name: "Dumbbell Romanian Deadlift", equipment: .dumbbell,
            direct: [.hamstrings, .glutes], indirect: [.lowerBack]),
        .init(
            id: "back-extension", name: "Back Extension", equipment: .bodyWeight,
            direct: [.lowerBack], indirect: [.glutes, .hamstrings]),
        .init(
            id: "glute-kickback-machine", name: "Glute Kickback Machine", equipment: .machine,
            direct: [.glutes], indirect: [.hamstrings]),
        .init(
            id: "hip-abduction-machine", name: "Hip Abduction Machine", equipment: .machine,
            direct: [.abductors], indirect: [.glutes]),
        .init(
            id: "seated-calf-raise", name: "Seated Calf Raise", equipment: .machine,
            direct: [.calves], indirect: []),
        .init(
            id: "leg-press-calf-raise", name: "Leg Press Calf Raise", equipment: .machine,
            direct: [.calves], indirect: []),
        .init(
            id: "standing-calf-raise", name: "Standing Calf Raise", equipment: .machine,
            direct: [.calves], indirect: []),
    ]

    private static let byID = Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0) })

    public static func definition(id: String) -> ExerciseDefinition? {
        byID[id]
    }

    /// Exercises that train the same muscles, best match first. The same part of the body always comes before others.
    /// Used when a machine is taken.
    public static func alternatives(to exercise: ExerciseDefinition) -> [ExerciseDefinition] {
        func score(_ other: ExerciseDefinition) -> Int {
            4 * other.direct.intersection(exercise.direct).count
                - 2 * other.direct.symmetricDifference(exercise.direct).count
                - other.indirect.symmetricDifference(exercise.indirect).count
        }
        return all
            .filter { $0.id != exercise.id && !$0.direct.isDisjoint(with: exercise.direct) }
            .enumerated()
            .sorted { first, second in
                func rank(_ entry: (offset: Int, element: ExerciseDefinition)) -> (Int, Int, Int) {
                    (entry.element.region == exercise.region ? 0 : 1, -score(entry.element), entry.offset)
                }
                return rank(first) < rank(second)
            }
            .map(\.element)
    }

    /// Exercises for other muscles in the same part of the body, for when nothing closer is there.
    /// The ones that share a muscle at least indirectly come first.
    public static func neighbours(of exercise: ExerciseDefinition) -> [ExerciseDefinition] {
        let all = Self.all.filter { $0.region == exercise.region && $0.direct.isDisjoint(with: exercise.direct) }
        let trained = exercise.direct.union(exercise.indirect)
        let isRelated = { (other: ExerciseDefinition) in !trained.isDisjoint(with: other.direct.union(other.indirect)) }
        return all.filter(isRelated) + all.filter { !isRelated($0) }
    }
}
