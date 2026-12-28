/// Compares the pulse of cardio sessions that were alike. A lower one at the same effort is a good sign, not proof.
public enum PulseTrend {
    public struct Session: Sendable {
        public var kind: CardioKind
        public var load: CardioLoad
        /// Average beats per minute.
        public var pulse: Int

        public init(kind: CardioKind, load: CardioLoad, pulse: Int) {
            self.kind = kind
            self.load = load
            self.pulse = pulse
        }
    }

    public struct Change: Equatable, Sendable {
        public var before: Int
        public var now: Int
    }

    /// Sessions on each side of the comparison. A single one says little.
    static let needed = 3

    /// Average of the last three sessions against the three before, all with the speed and incline of the newest.
    /// - Parameter sessions: Newest first.
    public static func change(in sessions: [Session]) -> Change? {
        guard let newest = sessions.first, newest.load.speed != nil else { return nil }
        let alike = sessions.filter {
            $0.kind == newest.kind && $0.load.speed == newest.load.speed && $0.load.incline == newest.load.incline
                && $0.load.intervals == newest.load.intervals
        }
        guard alike.count >= 2 * needed else { return nil }
        func average(_ part: ArraySlice<Session>) -> Int {
            (part.reduce(0) { $0 + $1.pulse } + part.count / 2) / part.count
        }
        return Change(before: average(alike[needed..<(2 * needed)]), now: average(alike[..<needed]))
    }
}
