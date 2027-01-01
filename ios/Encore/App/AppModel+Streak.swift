import CrewKit
import Foundation
import TrainingCore
import TrainingStore

extension WeekStreak {
    /// A single week is no run yet, so nobody new has to wonder about it.
    static let worthShowing = 2
}

/// What the page after a full week says.
struct FullWeek {
    let workouts: Int
    /// The days of this week with a workout, Monday first.
    let days: [Date]
    let streak: WeekStreak
    /// The best run before this week.
    let bestBefore: Int
    let hasNewJoker: Bool
}

extension AppModel {
    /// - Parameter date: Also a day to come. It looks as if nobody trained until then.
    func streak(at date: Date) -> WeekStreak {
        setup.streak(trainedOn: read { try $0.trainedDates() } ?? [], at: date, calendar: .crew)
    }

    /// Only the workout that fills the week gets one.
    func fullWeek(since before: WeekStreak) -> FullWeek? {
        let streak = streak
        guard let week = streak.current, week.state == .full, before.current?.state != .full else { return nil }
        let monday = Calendar.crew.monday(of: .now)
        let days = Set((read { try $0.trainedDates() } ?? []).filter { $0 >= monday }.map(Calendar.current.startOfDay))
        return FullWeek(
            workouts: week.trained, days: days.sorted(), streak: streak, bestBefore: before.best,
            hasNewJoker: streak.hasJoker && !before.hasJoker)
    }
}
