/// The next target for exercises that are held, like planks. Seconds take the place of repetitions.
public enum HoldAdvisor {
    public static let step = 5
    public static let first = 30
    public static let longest = 300
    /// Time to get into position after the button was tapped.
    public static let secondsToGetReady = 5

    /// - Parameters:
    ///   - history: Past sessions, newest first. The repetitions of a set are its seconds.
    ///   - isRestarting: The first time after a long break, and the user wants to start lighter.
    ///   - isSuggesting: Without suggestions, the last time comes again.
    public static func session(
        after history: [SessionPlanner.PastSession], sets: Int, ladder: LoadLadder, isRestarting: Bool = false,
        isSuggesting: Bool = true
    ) -> SessionPlanner.Session {
        guard let last = history.first(where: { !$0.sets.isEmpty }), let load = last.sets.map(\.load).max(),
            let shortest = last.sets.filter({ $0.load == load }).map(\.reps).min()
        else { return .init(load: ladder.loads.first ?? .zero, reps: Array(repeating: first, count: sets), reason: .firstTime) }
        let even = max(step, shortest / step * step)
        let available = ladder.closest(notAbove: load) ?? load
        func session(_ seconds: Int, _ reason: SessionPlanner.Reason) -> SessionPlanner.Session {
            .init(load: available, reps: Array(repeating: min(longest, max(step, seconds)), count: sets), reason: reason)
        }
        if !isSuggesting { return session(even, .lastTime) }
        if isRestarting { return session(even - 2 * step, .afterBreak) }
        return session(even + step, .moreReps)
    }
}
