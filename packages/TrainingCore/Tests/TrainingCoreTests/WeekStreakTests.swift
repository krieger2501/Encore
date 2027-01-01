import Testing

@testable import TrainingCore

struct WeekStreakTests {
    /// One number per week from week 1 on. The last one is the running week.
    private func streak(_ trained: [Int], target: Int = 3, paused: Set<Int> = []) -> WeekStreak {
        let weeks = Dictionary(uniqueKeysWithValues: trained.enumerated().map { ($0.offset + 1, $0.element) })
        return WeekStreak(trained: weeks, paused: paused, current: trained.count) { _ in target }
    }

    @Test func countsFullWeeksOnly() {
        #expect(streak([3, 3, 4, 0]).count == 3)
        #expect(streak([3, 2, 3, 3, 0]).count == 2)
        #expect(streak([0]).count == 0)
        #expect(WeekStreak(trained: [:], current: 9) { _ in 3 }.weeks.map(\.number) == [9])
    }

    @Test func runningWeekEndsNothing() {
        let before = streak([3, 3, 2])
        #expect(before.count == 2 && before.current?.state == .running)
        let after = streak([3, 3, 3])
        #expect(after.count == 3 && after.current?.state == .full)
    }

    @Test func jokerSavesOneWeek() {
        let earned = streak([3, 3, 3, 3, 0])
        #expect(earned.hasJoker && earned.weeksToJoker == nil)
        let saved = streak([3, 3, 3, 3, 1, 0])
        #expect(saved.count == 4 && saved.wasJustSaved && !saved.hasJoker && saved.weeksToJoker == 4)
        #expect(saved.weeks.map(\.state) == [.full, .full, .full, .full, .saved, .running])
        // The second one in a row ends it.
        #expect(streak([3, 3, 3, 3, 0, 0, 0]).count == 0)
        // Three weeks are not enough for a joker.
        #expect(streak([3, 3, 3, 0, 0]).count == 0)
    }

    @Test func nextJokerTakesFourWeeksAgain() {
        let trained = [3, 3, 3, 3, 0, 3, 3, 3]
        #expect(streak(trained + [0]).weeksToJoker == 1)
        #expect(streak(trained + [3]).hasJoker)
        #expect(streak(trained + [3]).count == 8)
        // Only one at a time: a year without a gap still saves a single week.
        #expect(streak(Array(repeating: 3, count: 12) + [0, 0, 0]).count == 0)
    }

    @Test func timeOffEndsNothing() {
        let away = streak([3, 3, 0, 0, 3, 0], paused: [3, 4])
        #expect(away.count == 3)
        #expect(away.weeks[2].state == .paused)
        // Whoever trains enough anyway gets the week.
        #expect(streak([3, 3, 0], paused: [2]).count == 2)
        // It costs no joker.
        #expect(streak([3, 3, 3, 3, 0, 0], paused: [5]).hasJoker)
    }

    @Test func remembersTheBestRun() {
        let streak = streak([3, 3, 3, 0, 3, 0])
        #expect(streak.best == 3 && streak.bestEnd == 3 && streak.count == 1)
    }
}
