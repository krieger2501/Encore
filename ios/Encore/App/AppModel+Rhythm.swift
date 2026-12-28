import CrewKit
import Foundation
import TrainingCore
import TrainingStore

/// What somebody wants to train today instead of the day that is up.
struct DayChoice: Codable, Equatable {
    let dayID: UUID
    /// The day that was up comes afterwards. Otherwise it is skipped.
    var keepsDue = true
    var madeAt = Date.now
}

/// One calendar day in the strip on Heute.
struct StripDay: Identifiable {
    enum State {
        case done, today, doneToday, open, rest, missed, off
    }

    let date: Date
    /// Empty for days without a name, for example during time off.
    var name = ""
    let state: State

    var id: Date { date }
}

// What is up today, and what comes after it.
extension AppModel {
    /// A choice is only good for the day it was made on.
    var choice: DayChoice? {
        guard let dayChoice, Calendar.current.isDateInToday(dayChoice.madeAt), setup.days.contains(where: { $0.id == dayChoice.dayID })
        else { return nil }
        return dayChoice
    }

    /// Today's day, rest days included. `nil` without a plan.
    var currentDay: TrainingSetup.Day? { choice.flatMap { choice in setup.days.first { $0.id == choice.dayID } } ?? dueDay }

    /// What the plan says for today, whatever the user chose.
    var dueDay: TrainingSetup.Day? {
        guard !setup.days.isEmpty else { return nil }
        if setup.hasFixedDays { return weekPlan().due.map { setup.days[$0] } ?? Self.freeDay }
        return rhythm.today.map { setup.days[$0] }
    }

    /// The training day that is up, today or after a rest.
    var dueTrainingDay: TrainingSetup.Day? {
        (setup.hasFixedDays ? weekPlan().due : rhythm.due).map { setup.days[$0] }
    }

    /// With fixed weekdays: what was missed this week and not caught up yet.
    var missedDays: [TrainingSetup.Day] {
        setup.hasFixedDays ? weekPlan().missed.map { setup.days[$0] } : []
    }

    var hasTrainedToday: Bool {
        setup.recentWorkouts.first.map { Self.days(since: $0.startedAt) == 0 } == true
    }

    /// Today's workout is done and the user does not want another one.
    var isDoneForToday: Bool { choice == nil && setup.activeWorkout == nil && hasTrainedToday }

    var tomorrow: TrainingSetup.Day? { coming(1).first ?? nil }

    /// The next day with exercises, today included.
    var nextTrainingDay: TrainingSetup.Day? {
        if !isDoneForToday, let currentDay, !currentDay.slots.isEmpty { return currentDay }
        return coming(14).compactMap(\.self).first { !$0.slots.isEmpty }
    }

    /// When a day of the plan was trained last.
    func lastTrained(_ day: TrainingSetup.Day) -> Date? {
        setup.recentWorkouts.first { $0.planDayID == day.id }?.startedAt
    }

    /// The days after today. `nil` during time off.
    /// - Parameter choice: What is trained today. Without one it is the day that is up.
    func coming(_ count: Int, after choice: DayChoice? = nil) -> [TrainingSetup.Day?] {
        guard !setup.days.isEmpty else { return [] }
        let choice = choice ?? self.choice
        let dates = (1...max(1, count)).map { Self.date($0) }
        if setup.hasFixedDays {
            let plan = weekPlan(with: choice)
            return dates.map { date in
                if timeOff?.contains(date) == true { return nil }
                let weekday = Self.weekday(of: date)
                // Next week starts with a clean slate.
                let isOpen = weekday > plan.today && Self.days(until: date) < 7 ? plan.status[weekday] == .open : true
                return isOpen ? setup.day(on: weekday) ?? Self.freeDay : Self.freeDay
            }
        }
        var rhythm = rhythm
        if let timeOff {
            // Afterwards it goes on where it stopped.
            var days: [Int] = []
            if let due = rhythm.due {
                rhythm.train(due)
                days = [due] + rhythm.coming(count, hasTrained: true)
            }
            var next = days.makeIterator()
            return dates.map { timeOff.contains($0) ? nil : next.next().map { setup.days[$0] } }
        }
        let chosen = choice.flatMap { choice in setup.days.firstIndex { $0.id == choice.dayID } }
        if let choice, let chosen { rhythm.train(chosen, keepsDue: choice.keepsDue) }
        return rhythm.coming(count, hasTrained: chosen != nil || hasTrainedToday).map { setup.days[$0] }
    }

    /// Yesterday, today and the next five days.
    func strip() -> [StripDay] {
        [yesterday, todayInStrip] + comingInStrip(5)
    }

    /// The next days if today becomes something else.
    func strip(with choice: DayChoice) -> [StripDay] {
        let name = setup.days.first { $0.id == choice.dayID }?.day.displayName ?? ""
        return [StripDay(date: Self.date(0), name: name, state: .today)] + comingInStrip(6, after: choice)
    }

    private func comingInStrip(_ count: Int, after choice: DayChoice? = nil) -> [StripDay] {
        coming(count, after: choice).enumerated().map { index, day in
            StripDay(
                date: Self.date(index + 1), name: day.map(Self.label) ?? "",
                state: day.map { $0.day.isRest ? .rest : .open } ?? .off)
        }
    }

