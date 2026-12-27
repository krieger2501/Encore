/// One piece of equipment in a gym. Several exercises can use it.
public struct Station: Hashable, Identifiable, Sendable {
    public let id: String
    public let name: String
    public let region: BodyRegion
    /// Exercises done at this station.
    public let exerciseIDs: [String]
    public let lightest: Weight
    public let heaviest: Weight
    public let step: Weight
    public let addOn: Weight?

    init(
        _ id: String, _ name: String, _ region: BodyRegion, _ exerciseIDs: [String],
        from lightest: Double = 5, to heaviest: Double = 100, step: Double = 5, addOn: Double? = nil
    ) {
        self.id = id
        self.name = name
        self.region = region
        self.exerciseIDs = exerciseIDs
        self.lightest = .kilograms(lightest)
        self.heaviest = .kilograms(heaviest)
        self.step = .kilograms(step)
        self.addOn = addOn.map(Weight.kilograms)
    }

    /// What gyms usually have. The weights are common values, every machine can be adjusted later.
    public static let all: [Station] = [
        Station("chest-press", "Chest press", .chest, ["chest-press-machine"], to: 120),
        Station("incline-chest-press", "Incline chest press", .chest, ["incline-chest-press-machine"], to: 120),
        Station("pec-deck", "Pec deck", .chest, ["pec-deck", "reverse-pec-deck"], to: 120),
        Station(
            "lat-pulldown", "Lat pulldown", .back, ["lat-pulldown-wide", "lat-pulldown-close-neutral"],
            to: 120, addOn: 2.5),
        Station(
            "cable-row", "Cable row", .back, ["cable-row-narrow", "cable-row-wide-neutral", "cable-row-underhand"],
            to: 120, addOn: 2.5),
        Station(
            "chest-supported-row", "Row with chest pad", .back,
            ["chest-supported-row-wide", "chest-supported-row-narrow"], to: 120),
        Station("lat-pulldown-machine", "Lat pulldown machine", .back, ["lat-pulldown-machine"], to: 120),
        Station(
            "assisted-dip-chin", "Assisted dips and pull-ups", .back, ["assisted-pull-up-wide", "assisted-chest-dip"],
            to: 80),
        Station("shoulder-press", "Shoulder press", .shoulders, ["shoulder-press-machine"]),
        Station("lateral-raise", "Lateral raise machine", .shoulders, ["lateral-raise-machine"]),
        Station("preacher-curl", "Preacher curl machine", .arms, ["preacher-curl-machine"], to: 80),
        Station("triceps-press", "Triceps press machine", .arms, ["triceps-press-machine"], to: 120),
        Station("leg-press", "Leg press", .legs, ["leg-press", "leg-press-calf-raise"], from: 20, to: 300, step: 10),
        Station("leg-press-dual", "Leg press, independent legs", .legs, ["leg-press-dual"], from: 10, to: 250, step: 10),
        Station("hack-squat", "Hack squat", .legs, ["hack-squat"], to: 200),
        Station("leg-extension", "Leg extension", .legs, ["leg-extension", "leg-curl-on-extension"], to: 120),
        Station("lying-leg-curl", "Lying leg curl", .legs, ["lying-leg-curl"]),
        Station("seated-leg-curl", "Seated leg curl", .legs, ["seated-leg-curl"]),
        Station("hip-abduction", "Abductor machine", .legs, ["hip-abduction-machine"], to: 120),
        Station("glute-kickback", "Glute machine", .legs, ["glute-kickback-machine"]),
        Station("standing-calf", "Standing calf raise", .legs, ["standing-calf-raise"], to: 200),
        Station("seated-calf", "Seated calf raise", .legs, ["seated-calf-raise"]),
        Station("ab-crunch", "Ab machine", .core, ["ab-crunch-machine"]),
        Station(
            "cable-tower", "Cable tower", .arms,
            [
                "triceps-pushdown", "triceps-pushdown-rope", "cable-overhead-extension", "behind-back-cable-curl",
                "cable-lateral-raise", "leaning-cable-lateral-raise", "face-pull-rope", "cable-upright-row",
                "low-to-high-cable-fly", "kneeling-cable-crunch",
            ],
            from: 2.5, to: 90, step: 2.5),
    ]
}

/// A typical gym to start from.
public struct GymPreset: Hashable, Identifiable, Sendable {
    public let id: String
    public let equipment: GymEquipment
    public let stationIDs: Set<String>

    public static let all = [large, small]

    /// A commercial gym with most machines.
    public static let large = GymPreset(
        id: "large",
        equipment: GymEquipment(),
        stationIDs: Set(Station.all.map(\.id)).subtracting(["lat-pulldown-machine", "leg-press-dual"])
    )

    /// Free weights, a cable tower and the basic machines.
    public static let small = GymPreset(
        id: "small",
        equipment: GymEquipment(
            lightestDumbbell: .kilograms(2.5), heaviestDumbbell: .kilograms(30), dumbbellStep: .kilograms(2.5)),
        stationIDs: ["chest-press", "lat-pulldown", "cable-row", "leg-press", "leg-extension", "lying-leg-curl", "cable-tower"]
    )
}
