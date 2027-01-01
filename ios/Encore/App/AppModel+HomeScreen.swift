import CrewKit
import Foundation
import TrainingCore
import TrainingStore
import WidgetKit

// The widget on the Home Screen.
extension AppModel {
    /// Every change ends up here, but most of them change nothing on the Home Screen.
    func showOnHomeScreen() {
        // A running workout is on the Lock Screen. The widget follows when it is done.
        guard isLoaded, setup.activeWorkout == nil, homeState().save() else { return }
        WidgetCenter.shared.reloadTimelines(ofKind: HomeState.kind)
    }

    /// Two weeks from today on, as if nobody trained. Empty without a plan.
    func homeState() -> HomeState {
        guard setup.days.contains(where: { !$0.slots.isEmpty }) else { return HomeState() }
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        let isDone = isDoneForToday
        // `nil` is time off.
        var days: [TrainingSetup.Day?] = [timeOff != nil ? nil : isDone ? Self.freeDay : currentDay] + coming(15)
        // Without fixed days the next workout waits, however long it takes.
        if !setup.hasFixedDays, let first = days.firstIndex(where: { $0?.slots.isEmpty == false }), let day = days[first] {
            for index in days.indices where index > first && days[index] != nil { days[index] = day }
        }
        var streaks: [Date: WeekStreak] = [:]
        let entries = (0..<14).compactMap { offset -> HomeState.Entry? in
            guard days.indices.contains(offset), let date = calendar.date(byAdding: .day, value: offset, to: today) else { return nil }
            let monday = Calendar.crew.monday(of: date)
            let streak = streaks[monday] ?? self.streak(at: max(date, .now))
            streaks[monday] = streak
            guard days[offset] != nil else { return awayEntry(on: date, streak) }
            guard let next = days.indices.first(where: { $0 >= offset && days[$0]?.slots.isEmpty == false }), let day = days[next],
                let nextDate = calendar.date(byAdding: .day, value: next - offset, to: date)
            else { return nil }
            let title = switch next - offset {
            case 0: localized("Today")
            case 1: localized("Tomorrow")
            default: nextDate.formatted(.dateTime.weekday(.wide).locale(AppLanguage.current.locale))
            }
            let minutes = self.minutes(for: day.slots)
            return entry(
                on: date, title: title, name: day.day.displayName, detail: localized("\(day.slots.count) exercises, \(minutes) min"),
                shortDetail: localized("\(minutes) min"), exercises: day.slots.prefix(3).map { exerciseName($0.exerciseID) },
                isToday: next == offset, streak)
        }
        return HomeState(entries: entries)
    }

    private func awayEntry(on date: Date, _ streak: WeekStreak) -> HomeState.Entry {
        let end = timeOff?.end?.formatted(.dateTime.day().month(.abbreviated).locale(AppLanguage.current.locale))
        let detail = streak.count >= WeekStreak.worthShowing ? localized("Your weeks wait") : ""
        return entry(
            on: date, title: localized("Time off"), name: end.map { localized("Until \($0)") } ?? localized("Everything waits"), detail: detail,
            shortDetail: detail, exercises: [], isToday: false, streak)
    }

    private func entry(
        on date: Date, title: String, name: String, detail: String, shortDetail: String, exercises: [String], isToday: Bool, _ streak: WeekStreak
    ) -> HomeState.Entry {
        let week = streak.current
        let (trained, target) = (week?.trained ?? 0, week?.target ?? plannedPerWeek)
        let hasRun = streak.count >= WeekStreak.worthShowing
        return HomeState.Entry(
            date: date, title: title, name: name, detail: detail, shortDetail: shortDetail, exercises: exercises, trained: trained, target: target,
            isToday: isToday, week: trained >= target ? localized("Week complete") : localized("\(trained) of \(target) this week"),
            streak: hasRun ? localized("\(streak.count) weeks") : "", longStreak: hasRun ? localized("\(streak.count) weeks in a row") : "")
    }
}
