/// A ready-made training rhythm to start from. Everything can be changed afterwards.
public struct PlanTemplate: Hashable, Identifiable, Sendable {
    public struct Slot: Hashable, Sendable {
        public var exerciseID: String
        public var sets: Int
        public var reps: ClosedRange<Int>
        /// Done in turns with the exercise behind it.
        public var pairsWithNext = false

        /// - Parameter reps: `nil` for what is usual for the exercise.
        public init(_ exerciseID: String, sets: Int = 2, reps: ClosedRange<Int>? = nil) {
            self.exerciseID = exerciseID
            self.sets = sets
            self.reps = reps ?? ExerciseCatalog.definition(id: exerciseID).map { RepLevel.usual(for: $0).range } ?? RepLevel.medium.range
        }
    }

    public struct Day: Hashable, Sendable {
        public var name: String
        /// Empty for a rest day.
        public var slots: [Slot]
    }

    public let id: String
    public var name: String
    /// The name and the names of the days can be translated before the plan is saved.
    public var days: [Day]

    /// One suggestion for each number of workouts a week. Two sets each, the third one is the encore.
    public static let all = [fullBodyTwice, fullBody, torsoLimbs, fiveDays, pushPullLegs]

    /// How often most people start to train. Enough to get stronger, and there is always a day to recover.
    public static let usualTimesPerWeek = 3
    /// For how many workouts a week there is a suggestion.
    public static let timesPerWeek = 2...6

    /// The suggestion for this many workouts a week.
    public static func fitting(timesPerWeek: Int) -> PlanTemplate {
        switch timesPerWeek {
        case ...2: fullBodyTwice
        case 3: fullBody
        case 4: torsoLimbs
        case 5: fiveDays
        default: pushPullLegs
        }
    }

    private static let rest = Day(name: "", slots: [])

    private static func day(_ name: String, _ exerciseIDs: String...) -> Day {
        Day(name: name, slots: exerciseIDs.map { Slot($0) })
    }

    /// Two days on, one day off.
    public static let torsoLimbs = PlanTemplate(
        id: "torso-limbs",
        name: "Torso/Limbs",
        days: [
            Day(name: "Torso A", slots: [
                Slot("incline-dumbbell-press", reps: 5...8),
                Slot("chest-dip", reps: 5...8),
                Slot("pull-up-wide", reps: 5...8),
                Slot("pec-deck", reps: 8...12),
                Slot("chest-supported-row-wide", reps: 5...8),
                Slot("cable-lateral-raise", reps: 8...12),
                Slot("reverse-pec-deck", reps: 8...12),
                Slot("kneeling-cable-crunch", reps: 8...12),
            ]),
            Day(name: "Limbs A", slots: [
                Slot("hack-squat", reps: 5...8),
                Slot("barbell-romanian-deadlift", reps: 5...8),
                Slot("dumbbell-preacher-curl", reps: 5...8),
                Slot("cable-overhead-extension", reps: 8...12),
                Slot("leg-extension", reps: 10...15),
                Slot("incline-dumbbell-curl", reps: 8...12),
                Slot("triceps-pushdown-rope", reps: 8...12),
                Slot("standing-calf-raise", reps: 8...12),
            ]),
            Day(name: "", slots: []),
            Day(name: "Torso B", slots: [
                Slot("chest-press-machine", reps: 5...8),
                Slot("low-to-high-cable-fly", reps: 8...12),
                Slot("lat-pulldown-close-neutral", reps: 8...12),
                Slot("one-arm-dumbbell-row", reps: 8...12),
                Slot("dumbbell-lateral-raise", reps: 8...12),
                Slot("face-pull-rope", reps: 10...15),
                Slot("seated-dumbbell-press", reps: 5...8),
                Slot("kneeling-cable-crunch", reps: 8...12),
            ]),
            Day(name: "Limbs B", slots: [
                Slot("hack-squat", reps: 5...8),
                Slot("lying-leg-curl", reps: 8...12),
                Slot("preacher-curl-machine", reps: 8...12),
                Slot("close-grip-bench-press", reps: 5...8),
                Slot("bulgarian-split-squat", reps: 8...12),
                Slot("hammer-curl", reps: 8...12),
                Slot("ez-bar-skullcrusher", reps: 8...12),
                Slot("seated-calf-raise", reps: 10...15),
            ]),
            Day(name: "", slots: []),
        ]
    )

