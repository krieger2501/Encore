/// The weekly duel: everybody can fill twelve plates, whether the plan has two workouts or five.
public enum CrewScore {
    public static let plates = 12
    static let pointsPerWorkout = 3
    /// From here on a workout brings all its points.
    static let manyWins = 3

    /// - Parameters:
    ///   - wins: Better exercises per finished workout of the week. A first time counts as better.
    ///   - planned: Workouts that the plan has in mind for a week.
    public static func plates(wins: [Int], planned: Int) -> Int {
        let planned = max(1, planned)
        // More workouts than planned bring nothing extra, so the best ones count.
        let points = wins.map { $0 >= manyWins ? 3 : $0 > 0 ? 2 : 1 }.sorted(by: >).prefix(planned).reduce(0, +)
        let full = planned * pointsPerWorkout
        return (points * plates + full / 2) / full
    }

    /// Something heavy to move together in a month, always a bit more than last month.
    public static func goal(kilogramsLastMonth: Int, members: Int) -> (yardstick: Yardstick, count: Int, tonnes: Int) {
        // Without a last month, about what a crew of this size moves with two workouts a week.
        let last = kilogramsLastMonth > 0 ? Double(kilogramsLastMonth) / 1000 * 1.05 : Double(max(1, members)) * 40
        let options = Yardstick.allCases.flatMap { stick in (1...20).map { (stick, $0, stick.tonnes * Double($0)) } }
        // "A jumbo jet" says more than "17 buses", so few large things win if they are not much heavier.
        let goal = options.filter { (last...last * 1.4).contains($0.2) }.min { ($0.1, $0.2) < ($1.1, $1.2) }
            ?? options.filter { $0.2 >= last }.min { $0.2 < $1.2 } ?? (.rocket, 20, Yardstick.rocket.tonnes * 20)
        return (goal.0, goal.1, Int(goal.2.rounded(.up)))
    }
}
