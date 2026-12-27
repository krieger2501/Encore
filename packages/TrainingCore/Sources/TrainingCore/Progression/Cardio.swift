public enum CardioKind: String, CaseIterable, Codable, Sendable {
    case treadmill, bike, crossTrainer, stairs, rowing, outdoorWalk, outdoorRun

    /// Speed and incline only mean something on a treadmill.
    public var hasSpeed: Bool { self == .treadmill }
}

public enum CardioFeeling: String, CaseIterable, Codable, Sendable {
    case easy, moderate, hard
}

/// Numbers of one cardio session. Speed is stored in meters per hour and incline in tenths of a percent,
/// so nothing gets lost by rounding.
public struct CardioLoad: Hashable, Codable, Sendable {
    public var minutes: Int
    public var speed: Int?
    public var incline: Int?

    public init(minutes: Int, speed: Int? = nil, incline: Int? = nil) {
        self.minutes = minutes
        self.speed = speed
        self.incline = incline
    }
}

/// Suggests the next session from how the last one felt. One small step at a time.
public enum CardioAdvisor {
    public static let speedStep = 200
    public static let minuteStep = 5
    public static let slowest = 2000

    public static func next(after load: CardioLoad, feeling: CardioFeeling) -> CardioLoad {
        var next = load
        switch feeling {
        case .moderate:
            break
        case .easy:
            if let speed = load.speed { next.speed = speed + speedStep } else { next.minutes += minuteStep }
        case .hard:
            if let speed = load.speed {
                next.speed = max(slowest, speed - speedStep)
            } else {
                next.minutes = max(minuteStep, load.minutes - minuteStep)
            }
        }
        return next
    }
}
