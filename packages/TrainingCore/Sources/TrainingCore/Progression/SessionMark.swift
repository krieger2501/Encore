/// How good a session was. It beats another one with a heavier top load,
/// or with more repetitions at the same top load.
public struct SessionMark: Comparable, Sendable {
    public let load: Weight
    /// All repetitions at the top load.
    public let reps: Int

    public init?(_ session: [SetRecord]) {
        guard let load = session.map(\.load).max() else { return nil }
        self.load = load
        self.reps = session.filter { $0.load == load }.reduce(0) { $0 + $1.reps }
    }

    public static func < (lhs: SessionMark, rhs: SessionMark) -> Bool {
        (lhs.load, lhs.reps) < (rhs.load, rhs.reps)
    }
}

/// What a session achieved compared with the one before it.
public enum SessionResult: Equatable, Sendable {
    /// First time on this machine.
    case first
    case heavier(by: Weight)
    case moreReps(Int)
    case held
    case below

    public init(today: SessionMark, before: SessionMark?) {
        guard let before else {
            self = .first
            return
        }
        if today.load > before.load {
            self = .heavier(by: today.load - before.load)
        } else if today.load < before.load || today.reps < before.reps {
            self = .below
        } else if today.reps > before.reps {
            self = .moreReps(today.reps - before.reps)
        } else {
            self = .held
        }
    }

    public var isWin: Bool {
        switch self {
        case .heavier, .moreReps: true
        case .first, .held, .below: false
        }
    }

    /// - Parameter countsHeld: While getting leaner, the same again is a success.
    public func isWin(countsHeld: Bool) -> Bool {
        isWin || countsHeld && self == .held
    }
}
