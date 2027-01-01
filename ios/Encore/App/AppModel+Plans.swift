import Foundation
import TrainingCore
import TrainingStore

// Several plans, one of them active.
extension AppModel {
    enum PlanStart: Hashable {
        case afterRound, now
    }

    var hasPlan: Bool { setup.plan?.hasExercises == true }

    /// Adds a plan. The first one is trained right away, every other one opens and waits.
    func take(_ add: (TrainingStore) throws -> TrainingPlan.ID) -> Bool {
        var id: TrainingPlan.ID?
        guard save({ id = try add($0) }), let id else { return false }
        if setup.plan?.id == id {
            planReplaced()
        } else {
            (tab, planPath) = (.plan, [id])
        }
        return true
    }

    func change(to plan: TrainingSetup.Plan, _ start: PlanStart) {
        switch start {
        case .afterRound: save { try $0.planChange(to: plan.id) }
        case .now: if save({ try $0.activatePlan(plan.id) }) { planReplaced() }
        }
        planPath = []
    }

    /// The day may have changed since the last look.
    func changePlanIfDue() {
        // Saving looks for a change that is due.
        if setup.nextPlan != nil { save { _ in } }
    }

    /// Trainings that are still to come in the round, or in this week with fixed days.
    var daysLeft: [TrainingSetup.Day] {
        guard setup.hasFixedDays else { return setup.rhythm().left.map { setup.days[$0] } }
        let week = weekPlan()
        return week.status.indices.filter { week.status[$0] == .open }.compactMap { week.days[$0] }.map { setup.days[$0] }
    }

    /// Whether nothing of the round was trained yet, so that another plan leaves nothing out.
    var isRoundFresh: Bool {
        setup.hasFixedDays
            ? !weekPlan().status.contains { $0 == .done || $0 == .missed } : daysLeft.count == setup.days.count { !$0.day.isRest }
    }
}

// What the plan page says about a plan.
extension TrainingSetup.Plan {
    var displayName: String { title ?? localized("My plan") }

    /// "Two days on, one off" if the rhythm is even, otherwise the number of training days.
    var summary: String {
        let isRest = days.map(\.day.isRest)
        guard !isRest.isEmpty else { return localized("No plan yet") }
        let training = isRest.count { !$0 }
        if hasFixedDays { return localized("\(perWeek) days a week") }
        // Every group of training days has to end with exactly one rest day.
        let groups = isRest.split(separator: true, omittingEmptySubsequences: false).dropLast().map(\.count)
        guard isRest.last == true, let size = groups.first, size > 0, groups.allSatisfy({ $0 == size }) else {
            return localized("\(training) training days")
        }
        switch size {
        case 1: return localized("One day on, one off")
        case 2: return localized("Two days on, one off")
        case 3: return localized("Three days on, one off")
        default: return localized("\(training) training days")
        }
    }
}
