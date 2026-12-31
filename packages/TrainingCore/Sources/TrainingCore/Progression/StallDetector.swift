/// Tells whether an exercise has stopped moving forward on one machine.
public enum StallDetector {
    public static let sessionLimit = 3

    /// In the phase "leaner", holding strength is a success, so only a real drop counts.
    /// - Parameter sessions: Working sets per session on this machine, newest first.
    public static func isStalled(_ sessions: [[SetRecord]], phase: Phase) -> Bool {
        let marks = sessions.reversed().compactMap(SessionMark.init)
        guard var best = marks.first else { return false }

        var withoutProgress = 0
        var belowBest = 0
        for mark in marks.dropFirst() {
            if mark > best {
                best = mark
                withoutProgress = 0
                belowBest = 0
            } else {
                withoutProgress += 1
                belowBest = mark < best ? belowBest + 1 : 0
            }
        }
        return (phase == .leaner ? belowBest : withoutProgress) >= sessionLimit
    }
}
