/// Finds the built-in exercise for a name from another app.
///
/// Only exact matches are proposed. Everything else is left for the user to decide in the guided import,
/// because a wrong match would mix two histories.
public struct ExerciseMapper: Sendable {
    /// Decisions the user made. They win over the built-in table.
    public var userChoices: [ExerciseKey: String]

    public init(userChoices: [ExerciseKey: String] = [:]) {
        self.userChoices = userChoices
    }

    public func definition(for key: ExerciseKey) -> ExerciseDefinition? {
        (userChoices[key] ?? Self.alphaProgression[key] ?? Self.english[Self.plain(key)]).flatMap(ExerciseCatalog.definition)
    }

    private static let english = Dictionary(
        hevyAndStrong.flatMap { id, titles in titles.map { (plain(ExerciseKey(title: $0)), id) } }
    ) { first, _ in first }

    /// Hevy writes "Pull Up" where others write "Pull-up", so case, hyphens and apostrophes do not count.
    static func plain(_ key: ExerciseKey) -> ExerciseKey {
        func plain(_ text: String) -> String {
            text.lowercased().filter { $0 != "'" && $0 != "’" }
                .split { $0 == " " || $0 == "-" }.joined(separator: " ")
        }
        return ExerciseKey(name: plain(key.name), equipment: plain(key.equipment))
    }

