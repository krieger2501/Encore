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
    /// With intervals this follows from them.
    public private(set) var minutes: Int
    /// The fast part, if there are intervals.
    public var speed: Int?
    public var incline: Int?
    /// `nil` for a steady session.
    public var intervals: Intervals? {
        didSet { if let intervals { minutes = intervals.minutes } }
    }

    public init(minutes: Int, speed: Int? = nil, incline: Int? = nil, intervals: Intervals? = nil) {
        self.minutes = intervals?.minutes ?? minutes
        self.speed = speed
        self.incline = incline
        self.intervals = intervals
    }

    /// Changes the length of a steady session.
    public mutating func setMinutes(_ minutes: Int) {
        guard intervals == nil else { return }
        self.minutes = minutes
    }

    /// Everything that happens one after the other.
    public var phases: [CardioPhase] {
        intervals?.phases(speed: speed) ?? [CardioPhase(kind: .steady, seconds: minutes * 60, speed: speed)]
    }

    /// Meters, if the speed is known.
    public func distance(after seconds: Int? = nil) -> Int? {
        guard speed != nil else { return nil }
        var left = seconds ?? .max
        return phases.reduce(0) { sum, phase in
            let part = min(left, phase.seconds)
            left -= part
            return sum + (phase.speed ?? 0) * part / 3600
        }
    }
}

/// Fast and easy parts in turns, with an easy start and end.
public struct Intervals: Hashable, Codable, Sendable {
    public var rounds: Int
    public var fastSeconds: Int
    public var easySeconds: Int
    public var easySpeed: Int?
    /// Both at the start and at the end.
    public var warmUpSeconds: Int

    public init(rounds: Int, fastSeconds: Int, easySeconds: Int, easySpeed: Int? = nil, warmUpSeconds: Int = 300) {
        self.rounds = rounds
        self.fastSeconds = fastSeconds
        self.easySeconds = easySeconds
        self.easySpeed = easySpeed
        self.warmUpSeconds = warmUpSeconds
    }

    /// Long and hard, the classic for endurance.
    public static let long = Intervals(rounds: 4, fastSeconds: 240, easySeconds: 180, easySpeed: 5500)
    /// Short and faster, easier to start with.
    public static let short = Intervals(rounds: 8, fastSeconds: 60, easySeconds: 90, easySpeed: 5500)

    /// There is no easy part after the last round, the way out follows at once.
    public var seconds: Int {
        2 * warmUpSeconds + rounds * fastSeconds + max(0, rounds - 1) * easySeconds
    }

    public var minutes: Int { (seconds + 30) / 60 }

    /// Same lengths, whatever the rounds and speeds are.
    public func hasSameShape(as other: Intervals) -> Bool {
        fastSeconds == other.fastSeconds && easySeconds == other.easySeconds
    }

    func phases(speed: Int?) -> [CardioPhase] {
        var phases = [CardioPhase(kind: .warmUp, seconds: warmUpSeconds, speed: easySpeed)]
        for round in 1...max(1, rounds) {
            if round > 1 { phases.append(CardioPhase(kind: .easy, seconds: easySeconds, speed: easySpeed, round: round - 1)) }
            phases.append(CardioPhase(kind: .fast, seconds: fastSeconds, speed: speed, round: round))
        }
        phases.append(CardioPhase(kind: .coolDown, seconds: warmUpSeconds, speed: easySpeed))
        return phases.filter { $0.seconds > 0 }
    }
}

public struct CardioPhase: Hashable, Sendable {
    public enum Kind: Sendable {
        case steady, warmUp, fast, easy, coolDown
    }

    public var kind: Kind
    public var seconds: Int
    public var speed: Int?
    /// Counts from 1. Only for fast and easy parts.
    public var round: Int?

    public init(kind: Kind, seconds: Int, speed: Int? = nil, round: Int? = nil) {
        self.kind = kind
        self.seconds = seconds
        self.speed = speed
        self.round = round
    }
}

/// A session that is running. It only knows points in time, so it goes on while the app is closed.
public struct CardioClock: Hashable, Codable, Sendable {
    public var load: CardioLoad
    /// Seconds that count, up to the last time the clock was started.
    public private(set) var secondsBefore = 0.0
    /// When the clock was started last, in seconds of any steady time scale. `nil` during a pause.
    public private(set) var runningSince: Double?

    public init(load: CardioLoad, startedAt time: Double) {
        self.load = load
        runningSince = time
    }

    public var isPaused: Bool { runningSince == nil }

    public func elapsed(at time: Double) -> Double {
        min(Double(totalSeconds), secondsBefore + (runningSince.map { max(0, time - $0) } ?? 0))
    }

    public var totalSeconds: Int { load.phases.reduce(0) { $0 + $1.seconds } }

    public func isOver(at time: Double) -> Bool { elapsed(at: time) >= Double(totalSeconds) }

    public mutating func pause(at time: Double) {
        secondsBefore = elapsed(at: time)
        runningSince = nil
    }

    public mutating func resume(at time: Double) {
        guard isPaused else { return }
        runningSince = time
    }

    /// Goes to the start of the next phase.
    public mutating func skipPhase(at time: Double) {
        secondsBefore = elapsed(at: time) + position(at: time).left
        if !isPaused { runningSince = time }
    }

    public struct Position: Hashable, Sendable {
        public var index: Int
        /// Seconds until the next phase.
        public var left: Double
    }

    public func position(at time: Double) -> Position {
        let phases = load.phases
        var left = elapsed(at: time)
        for (index, phase) in phases.enumerated() {
            if left < Double(phase.seconds) { return Position(index: index, left: Double(phase.seconds) - left) }
            left -= Double(phase.seconds)
        }
        return Position(index: phases.count - 1, left: 0)
    }

    /// How far away the start of each coming phase is, and the end as the last one.
    public func changes(at time: Double) -> [(seconds: Double, phase: CardioPhase?)] {
        let phases = load.phases
        let now = position(at: time)
        var seconds = now.left
        var changes: [(Double, CardioPhase?)] = []
        for phase in phases.dropFirst(now.index + 1) {
            changes.append((seconds, phase))
            seconds += Double(phase.seconds)
        }
        return changes + [(seconds, nil)]
    }

    /// Fast rounds that are complete.
    public func finishedRounds(at time: Double) -> Int {
        var left = elapsed(at: time)
        return load.phases.count { phase in
            defer { left -= Double(phase.seconds) }
            return phase.kind == .fast && left >= Double(phase.seconds)
        }
    }
}

/// Suggests the next session from how the last one felt. One small step at a time.
public enum CardioAdvisor {
    public static let speedStep = 200
    public static let minuteStep = 5
    public static let slowest = 2000
    static let rounds = 2...10

    public static func next(after load: CardioLoad, feeling: CardioFeeling) -> CardioLoad {
        var next = load
        if load.speed == nil, var intervals = load.intervals {
            // Without a speed only the number of rounds can change.
            let step = feeling == .easy ? 1 : feeling == .hard ? -1 : 0
            intervals.rounds = min(rounds.upperBound, max(rounds.lowerBound, intervals.rounds + step))
            next.intervals = intervals
            return next
        }
        switch feeling {
        case .moderate:
            break
        case .easy:
            if let speed = load.speed { next.speed = speed + speedStep } else { next.setMinutes(load.minutes + minuteStep) }
        case .hard:
            if let speed = load.speed {
                next.speed = max(slowest, speed - speedStep)
            } else {
                next.setMinutes(max(minuteStep, load.minutes - minuteStep))
            }
        }
        return next
    }
}
