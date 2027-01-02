import Synchronization

/// The built-in exercises. The selection follows real training history: these cover most of what gets logged.
public enum ExerciseCatalog {
    public static let all: [ExerciseDefinition] = [
        .init(
            id: "pec-deck", name: "Pec Deck", equipment: .machine,
            direct: [.chest], indirect: [.frontDelts],
            aliases: ["Butterfly", "Fliegende Maschine"]),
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
            id: "push-up", name: "Push-Up", equipment: .bodyWeight,
            direct: [.chest], indirect: [.frontDelts, .triceps],
            bodyShare: 0.65),
        .init(
            id: "cable-fly", name: "Cable Fly", equipment: .cable,
            direct: [.chest], indirect: [.frontDelts],
            aliases: ["Cable Crossover"]),
        .init(
            id: "dumbbell-fly", name: "Dumbbell Fly", equipment: .dumbbell,
            direct: [.chest], indirect: [.frontDelts]),
        .init(
            id: "smith-bench-press", name: "Smith Machine Bench Press", equipment: .smith,
            direct: [.chest], indirect: [.frontDelts, .triceps]),
        .init(
            id: "smith-incline-press", name: "Smith Machine Incline Press", equipment: .smith,
            direct: [.chest], indirect: [.frontDelts, .triceps]),
        .init(
            id: "decline-bench-press", name: "Decline Bench Press", equipment: .barbell,
            direct: [.chest], indirect: [.frontDelts, .triceps],
            aliases: ["Bankdrücken auf der Negativbank"]),
        .init(
            id: "decline-chest-press-machine", name: "Decline Chest Press Machine", equipment: .machine,
            direct: [.chest], indirect: [.frontDelts, .triceps],
            usesPlates: true),
        .init(
            id: "incline-dumbbell-fly", name: "Incline Dumbbell Fly", equipment: .dumbbell,
            direct: [.chest], indirect: [.frontDelts]),
        .init(
            id: "dumbbell-pullover", name: "Dumbbell Pullover", equipment: .dumbbell,
            direct: [.lats, .chest], indirect: [.triceps],
            aliases: ["Pullover"]),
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
            direct: [.lats, .upperBack], indirect: [.rearDelts, .biceps],
            isOneSided: true),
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
            direct: [.rearDelts], indirect: [.upperBack],
            aliases: ["Reverse Butterfly"]),
        .init(
            id: "incline-reverse-fly", name: "Incline Reverse Fly", equipment: .dumbbell,
            direct: [.rearDelts], indirect: [.upperBack]),
        .init(
            id: "face-pull-rope", name: "Face Pull, Rope", equipment: .cable,
            direct: [.rearDelts], indirect: [.upperBack, .sideDelts]),
        .init(
            id: "cable-lateral-raise", name: "Cable Lateral Raise", equipment: .cable,
            direct: [.sideDelts], indirect: [],
            isOneSided: true),
        .init(
            id: "leaning-cable-lateral-raise", name: "Leaning Cable Lateral Raise", equipment: .cable,
            direct: [.sideDelts], indirect: [],
            isOneSided: true),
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
            direct: [.frontDelts], indirect: [.sideDelts, .triceps],
            aliases: ["Shoulder Press"]),
        .init(
            id: "arnold-press", name: "Arnold Press", equipment: .dumbbell,
            direct: [.frontDelts], indirect: [.sideDelts, .triceps]),
        .init(
            id: "shoulder-press-machine", name: "Shoulder Press Machine", equipment: .machine,
            direct: [.frontDelts], indirect: [.sideDelts, .triceps]),
        .init(
            id: "overhead-press", name: "Overhead Press", equipment: .barbell,
            direct: [.frontDelts], indirect: [.sideDelts, .triceps],
            aliases: ["Military Press", "OHP"]),
        .init(
            id: "smith-shoulder-press", name: "Smith Machine Shoulder Press", equipment: .smith,
            direct: [.frontDelts], indirect: [.sideDelts, .triceps]),
        .init(
            id: "cable-y-raise", name: "Cable Y-Raise", equipment: .cable,
            direct: [.sideDelts], indirect: [.upperBack]),
        .init(
            id: "dumbbell-front-raise", name: "Dumbbell Front Raise", equipment: .dumbbell,
            direct: [.frontDelts], indirect: [.sideDelts]),
        .init(
            id: "cable-reverse-fly", name: "Cable Reverse Fly", equipment: .cable,
            direct: [.rearDelts], indirect: [.upperBack]),
        .init(
            id: "cable-front-raise", name: "Cable Front Raise", equipment: .cable,
            direct: [.frontDelts], indirect: [.sideDelts]),
        .init(
            id: "dumbbell-reverse-fly", name: "Bent-Over Dumbbell Reverse Fly", equipment: .dumbbell,
            direct: [.rearDelts], indirect: [.upperBack],
            aliases: ["Reverse Flys mit Kurzhanteln"]),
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
            direct: [.triceps], indirect: [],
            aliases: ["French Press", "Skullcrusher"]),
        .init(
            id: "triceps-press-machine", name: "Triceps Press Machine", equipment: .machine,
            direct: [.triceps], indirect: [.chest],
            aliases: ["Dip-Maschine", "Seated Dip"]),
        .init(
            id: "dumbbell-preacher-curl", name: "Dumbbell Preacher Curl", equipment: .dumbbell,
            direct: [.biceps], indirect: [],
            isOneSided: true),
        .init(
            id: "preacher-curl-machine", name: "Preacher Curl Machine", equipment: .machine,
            direct: [.biceps], indirect: [],
            aliases: ["Bizepsmaschine", "Scott Curls"]),
        .init(
            id: "incline-dumbbell-curl", name: "Incline Dumbbell Curl", equipment: .dumbbell,
            direct: [.biceps], indirect: []),
        .init(
            id: "behind-back-cable-curl", name: "Behind-the-Back Cable Curl", equipment: .cable,
            direct: [.biceps], indirect: [],
            isOneSided: true),
        .init(
            id: "hammer-curl", name: "Hammer Curl", equipment: .dumbbell,
            direct: [.biceps], indirect: []),
        .init(
            id: "barbell-curl", name: "Barbell Curl", equipment: .barbell,
            direct: [.biceps], indirect: [.forearms],
            aliases: ["Bizepscurls"]),
        .init(
            id: "ez-bar-curl", name: "EZ-Bar Curl", equipment: .ezBar,
            direct: [.biceps], indirect: [.forearms],
            aliases: ["Bizepscurls"]),
        .init(
            id: "dumbbell-curl", name: "Dumbbell Curl", equipment: .dumbbell,
            direct: [.biceps], indirect: [.forearms],
            aliases: ["Bizepscurls"]),
        .init(
            id: "cable-curl", name: "Cable Curl", equipment: .cable,
            direct: [.biceps], indirect: [.forearms],
            aliases: ["Bizepscurls"]),
        .init(
            id: "ez-bar-preacher-curl", name: "EZ-Bar Preacher Curl", equipment: .ezBar,
            direct: [.biceps], indirect: [.forearms],
            aliases: ["Scott Curls"]),
        .init(
            id: "concentration-curl", name: "Concentration Curl", equipment: .dumbbell,
            direct: [.biceps], indirect: [.forearms],
            isOneSided: true),
        .init(
            id: "dumbbell-skullcrusher", name: "Dumbbell Skullcrusher", equipment: .dumbbell,
            direct: [.triceps], indirect: []),
        .init(
            id: "dumbbell-wrist-curl", name: "Dumbbell Wrist Curl", equipment: .dumbbell,
            direct: [.forearms], indirect: []),
        .init(
            id: "dumbbell-triceps-kickback", name: "Dumbbell Triceps Kickback", equipment: .dumbbell,
            direct: [.triceps], indirect: []),
        .init(
            id: "bench-dip", name: "Bench Dip", equipment: .bodyWeight,
            direct: [.triceps], indirect: [.chest, .frontDelts],
            bodyShare: 0.6, aliases: ["Bankdips"]),
        .init(
            id: "reverse-curl", name: "Reverse Curl", equipment: .ezBar,
            direct: [.forearms, .biceps], indirect: [],
            aliases: ["Reverse Curls"]),
        .init(
            id: "kneeling-cable-crunch", name: "Kneeling Cable Crunch", equipment: .cable,
            direct: [.abs], indirect: []),
        .init(
            id: "ab-crunch-machine", name: "Ab Crunch Machine", equipment: .machine,
            direct: [.abs], indirect: [],
            aliases: ["Bauchpresse"]),
        .init(
            id: "decline-crunch", name: "Decline Crunch", equipment: .bodyWeight,
            direct: [.abs], indirect: []),
        .init(
            id: "hanging-leg-raise", name: "Hanging Leg Raise", equipment: .bodyWeight,
            direct: [.abs], indirect: []),
        .init(
            id: "plank", name: "Plank", equipment: .bodyWeight,
            direct: [.abs], indirect: [.lowerBack],
            isTimed: true, bodyShare: 0, aliases: ["Unterarmstütz"]),
        .init(
            id: "crunch", name: "Crunch", equipment: .bodyWeight,
            direct: [.abs], indirect: [],
            bodyShare: 0.3),
        .init(
            id: "lying-leg-raise", name: "Lying Leg Raise", equipment: .bodyWeight,
            direct: [.abs], indirect: [],
            bodyShare: 0.3),
        .init(
            id: "ab-wheel", name: "Ab Wheel Rollout", equipment: .bodyWeight,
            direct: [.abs], indirect: [.lats],
            bodyShare: 0.5, aliases: ["Ab Roller"]),
        .init(
            id: "rotary-torso-machine", name: "Rotary Torso Machine", equipment: .machine,
            direct: [.abs], indirect: [.lowerBack],
            aliases: ["Torso Rotation"]),
        .init(
            id: "side-plank", name: "Side Plank", equipment: .bodyWeight,
            direct: [.abs], indirect: [],
            isTimed: true, isOneSided: true, bodyShare: 0, aliases: ["Side Plank", "Seitliche Plank"]),
        .init(
            id: "knee-raise", name: "Captain's Chair Knee Raise", equipment: .bodyWeight,
            direct: [.abs], indirect: [],
            bodyShare: 0.3, aliases: ["Beinheben im Stütz"]),
        .init(
            id: "sit-up", name: "Sit-Up", equipment: .bodyWeight,
            direct: [.abs], indirect: [],
            bodyShare: 0.5),
        .init(
            id: "russian-twist", name: "Russian Twist", equipment: .dumbbell,
            direct: [.abs], indirect: []),
        .init(
            id: "cable-woodchop", name: "Cable Woodchop", equipment: .cable,
            direct: [.abs], indirect: [],
            isOneSided: true, aliases: ["Woodchopper"]),
        .init(
            id: "barbell-squat", name: "Barbell Squat", equipment: .barbell,
            direct: [.quads, .glutes], indirect: [.lowerBack]),
        .init(
            id: "hack-squat", name: "Hack Squat", equipment: .machine,
            direct: [.quads], indirect: [.glutes],
            usesPlates: true, aliases: ["Hack Squat"]),
        .init(
            id: "leg-press", name: "Leg Press", equipment: .machine,
            direct: [.quads], indirect: [.glutes]),
        .init(
            id: "leg-press-dual", name: "Leg Press, Independent Legs", equipment: .machine,
            direct: [.quads], indirect: [.glutes]),
        .init(
            id: "bulgarian-split-squat", name: "Bulgarian Split Squat", equipment: .dumbbell,
            direct: [.quads, .glutes], indirect: [.hamstrings],
            isOneSided: true),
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
            direct: [.lowerBack], indirect: [.glutes, .hamstrings],
            aliases: ["Rückenstrecker"]),
        .init(
            id: "barbell-row", name: "Barbell Row", equipment: .barbell,
            direct: [.upperBack, .lats], indirect: [.rearDelts, .biceps],
            aliases: ["Vorgebeugtes Rudern", "Pendlay Row", "Bent-Over Row"]),
        .init(
            id: "t-bar-row", name: "T-Bar Row", equipment: .machine,
            direct: [.upperBack, .lats], indirect: [.rearDelts, .biceps],
            usesPlates: true),
        .init(
            id: "chin-up", name: "Chin-Up", equipment: .bodyWeight,
            direct: [.lats, .biceps], indirect: [.upperBack]),
        .init(
            id: "pull-up-neutral", name: "Neutral-Grip Pull-Up", equipment: .bodyWeight,
            direct: [.lats], indirect: [.upperBack, .biceps]),
        .init(
            id: "straight-arm-pulldown", name: "Straight-Arm Pulldown", equipment: .cable,
            direct: [.lats], indirect: [.upperBack, .triceps],
            aliases: ["Pullover"]),
        .init(
            id: "lat-pulldown-underhand", name: "Lat Pulldown, Underhand", equipment: .cable,
            direct: [.lats], indirect: [.biceps, .upperBack]),
        .init(
            id: "high-row-machine", name: "High Row Machine", equipment: .machine,
            direct: [.lats, .upperBack], indirect: [.rearDelts, .biceps],
            usesPlates: true, aliases: ["High Row"]),
        .init(
            id: "dumbbell-shrug", name: "Dumbbell Shrug", equipment: .dumbbell,
            direct: [.upperBack], indirect: [],
            aliases: ["Schulterheben", "Nackenheben"]),
        .init(
            id: "back-extension-machine", name: "Back Extension Machine", equipment: .machine,
            direct: [.lowerBack], indirect: [.glutes]),
        .init(
            id: "farmers-walk", name: "Farmer's Walk", equipment: .dumbbell,
            direct: [.forearms, .upperBack], indirect: [.abs],
            isTimed: true, aliases: ["Koffertragen"]),
        .init(
            id: "barbell-shrug", name: "Barbell Shrug", equipment: .barbell,
            direct: [.upperBack], indirect: [],
            aliases: ["Schulterheben", "Nackenheben"]),
        .init(
            id: "one-arm-cable-row", name: "One-Arm Cable Row", equipment: .cable,
            direct: [.lats, .upperBack], indirect: [.rearDelts, .biceps],
            isOneSided: true),
        .init(
            id: "one-arm-lat-pulldown", name: "One-Arm Lat Pulldown", equipment: .cable,
            direct: [.lats], indirect: [.upperBack, .biceps],
            isOneSided: true),
        .init(
            id: "inverted-row", name: "Inverted Row", equipment: .bodyWeight,
            direct: [.upperBack, .lats], indirect: [.rearDelts, .biceps],
            bodyShare: 0.6, aliases: ["Umgekehrtes Rudern", "Australian Pull-Up"]),
        .init(
            id: "good-morning", name: "Good Morning", equipment: .barbell,
            direct: [.hamstrings, .lowerBack], indirect: [.glutes]),
        .init(
            id: "glute-kickback-machine", name: "Glute Kickback Machine", equipment: .machine,
            direct: [.glutes], indirect: [.hamstrings],
            isOneSided: true),
        .init(
            id: "hip-abduction-machine", name: "Hip Abduction Machine", equipment: .machine,
            direct: [.abductors], indirect: [.glutes]),
        .init(
            id: "seated-calf-raise", name: "Seated Calf Raise", equipment: .machine,
            direct: [.calves], indirect: [],
            usesPlates: true),
        .init(
            id: "leg-press-calf-raise", name: "Leg Press Calf Raise", equipment: .machine,
            direct: [.calves], indirect: []),
        .init(
            id: "standing-calf-raise", name: "Standing Calf Raise", equipment: .machine,
            direct: [.calves], indirect: []),
        .init(
            id: "dumbbell-calf-raise", name: "Dumbbell Calf Raise", equipment: .dumbbell,
            direct: [.calves], indirect: []),
        .init(
            id: "front-squat", name: "Front Squat", equipment: .barbell,
            direct: [.quads], indirect: [.glutes, .abs]),
        .init(
            id: "goblet-squat", name: "Goblet Squat", equipment: .dumbbell,
            direct: [.quads, .glutes], indirect: [.abs]),
        .init(
            id: "smith-squat", name: "Smith Machine Squat", equipment: .smith,
            direct: [.quads, .glutes], indirect: [.hamstrings]),
        .init(
            id: "walking-lunge", name: "Walking Lunge", equipment: .dumbbell,
            direct: [.quads, .glutes], indirect: [.hamstrings],
            isOneSided: true, aliases: ["Lunges"]),
        .init(
            id: "step-up", name: "Step-Up", equipment: .dumbbell,
            direct: [.quads, .glutes], indirect: [.hamstrings],
            isOneSided: true),
        .init(
            id: "hip-adduction-machine", name: "Hip Adduction Machine", equipment: .machine,
            direct: [.adductors], indirect: []),
        .init(
            id: "barbell-hip-thrust", name: "Barbell Hip Thrust", equipment: .barbell,
            direct: [.glutes], indirect: [.hamstrings],
            aliases: ["Hüftstoßen"]),
        .init(
            id: "hip-thrust-machine", name: "Hip Thrust Machine", equipment: .machine,
            direct: [.glutes], indirect: [.hamstrings],
            usesPlates: true, aliases: ["Glute Drive", "Glute Bridge Machine"]),
        .init(
            id: "pendulum-squat", name: "Pendulum Squat", equipment: .machine,
            direct: [.quads], indirect: [.glutes],
            usesPlates: true),
        .init(
            id: "sumo-deadlift", name: "Sumo Deadlift", equipment: .barbell,
            direct: [.glutes, .quads], indirect: [.hamstrings, .lowerBack, .upperBack]),
        .init(
            id: "cable-glute-kickback", name: "Cable Glute Kickback", equipment: .cable,
            direct: [.glutes], indirect: [.hamstrings],
            isOneSided: true),
        .init(
            id: "trap-bar-deadlift", name: "Trap Bar Deadlift", equipment: .trapBar,
            direct: [.quads, .glutes], indirect: [.hamstrings, .lowerBack, .upperBack],
            aliases: ["Hex Bar"]),
        .init(
            id: "single-leg-romanian-deadlift", name: "Single-Leg Romanian Deadlift", equipment: .dumbbell,
            direct: [.hamstrings, .glutes], indirect: [.lowerBack],
            isOneSided: true, aliases: ["Einbeiniges Rumänisches Kreuzheben"]),
        .init(
            id: "glute-bridge", name: "Glute Bridge", equipment: .bodyWeight,
            direct: [.glutes], indirect: [.hamstrings],
            bodyShare: 0.5),
        .init(
            id: "standing-leg-curl-machine", name: "Standing Leg Curl", equipment: .machine,
            direct: [.hamstrings], indirect: [],
            isOneSided: true),
        .init(
            id: "bodyweight-squat", name: "Bodyweight Squat", equipment: .bodyWeight,
            direct: [.quads, .glutes], indirect: [.hamstrings],
            bodyShare: 0.9, aliases: ["Air Squats"]),
        .init(
            id: "kettlebell-swing", name: "Kettlebell Swing", equipment: .dumbbell,
            direct: [.glutes, .hamstrings], indirect: [.lowerBack, .frontDelts]),
        .init(
            id: "belt-squat", name: "Belt Squat", equipment: .machine,
            direct: [.quads, .glutes], indirect: [.hamstrings],
            usesPlates: true, aliases: ["Gürtelkniebeuge"]),
        .init(
            id: "pullover-machine", name: "Pullover Machine", equipment: .machine,
            direct: [.lats], indirect: [.upperBack, .triceps],
            aliases: ["Pullover", "Überzugmaschine"]),
        .init(
            id: "triceps-extension-machine", name: "Triceps Extension Machine", equipment: .machine,
            direct: [.triceps], indirect: [],
            aliases: ["Trizepsstrecker", "Trizepsmaschine"]),
        .init(
            id: "standing-hip-abduction-machine", name: "Standing Hip Abduction Machine", equipment: .machine,
            direct: [.abductors], indirect: [.glutes],
            usesPlates: true, aliases: ["Abduktion im Stehen", "Standing Abductor"]),
    ]

    private static let byID = Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0) })

    /// Exercises of the user. They come from the database, which registers them before anybody can ask.
    private static let own = Mutex<[String: ExerciseDefinition]>([:])

    /// Built-in ones and those of the user.
    public static func definition(id: String) -> ExerciseDefinition? {
        byID[id] ?? own.withLock { $0[id] }
    }

    /// Own exercises never leave the device, so everything that is shared asks this first.
    public static func isBuiltIn(_ id: String) -> Bool {
        byID[id] != nil
    }

    /// Makes exercises of the user known. Old ones stay, the history may still need them.
    public static func register(_ definitions: some Sequence<ExerciseDefinition>) {
        own.withLock { own in
            for definition in definitions where byID[definition.id] == nil { own[definition.id] = definition }
        }
    }

    /// Exercises that train the same muscles, best match first. The same part of the body always comes before others.
    /// Used when a machine is taken.
    public static func alternatives(
        to exercise: ExerciseDefinition, among exercises: [ExerciseDefinition] = all
    ) -> [ExerciseDefinition] {
        func score(_ other: ExerciseDefinition) -> Int {
            4 * other.direct.intersection(exercise.direct).count
                - 2 * other.direct.symmetricDifference(exercise.direct).count
                - other.indirect.symmetricDifference(exercise.indirect).count
        }
        return exercises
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
    public static func neighbours(
        of exercise: ExerciseDefinition, among exercises: [ExerciseDefinition] = all
    ) -> [ExerciseDefinition] {
        let all = exercises.filter { $0.region == exercise.region && $0.direct.isDisjoint(with: exercise.direct) }
        let trained = exercise.direct.union(exercise.indirect)
        let isRelated = { (other: ExerciseDefinition) in !trained.isDisjoint(with: other.direct.union(other.indirect)) }
        return all.filter(isRelated) + all.filter { !isRelated($0) }
    }
}