    /// Everything in both workouts, with two or three days to recover.
    public static let fullBodyTwice = PlanTemplate(
        id: "full-body-twice",
        name: "Full Body",
        days: [
            day(
                "Full Body A",
                "leg-press", "chest-press-machine", "lat-pulldown-wide", "lying-leg-curl",
                "seated-dumbbell-press", "cable-lateral-raise", "dumbbell-curl", "standing-calf-raise"),
            rest,
            rest,
            day(
                "Full Body B",
                "dumbbell-romanian-deadlift", "incline-dumbbell-press", "cable-row-narrow", "leg-extension",
                "dumbbell-lateral-raise", "reverse-pec-deck", "triceps-pushdown-rope", "kneeling-cable-crunch"),
            rest,
            rest,
            rest,
        ]
    )

    /// Three different days for the whole body, with a rest day after each.
    public static let fullBody = PlanTemplate(
        id: "full-body",
        name: "Full Body",
        days: [
            day(
                "Full Body A",
                "leg-press", "chest-press-machine", "lat-pulldown-wide", "lying-leg-curl",
                "dumbbell-lateral-raise", "dumbbell-curl", "kneeling-cable-crunch"),
            rest,
            day(
                "Full Body B",
                "dumbbell-romanian-deadlift", "seated-dumbbell-press", "cable-row-narrow", "leg-extension",
                "pec-deck", "triceps-pushdown-rope", "standing-calf-raise"),
            rest,
            day(
                "Full Body C",
                "hack-squat", "incline-dumbbell-press", "chest-supported-row-wide", "cable-lateral-raise",
                "reverse-pec-deck", "seated-calf-raise", "ab-crunch-machine"),
            rest,
            rest,
        ]
    )

    /// Three days by movement, then upper and lower body once more.
    public static let fiveDays = PlanTemplate(
        id: "five-days",
        name: "Five-Day Split",
        days: [
            day(
                "Push",
                "chest-press-machine", "seated-dumbbell-press", "pec-deck", "cable-lateral-raise",
                "triceps-pushdown-rope", "cable-overhead-extension"),
            day(
                "Pull",
                "lat-pulldown-wide", "chest-supported-row-wide", "cable-row-narrow", "reverse-pec-deck",
                "preacher-curl-machine", "hammer-curl"),
            day(
                "Leg Day",
                "hack-squat", "barbell-romanian-deadlift", "leg-extension", "lying-leg-curl",
                "standing-calf-raise", "kneeling-cable-crunch"),
            rest,
            day(
                "Upper Body",
                "incline-dumbbell-press", "lat-pulldown-close-neutral", "low-to-high-cable-fly", "one-arm-dumbbell-row",
                "dumbbell-lateral-raise", "incline-dumbbell-curl", "ez-bar-skullcrusher"),
            day(
                "Lower Body",
                "leg-press", "seated-leg-curl", "leg-extension", "barbell-hip-thrust",
                "seated-calf-raise", "ab-crunch-machine"),
            rest,
        ]
    )

    /// Each day comes twice with other exercises. They are short, because there are many of them.
    public static let pushPullLegs = PlanTemplate(
        id: "push-pull-legs",
        name: "Push/Pull/Legs",
        days: [
            day(
                "Push A",
                "chest-press-machine", "seated-dumbbell-press", "pec-deck", "cable-lateral-raise",
                "triceps-pushdown-rope"),
            day(
                "Pull A",
                "lat-pulldown-wide", "chest-supported-row-wide", "reverse-pec-deck", "preacher-curl-machine",
                "hammer-curl"),
            day(
                "Legs A",
                "hack-squat", "leg-extension", "lying-leg-curl", "standing-calf-raise",
                "kneeling-cable-crunch"),
            day(
                "Push B",
                "incline-dumbbell-press", "low-to-high-cable-fly", "dumbbell-lateral-raise", "cable-overhead-extension",
                "ez-bar-skullcrusher"),
            day(
                "Pull B",
                "lat-pulldown-close-neutral", "cable-row-narrow", "one-arm-dumbbell-row", "cable-reverse-fly",
                "incline-dumbbell-curl"),
            day(
                "Legs B",
                "barbell-romanian-deadlift", "leg-press", "seated-leg-curl", "seated-calf-raise",
                "ab-crunch-machine"),
            rest,
        ]
    )
}
