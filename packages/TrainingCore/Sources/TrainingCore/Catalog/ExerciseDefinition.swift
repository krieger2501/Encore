public enum Muscle: String, CaseIterable, Codable, Sendable {
    case chest, frontDelts, sideDelts, rearDelts, lats, upperBack, lowerBack
    case biceps, triceps, forearms, abs, glutes, quads, hamstrings, abductors, adductors, calves
}

public enum Equipment: String, CaseIterable, Codable, Sendable {
    case machine, cable, dumbbell, barbell, ezBar, bodyWeight
    /// A bar that slides on rails.
    case smith
    case trapBar
}

/// An exercise. The `id` is stored with the history and must never change.
public struct ExerciseDefinition: Hashable, Identifiable, Sendable {
    public let id: String
    public let name: String
    public let equipment: Equipment
    /// Muscles that count as one full set.
    public let direct: Set<Muscle>
    /// Muscles that count as half a set.
    public let indirect: Set<Muscle>
    /// Held for some time. What counts as repetitions elsewhere are seconds here.
    public internal(set) var isTimed = false
    /// Left and right one after the other. Both together are one set.
    public internal(set) var isOneSided = false
    /// Machines for it usually get plates instead of a stack with a pin.
    public internal(set) var usesPlates = false
    /// How much of the body is moved, if the body is the load. A rough share, only to compare sets and to add up what was moved.
    public internal(set) var bodyShare = 1.0
    /// Other names people know it by, in any language.
    public internal(set) var aliases: [String] = []
    /// The figure to show, if it is not its own.
    public internal(set) var figureID: String?
}

extension ExerciseDefinition {
    /// An exercise that somebody added. `figure` is a built-in one that looks similar.
    public init(
        ownID: String, name: String, equipment: Equipment, direct: Set<Muscle>, indirect: Set<Muscle>, isTimed: Bool,
        isOneSided: Bool, figure: String
    ) {
        self.init(
            id: ownID, name: name, equipment: equipment, direct: direct, indirect: indirect.subtracting(direct), isTimed: isTimed,
            isOneSided: isOneSided, figureID: figure)
    }

    /// What of the body counts as load, on top of the weight that was added.
    public func bodyLoad(of bodyWeight: Weight) -> Weight {
        movesBodyWeight ? Weight(grams: Int(Double(bodyWeight.grams) * bodyShare)) : .zero
    }

    public var usesBar: Bool {
        [.barbell, .ezBar, .smith, .trapBar].contains(equipment)
    }

    /// Whether a search text fits the name in the language of the user, the English one, another common one, or a muscle.
    public func matches(_ search: String, localizedName: String, muscles: [String] = []) -> Bool {
        let words = search.lowercased().split(separator: " ")
        guard !words.isEmpty else { return true }
        let texts = ([localizedName, name] + aliases + muscles).map { $0.lowercased() }
        return texts.contains { text in words.allSatisfy(text.contains) }
            || words.allSatisfy { word in texts.contains { $0.contains(word) } }
    }
}

extension ExerciseDefinition {
    /// Whether the load depends on one particular machine. Free weights feel the same in every gym.
    public var needsMachine: Bool {
        equipment == .machine || equipment == .cable
    }

    /// The machine takes weight off, so less help is progress. Its loads are negative.
    public var isAssisted: Bool {
        id.hasPrefix("assisted-")
    }

    /// Body weight is part of the load.
    public var movesBodyWeight: Bool {
        equipment == .bodyWeight || isAssisted
    }

    /// The part of the body with the most trained muscles. If that is a tie, the upper one.
    public var region: BodyRegion {
        let regions = direct.map(\.region)
        func count(_ region: BodyRegion) -> Int { regions.count { $0 == region } }
        return BodyRegion.allCases.reduce(.core) { count($1) > count($0) ? $1 : $0 }
    }
}

/// A rough part of the body, for grouping lists.
public enum BodyRegion: String, CaseIterable, Sendable {
    case chest, back, shoulders, arms, legs, core
}

extension Muscle {
    public var region: BodyRegion {
        switch self {
        case .chest: .chest
        case .lats, .upperBack, .lowerBack: .back
        case .frontDelts, .sideDelts, .rearDelts: .shoulders
        case .biceps, .triceps, .forearms: .arms
        case .glutes, .quads, .hamstrings, .abductors, .adductors, .calves: .legs
        case .abs: .core
        }
    }
}