    static let alphaProgression: [ExerciseKey: String] = [
        .init(name: "Butterfly weit", equipment: "Maschine"): "pec-deck",
        .init(name: "Schrägbankdrücken", equipment: "Kurzhanteln"): "incline-dumbbell-press",
        .init(name: "Schrägbankdrücken 60°", equipment: "Kurzhanteln"): "incline-dumbbell-press",
        .init(name: "Bankdrücken", equipment: "Kurzhanteln"): "dumbbell-bench-press",
        .init(name: "Bankdrücken", equipment: "Langhantel"): "barbell-bench-press",
        .init(name: "Schrägbankdrücken", equipment: "Langhantel"): "incline-barbell-press",
        .init(name: "Bankdrücken eng", equipment: "Langhantel"): "close-grip-bench-press",
        .init(name: "Brustpresse", equipment: "Maschine"): "chest-press-machine",
        .init(name: "Schräge Brustpresse", equipment: "Maschine"): "incline-chest-press-machine",
        .init(name: "Fliegende nach oben", equipment: "Kabelzug"): "low-to-high-cable-fly",
        .init(name: "Brust Dips", equipment: "Körpergewicht"): "chest-dip",
        .init(name: "Brust Dips mit Unterstützung", equipment: "Maschine"): "assisted-chest-dip",
        .init(name: "Rudern mit Brustauflage weit", equipment: "Maschine"): "chest-supported-row-wide",
        .init(name: "Rudern mit Brustauflage eng", equipment: "Maschine"): "chest-supported-row-narrow",
        .init(name: "Rudern eng", equipment: "Kabelzug"): "cable-row-narrow",
        .init(name: "Rudern weit mit Neutralgriff", equipment: "Kabelzug"): "cable-row-wide-neutral",
        .init(name: "Einarmiges Rudern", equipment: "Kurzhanteln"): "one-arm-dumbbell-row",
        .init(name: "Rudern mit Untergriff", equipment: "Kabelzug"): "cable-row-underhand",
        .init(name: "Latzug weit mit Obergriff", equipment: "Kabelzug"): "lat-pulldown-wide",
        .init(name: "Latzug weit mit Obergriff", equipment: "Maschine"): "lat-pulldown-machine",
        .init(name: "Latzug eng mit Neutralgriff", equipment: "Kabelzug"): "lat-pulldown-close-neutral",
        .init(name: "Klimmzüge weit mit Obergriff", equipment: "Körpergewicht"): "pull-up-wide",
        .init(name: "Klimmzüge mit Unterstützung weit mit Obergriff", equipment: "Maschine"): "assisted-pull-up-wide",
        .init(name: "Butterfly Reverse weit", equipment: "Maschine"): "reverse-pec-deck",
        .init(name: "Reverse Flys auf der Schrägbank", equipment: "Kurzhanteln"): "incline-reverse-fly",
        .init(name: "Face Pulls mit dem Seil", equipment: "Kabelzug"): "face-pull-rope",
        .init(name: "Seitheben", equipment: "Kabelzug"): "cable-lateral-raise",
        .init(name: "Seitheben zur Seite geneigt", equipment: "Kabelzug"): "leaning-cable-lateral-raise",
        .init(name: "Seitheben", equipment: "Maschine"): "lateral-raise-machine",
        .init(name: "Seitheben", equipment: "Kurzhanteln"): "dumbbell-lateral-raise",
        .init(name: "Seitheben im Sitzen", equipment: "Kurzhanteln"): "dumbbell-lateral-raise",
        .init(name: "Aufrechtes Rudern", equipment: "Kabelzug"): "cable-upright-row",
        .init(name: "Schulterdrücken im Sitzen", equipment: "Kurzhanteln"): "seated-dumbbell-press",
        .init(name: "Arnold Press", equipment: "Kurzhanteln"): "arnold-press",
        .init(name: "Schulterpresse", equipment: "Maschine"): "shoulder-press-machine",
        .init(name: "Trizepsdrücken", equipment: "Kabelzug"): "triceps-pushdown",
        .init(name: "Trizepsdrücken mit dem Seil", equipment: "Kabelzug"): "triceps-pushdown-rope",
        .init(name: "Trizepsdrücken über dem Kopf", equipment: "Kabelzug"): "cable-overhead-extension",
        .init(name: "Trizepsdrücken über dem Kopf mit dem Seil", equipment: "Kabelzug"): "cable-overhead-extension",
        .init(name: "Trizepsdrücken über dem Kopf", equipment: "Kurzhanteln"): "dumbbell-overhead-extension",
        .init(name: "Stirnpressen", equipment: "SZ-Stange"): "ez-bar-skullcrusher",
        .init(name: "Trizepsdrücken", equipment: "Maschine"): "triceps-press-machine",
        .init(name: "Preacher Curls", equipment: "Kurzhanteln"): "dumbbell-preacher-curl",
        .init(name: "Preacher Curls", equipment: "Maschine"): "preacher-curl-machine",
        .init(name: "Schrägbank Curls", equipment: "Kurzhanteln"): "incline-dumbbell-curl",
        .init(name: "Curls hinter dem Rücken", equipment: "Kabelzug"): "behind-back-cable-curl",
        .init(name: "Hammer Curls", equipment: "Kurzhanteln"): "hammer-curl",
        .init(name: "Crunches im Knien", equipment: "Kabelzug"): "kneeling-cable-crunch",
        .init(name: "Bauchmaschine dual", equipment: "Maschine"): "ab-crunch-machine",
        .init(name: "Crunches auf der Negativbank", equipment: "Körpergewicht"): "decline-crunch",
        .init(name: "Hängendes Beinheben", equipment: "Körpergewicht"): "hanging-leg-raise",
        .init(name: "Kniebeugen", equipment: "Langhantel"): "barbell-squat",
        .init(name: "Hackenschmidt Kniebeugen", equipment: "Maschine"): "hack-squat",
        .init(name: "Beinpresse", equipment: "Maschine"): "leg-press",
        .init(name: "Beinpresse dual", equipment: "Maschine"): "leg-press-dual",
        .init(name: "Bulgarian Split Squats", equipment: "Kurzhanteln"): "bulgarian-split-squat",
        .init(name: "Beinstrecken", equipment: "Maschine"): "leg-extension",
        .init(name: "Beinbeugen im Liegen", equipment: "Maschine"): "lying-leg-curl",
        .init(name: "Beinbeugen im Sitzen", equipment: "Maschine"): "seated-leg-curl",
        .init(name: "Beinbeugen am Beinstrecker", equipment: "Maschine"): "leg-curl-on-extension",
        .init(name: "Kreuzheben", equipment: "Langhantel"): "barbell-deadlift",
        .init(name: "Rumänisches Kreuzheben", equipment: "Langhantel"): "barbell-romanian-deadlift",
        .init(name: "Rumänisches Kreuzheben", equipment: "Kurzhanteln"): "dumbbell-romanian-deadlift",
        .init(name: "Hyperextensions", equipment: "Körpergewicht"): "back-extension",
        .init(name: "Kickbacks", equipment: "Maschine"): "glute-kickback-machine",
        .init(name: "Abduktoren", equipment: "Maschine"): "hip-abduction-machine",
        .init(name: "Wadenheben im Sitzen", equipment: "Maschine"): "seated-calf-raise",
        .init(name: "Wadenheben an der Beinpresse", equipment: "Maschine"): "leg-press-calf-raise",
        .init(name: "Wadenheben im Stehen", equipment: "Maschine"): "standing-calf-raise",
        .init(name: "Wadenheben im Stehen", equipment: "Kurzhanteln"): "dumbbell-calf-raise",
    ]
}
