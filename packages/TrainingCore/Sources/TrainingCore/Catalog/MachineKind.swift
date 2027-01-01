/// What people call one thing in a gym, no matter how many versions of it exist: "Chest press" is flat, incline and decline.
/// Few enough to see all of them at once.
public struct MachineKind: Hashable, Identifiable, Sendable {
    /// One version of a kind.
    public struct Variant: Hashable, Identifiable, Sendable {
        /// Short, because the name of the kind stands above it: "Inclined".
        public let name: String
        public let station: Station
        public var id: String { station.id }
    }

    public let id: String
    public let name: String
    /// The usual one first.
    public let variants: [Variant]

    init(_ id: String, _ name: String, _ variants: [(stationID: String, name: String)]) {
        self.id = id
        self.name = name
        self.variants = variants.compactMap { variant in
            Station.all.first { $0.id == variant.stationID }.map { Variant(name: variant.name, station: $0) }
        }
    }

    /// From the chest down, the way plans are written.
    public static let all: [MachineKind] = [
        MachineKind(
            "chest-press", "Chest press",
            [("chest-press", "Flat"), ("incline-chest-press", "Inclined"), ("decline-chest-press", "Decline")]),
        MachineKind("pec-deck", "Pec deck", [("pec-deck", "Pec deck")]),
        MachineKind(
            "lat-pulldown", "Lat pulldown",
            [("lat-pulldown", "On the cable"), ("lat-pulldown-machine", "Machine with handles"), ("pullover", "Pullover")]),
        MachineKind(
            "row", "Rows",
            [("cable-row", "On the cable"), ("chest-supported-row", "With chest pad"), ("t-bar-row", "T-bar"), ("high-row", "High row")]),
        MachineKind("assisted", "Pull-up assist", [("assisted-dip-chin", "Dips and pull-ups")]),
        MachineKind("back-extension", "Back extension", [("back-extension", "Back extension")]),
        MachineKind("shoulder-press", "Shoulder press", [("shoulder-press", "Shoulder press")]),
        MachineKind("lateral-raise", "Lateral raise", [("lateral-raise", "Lateral raise")]),
        MachineKind("biceps", "Biceps curls", [("preacher-curl", "Preacher curls")]),
        MachineKind("triceps", "Triceps", [("triceps-press", "Dip machine"), ("triceps-extension", "Triceps extension")]),
        MachineKind("cable-tower", "Cable tower", [("cable-tower", "Cable tower")]),
        MachineKind("leg-press", "Leg press", [("leg-press", "Both legs"), ("leg-press-dual", "One leg each")]),
        MachineKind("squat", "Squat", [("hack-squat", "Hack squat"), ("pendulum-squat", "Pendulum squat"), ("belt-squat", "Belt squat")]),
        MachineKind("leg-extension", "Leg extension", [("leg-extension", "Leg extension")]),
        MachineKind(
            "leg-curl", "Leg curl",
            [("lying-leg-curl", "Lying"), ("seated-leg-curl", "Seated"), ("standing-leg-curl", "Standing")]),
        MachineKind(
            "hips", "Hips",
            [("hip-abduction", "Abductors"), ("hip-adduction", "Adductors"), ("standing-hip-abduction", "Abductors, standing")]),
        MachineKind("glutes", "Glutes", [("glute-kickback", "Kickback"), ("hip-thrust", "Hip thrust")]),
        MachineKind("calves", "Calves", [("standing-calf", "Standing"), ("seated-calf", "Seated")]),
        MachineKind("abs", "Abs", [("ab-crunch", "Crunches"), ("rotary-torso", "Rotary torso")]),
    ]

    /// The kind that a station is a version of.
    public static func kind(of station: Station) -> MachineKind? {
        all.first { $0.variants.contains { $0.station == station } }
    }
}

extension Station {
    /// The station where an exercise is done. Own exercises have none.
    public static func station(for exerciseID: String) -> Station? { byExercise[exerciseID] }

    private static let byExercise: [String: Station] = Dictionary(
        uniqueKeysWithValues: all.flatMap { station in station.exerciseIDs.map { ($0, station) } })
}

extension ExerciseCatalog {
    /// Everything that is done with the bar on rails.
    public static let onSmithMachine = all.filter { $0.equipment == .smith }

    /// The closest exercise for the same part of the body, for a gym that does not have the machine.
    /// - Parameters:
    ///   - excluded: What is done that day anyway.
    ///   - isAvailable: Whether the gym has what the exercise needs.
    public static func substitute(
        for exercise: ExerciseDefinition, excluding excluded: Set<String> = [], among exercises: [ExerciseDefinition] = all,
        isAvailable: (ExerciseDefinition) -> Bool
    ) -> ExerciseDefinition? {
        alternatives(to: exercise, among: exercises).first {
            $0.region == exercise.region && $0.isTimed == exercise.isTimed && !excluded.contains($0.id) && isAvailable($0)
        }
    }
}
