/// A milestone, shown as a weight plate with a number on it.
public struct Medal: Hashable, Sendable {
    public enum Kind: String, CaseIterable, Sendable {
        case workouts, weeksInARow, tonnes, benchPress, squat, deadlift, pullUps, weightedPullUps

        /// Every step that counts, smallest first.
        var steps: [Int] {
            switch self {
            case .workouts: [1, 10, 25, 50, 100, 200, 300, 500, 1000]
            case .weeksInARow: [4, 8, 12, 26, 52, 104]
            case .tonnes: [10, 50, 100, 250, 500, 1000, 2500, 5000]
            case .benchPress: [40, 60, 80, 100, 120, 140, 160]
            case .squat: [60, 80, 100, 120, 140, 160, 180, 200]
            case .deadlift: [60, 80, 100, 120, 140, 160, 180, 200, 220]
            case .pullUps: [1, 5, 10, 15, 20]
            case .weightedPullUps: [10, 20, 30, 40, 50]
            }
        }

        /// Exercises that count, as identifiers of the catalog.
        public var exerciseIDs: Set<String> {
            switch self {
            case .workouts, .weeksInARow, .tonnes: []
            case .benchPress: ["barbell-bench-press"]
            case .squat: ["barbell-squat"]
            case .deadlift: ["barbell-deadlift"]
            case .pullUps, .weightedPullUps: ["pull-up-wide"]
            }
        }
    }

    public var kind: Kind
    public var value: Int

    public init(kind: Kind, value: Int) {
        self.kind = kind
        self.value = value
    }
}

public enum Medals {
    public struct Next: Equatable, Sendable {
        public var medal: Medal
        /// What is there already.
        public var value: Int
        public var progress: Double { Double(value) / Double(medal.value) }
    }

    /// The highest step reached in each kind.
    public static func earned(_ values: [Medal.Kind: Int]) -> [Medal] {
        Medal.Kind.allCases.compactMap { kind in
            kind.steps.last { $0 <= values[kind] ?? 0 }.map { Medal(kind: kind, value: $0) }
        }
    }

    /// The next step in each kind, the closest first. Kinds without a start are left out.
    public static func next(_ values: [Medal.Kind: Int]) -> [Next] {
        Medal.Kind.allCases.compactMap { kind -> Next? in
            guard let value = values[kind], value > 0, let step = kind.steps.first(where: { $0 > value }) else { return nil }
            return Next(medal: Medal(kind: kind, value: step), value: value)
        }
        .sorted { $0.progress > $1.progress }
    }

    /// The longest run without a gap.
    /// - Parameters:
    ///   - weeks: Numbers of the weeks with training, in any order.
    ///   - paused: Weeks with time off. They count for nothing, but they do not end a run either.
    public static func longestStreak(weeks: some Sequence<Int>, paused: Set<Int> = []) -> Int {
        var longest = 0
        var current = 0
        var last: Int?
        for week in Set(weeks).sorted() {
            let isRun = last.map { ($0 + 1..<week).allSatisfy(paused.contains) } ?? false
            current = isRun ? current + 1 : 1
            longest = max(longest, current)
            last = week
        }
        return longest
    }
}