    private var todayInStrip: StripDay {
        let date = Self.date(0)
        if isDoneForToday, let workout = setup.recentWorkouts.first { return StripDay(date: date, name: workout.name, state: .doneToday) }
        if timeOff != nil { return StripDay(date: date, state: .off) }
        return StripDay(date: date, name: currentDay.map(Self.label) ?? "", state: .today)
    }

    private var yesterday: StripDay {
        let date = Self.date(-1)
        if let workout = setup.recentWorkouts.first(where: { Self.days(since: $0.startedAt) == 1 }) {
            return StripDay(date: date, name: workout.name, state: .done)
        }
        // Before the first workout there is nothing to tell.
        let hasStarted = setup.recentWorkouts.contains { Self.days(since: $0.startedAt) > 1 }
        if !hasStarted || setup.timeOffs.contains(where: { $0.contains(date) }) { return StripDay(date: date, state: .off) }
        if setup.hasFixedDays, Self.weekday(of: .now) > 0 {
            let weekday = Self.weekday(of: date)
            if weekPlan().status[weekday] == .missed, let day = setup.day(on: weekday) {
                return StripDay(date: date, name: day.day.displayName, state: .missed)
            }
        }
        return StripDay(date: date, name: Self.label(Self.freeDay), state: .rest)
    }

    private static func label(_ day: TrainingSetup.Day) -> String {
        day.day.isRest ? localized("Rest") : day.day.displayName
    }

    // MARK: - The two ways to plan

    private var rhythm: Rhythm {
        Rhythm(
            isRest: setup.days.map(\.day.isRest),
            trained: setup.recentWorkouts.reversed().compactMap { workout in
                setup.days.firstIndex { $0.id == workout.planDayID }.map {
                    .init(day: $0, daysAgo: Self.days(since: workout.startedAt), keepsDue: workout.keepsDue)
                }
            })
    }

    private func weekPlan(with choice: DayChoice? = nil) -> WeekPlan {
        let today = Self.weekday(of: .now)
        func index(of id: UUID?) -> Int? { setup.days.firstIndex { $0.id == id } }
        var trained = setup.recentWorkouts.reversed().compactMap { workout -> (weekday: Int, day: Int)? in
            guard Self.days(since: workout.startedAt) <= today, let day = index(of: workout.planDayID) else { return nil }
            return (Self.weekday(of: workout.startedAt), day)
        }
        if let day = index(of: choice?.dayID) { trained.append((today, day)) }
        let excused = (0..<today).filter { weekday in
            let date = Self.date(weekday - today)
            return date < fixedDaysSince ?? .distantPast || setup.timeOffs.contains { $0.contains(date) }
        }
        return WeekPlan(
            days: (0..<7).map { weekday in setup.days.firstIndex { $0.day.isOn(weekday: weekday) } }, today: today, trained: trained,
            excused: Set(excused))
    }

    func useFixedDays(_ isOn: Bool) {
        fixedDaysSince = isOn ? Calendar.current.startOfDay(for: .now) : nil
        dayChoice = nil
        save { try $0.useFixedDays(isOn) }
    }

    /// A weekday without training. It is not part of the plan, only of the week.
    static let freeDay = TrainingSetup.Day(day: PlanDay(id: UUID(uuid: UUID_NULL), name: "", isRest: true), slots: [])

    // MARK: - Calendar

    /// Noon, so the change of the clocks moves nothing.
    private static func date(_ offset: Int) -> Date {
        let calendar = Calendar.current
        let noon = calendar.date(bySettingHour: 12, minute: 0, second: 0, of: .now) ?? .now
        return calendar.date(byAdding: .day, value: offset, to: noon) ?? noon
    }

    /// 0 is Monday, whatever the region says.
    static func weekday(of date: Date) -> Int { (Calendar.current.component(.weekday, from: date) + 5) % 7 }

    private static func days(until date: Date) -> Int {
        Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: .now), to: Calendar.current.startOfDay(for: date)).day ?? 0
    }
}

// MARK: - Time off

extension AppModel {
    /// The time off that is running right now.
    var timeOff: TimeOff? { setup.timeOffs.first { $0.contains(.now) } }

    /// Days of time off in a stretch of time, so goals can wait for them.
    func daysOff(from start: Date, to end: Date = .now) -> Int {
        setup.timeOffs.reduce(0) { $0 + $1.days(from: start, to: end) }
    }

    func startTimeOff(until date: Date?) {
        dayChoice = nil
        save { try $0.start(TimeOff(until: date.map(Calendar.current.startOfDay))) }
        crewChanged()
    }

    func endTimeOff() {
        save { try $0.endTimeOff() }
        crewChanged()
    }

    /// After a week or more without training the first workout is a short one.
    var isLightStart: Bool {
        guard timeOff == nil, let last = setup.timeOffs.first, let end = last.end, let workout = setup.lastWorkout else { return false }
        return workout.startedAt < end && last.days(from: last.startedAt, to: end) >= 7
    }

    func setsToday(of slot: PlanSlot) -> Int { isLightStart || lightSlotIDs.contains(slot.id) ? 1 : slot.sets }

    private func crewChanged() {
        Task { await crew.sync() }
    }
}
