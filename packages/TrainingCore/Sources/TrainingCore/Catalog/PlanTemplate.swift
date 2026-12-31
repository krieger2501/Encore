/// A ready-made training rhythm to start from. Everything can be changed afterwards.
public struct PlanTemplate: Hashable, Identifiable, Sendable {
    public struct Slot: Hashable, Sendable {
        public var exerciseID: String
        public var sets: Int
        public var reps: ClosedRange<Int>
        /// Done in turns with the exercise behind it.
        public var pairsWithNext = false

        public init(_ exerciseID: String, sets: Int = 2, reps: ClosedRange<Int>) {
            self.exerciseID = exerciseID
            self.sets = sets
            self.reps = reps
        }
    }

    public struct Day: Hashable, Sendable {
        public var name: String
        /// Empty for a rest day.
        public var slots: [Slot]
    }

    public let id: String
    public let name: String
    /// The names of the days can be translated before the plan is saved.
    public var days: [Day]

    public static let all = [fullBody, torsoLimbs, pushPullLegs]

    /// How often most people start to train. Enough to get stronger, and there is always a day to recover.
    public static let usualTimesPerWeek = 3

    /// The plan that goes with this many workouts a week.
    public static func fitting(timesPerWeek: Int) -> PlanTemplate {
        switch timesPerWeek {
        case ...2: twiceAWeek
        case 3: fullBody
        case 4: torsoLimbs
        default: pushPullLegs
        }
    }

    /// The full body days in a round of exactly one week, so there are two workouts in it and not three or four.
    private static let twiceAWeek: PlanTemplate = {
        let rest = Day(name: "", slots: [])
        let training = fullBody.days.filter { !$0.slots.isEmpty }
        var plan = fullBody
        plan.days = [training[0], rest, rest, training[1], rest, rest, rest]
        return plan
    }()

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

    /// Two different days that alternate, with a rest day after each.
    public static let fullBody = PlanTemplate(
        id: "full-body",
        name: "Full Body",
        days: [
            Day(name: "Full Body A", slots: [
                Slot("leg-press", reps: 8...12),
                Slot("chest-press-machine", reps: 8...12),
                Slot("lat-pulldown-wide", reps: 8...12),
                Slot("lying-leg-curl", reps: 8...12),
                Slot("cable-lateral-raise", reps: 10...15),
                Slot("kneeling-cable-crunch", reps: 10...15),
            ]),
            Day(name: "", slots: []),
            Day(name: "Full Body B", slots: [
                Slot("barbell-romanian-deadlift", reps: 8...12),
                Slot("incline-dumbbell-press", reps: 8...12),
                Slot("chest-supported-row-wide", reps: 8...12),
                Slot("leg-extension", reps: 10...15),
                Slot("hammer-curl", reps: 8...12),
                Slot("triceps-pushdown-rope", reps: 8...12),
            ]),
            Day(name: "", slots: []),
        ]
    )

    /// Three days on, one day off.
    public static let pushPullLegs = PlanTemplate(
        id: "push-pull-legs",
        name: "Push/Pull/Legs",
        days: [
            Day(name: "Push", slots: [
                Slot("incline-dumbbell-press", reps: 5...8),
                Slot("chest-press-machine", reps: 8...12),
                Slot("pec-deck", reps: 10...15),
                Slot("seated-dumbbell-press", reps: 8...12),
                Slot("cable-lateral-raise", reps: 10...15),
                Slot("triceps-pushdown-rope", reps: 8...12),
            ]),
            Day(name: "Pull", slots: [
                Slot("pull-up-wide", reps: 5...8),
                Slot("chest-supported-row-wide", reps: 8...12),
                Slot("lat-pulldown-close-neutral", reps: 8...12),
                Slot("reverse-pec-deck", reps: 10...15),
                Slot("incline-dumbbell-curl", reps: 8...12),
                Slot("hammer-curl", reps: 8...12),
            ]),
            Day(name: "Legs", slots: [
                Slot("hack-squat", reps: 5...8),
                Slot("barbell-romanian-deadlift", reps: 5...8),
                Slot("leg-extension", reps: 10...15),
                Slot("lying-leg-curl", reps: 8...12),
                Slot("standing-calf-raise", reps: 8...12),
                Slot("kneeling-cable-crunch", reps: 10...15),
            ]),
            Day(name: "", slots: []),
        ]
    )
}
