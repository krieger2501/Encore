public enum Muscle: String, CaseIterable, Codable, Sendable {
    case chest, frontDelts, sideDelts, rearDelts, lats, upperBack, lowerBack
    case biceps, triceps, abs, glutes, quads, hamstrings, abductors, calves
}

public enum Equipment: String, CaseIterable, Codable, Sendable {
    case machine, cable, dumbbell, barbell, ezBar, bodyWeight
}

/// A built-in exercise. Its `id` is stored with the history and must never change.
public struct ExerciseDefinition: Hashable, Identifiable, Sendable {
    public let id: String
    public let name: String
    public let equipment: Equipment
    /// Muscles that count as one full set.
    public let direct: Set<Muscle>
    /// Muscles that count as half a set.
    public let indirect: Set<Muscle>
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
        case .biceps, .triceps: .arms
        case .glutes, .quads, .hamstrings, .abductors, .calves: .legs
        case .abs: .core
        }
    }
}
