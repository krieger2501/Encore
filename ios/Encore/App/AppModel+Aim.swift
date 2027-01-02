import Foundation
import TrainingCore
import TrainingStore

/// What another app wrote into Apple Health about eating.
struct Eaten: Equatable {
    /// Average per day, only days with entries.
    let kilocalories: Int
    /// "Yazio"
    let source: String
}

/// What came out of a goal, or how it is going.
struct AimResult {
    /// Between the averages at the start and now.
    var weightChange: Weight?
    var held = 0
    var exercises = 0
    var waistChange: Int?
}

// The goal for the body. It proposes and explains, but it never changes anything by itself.
extension AppModel {
    /// Off means off: without the module there is no goal either.
    var aim: Aim? { settings.showsBody ? setup.aim : nil }
    /// Without a goal, training goes on as if holding was the plan.
    var phase: Phase { aim?.phase ?? .hold }

    /// Full weeks and the running one. Time off does not count.
    func week(of aim: Aim) -> Int { max(0, Self.days(since: aim.startedAt) - daysOff(from: aim.startedAt)) / 7 + 1 }

    var isReviewDue: Bool { aim.map { week(of: $0) > $0.weeks } ?? false }

    /// Encore has something to say about the goal. A dot leads there from every tab.
    var hasAimHint: Bool { timeOff == nil && (suggestion != nil || isReviewDue) }

    func reviewDate(of aim: Aim) -> Date {
        let daysOff = daysOff(from: aim.startedAt, to: timeOff?.end ?? .now)
        return Calendar.current.date(byAdding: .day, value: 7 * aim.weeks + daysOff, to: aim.startedAt) ?? aim.startedAt
    }

    /// Whether the same again counted as a win on this day.
    func countsHeld(on date: Date) -> Bool {
        guard settings.showsBody else { return false }
        return setup.aims.contains { $0.phase.countsHeldAsWin && $0.startedAt <= date && date <= $0.endedAt ?? .distantFuture }
    }

    func startAim(_ phase: Phase?, weeks: Int = Phase.usualWeeks) {
        guard save({ try $0.start(phase.map { Aim(phase: $0, weeks: weeks) }) }) else { return }
        UserDefaults.standard.removeObject(forKey: Self.snoozeKey)
        if phase != nil { settings.showsBody = true }
        refreshSuggestion()
    }

    // MARK: - How it is going

    var weightTrend: BodyWeightTrend {
        BodyWeightTrend((read { try $0.bodyWeights() } ?? []).map { .init(daysAgo: Self.days(since: $0.measuredAt), weight: $0.weight) })
    }

    /// How the weight fits the goal, judged only by the time since it started.
    func verdict(_ trend: BodyWeightTrend, for aim: Aim) -> BodyWeightTrend.Verdict {
        trend.since(daysAgo: Self.days(since: aim.startedAt)).verdict(for: aim.phase)
    }

    func result(of aim: Aim) -> AimResult {
        let start = Self.days(since: aim.startedAt)
        let trend = weightTrend
        var result = AimResult()
        // The first week is needed for an average, and before that there is nothing to compare.
        if start >= 7, let now = trend.average(), let before = trend.average(daysAgo: start) ?? trend.average(daysAgo: start - 6) {
            result.weightChange = now - before
        }
        let results = (read { try $0.trainedExerciseIDs() } ?? []).compactMap { id -> Bool? in
            let sessions = read { try $0.sessions(of: id) } ?? []
            return ExerciseTrend.isHeld(
                index: strengthIndex(of: id, in: sessions), daysAgo: sessions.map { Self.days(since: $0.date) }, since: start)
        }
        (result.held, result.exercises) = (results.count(where: \.self), results.count)
        let waists = read { try $0.waists() } ?? []
        let day = Calendar.current.startOfDay(for: aim.startedAt)
        if let last = waists.last, last.measuredAt >= day,
            let first = waists.last(where: { $0.measuredAt < day }) ?? waists.first, first.id != last.id {
            result.waistChange = last.millimeters - first.millimeters
        }
        return result
    }

    private var weekStart: Date {
        Calendar.current.dateInterval(of: .weekOfYear, for: .now)?.start ?? Calendar.current.startOfDay(for: .now)
    }

    var cardioThisWeek: Int { (read { try $0.cardio(since: weekStart) } ?? []).count }

    // MARK: - Protein

    var proteinPortions: Int { Protein.portions(for: bodyWeight) }
    var proteinToday: Int { (read { try $0.protein(since: .now) } ?? [:])[ProteinDay.key(for: .now)] ?? 0 }

    /// Days of this week with every portion, and how many days there were so far.
    var proteinDays: (full: Int, total: Int) {
        let days = (read { try $0.protein(since: weekStart) } ?? [:]).values.count { $0 >= proteinPortions }
        return (days, Self.days(since: weekStart) + 1)
    }

    // MARK: - Suggestions

    private static let snoozeKey = "aimSnoozes"

    /// Looks at the whole history, so screens ask for it only when something changed.
    func refreshSuggestion() {
        guard let aim, settings.showsSuggestions, timeOff == nil else { return suggestion = nil }
        let strength = strengthHeld()
        let found = AimAdvisor.suggestion(
            for: aim.phase, days: Self.days(since: aim.startedAt), verdict: verdict(weightTrend, for: aim),
            held: strength.held, exercises: strength.total, cardio: settings.showsCardio ? aim.cardioPerWeek : nil, planned: plannedVolumePerWeek)
        let until = found.flatMap { UserDefaults.standard.dictionary(forKey: Self.snoozeKey)?[$0.id] as? Date }
        suggestion = until.map { $0 > .now } == true ? nil : found
    }

    /// Makes the change that was proposed.
    func accept(_ suggestion: AimSuggestion) {
        var aim = aim
        switch suggestion {
        case .slower(let cardio?), .moreCardio(let cardio):
            aim?.cardioPerWeek = cardio
            if let aim { save { try $0.update(aim) } }
        case .protectStrength:
            return startAim(.hold, weeks: 4)
        case .oneMoreSet(let muscle):
            if var slot = slot(for: muscle) {
                slot.sets += 1
                save { try $0.update(slot) }
            }
        case .slower(nil), .eatMore:
            break
        }
        // A change needs time before it shows.
        snooze(suggestion, days: 21)
    }

    func snooze(_ suggestion: AimSuggestion, days: Int = 14) {
        var snoozes = UserDefaults.standard.dictionary(forKey: Self.snoozeKey) ?? [:]
        snoozes[suggestion.id] = Date.now.addingTimeInterval(TimeInterval(days * 86_400))
        UserDefaults.standard.set(snoozes, forKey: Self.snoozeKey)
        refreshSuggestion()
    }

    /// Where another set for this muscle fits best: the exercise for it with the fewest sets.
    func slot(for muscle: Muscle) -> PlanSlot? {
        setup.days.flatMap(\.slots).filter { $0.exercise?.direct.contains(muscle) == true }.min { $0.sets < $1.sets }
    }

    // MARK: - Food from other apps

    func readEaten() async {
        eaten = settings.usesHealth && settings.tracksEnergy ? await Health.eaten() : nil
    }
}
