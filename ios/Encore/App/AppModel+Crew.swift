import CrewKit
import Foundation
import TrainingCore
import TrainingStore

extension AppModel {
    /// A tapped invitation, or a file with a plan.
    func open(_ url: URL) {
        guard let code = InvitationLink.code(in: url) else { return openPlan(at: url) }
        guard crew.isAvailable else { return }
        // Whoever taps an invitation wants crews. A running workout just waits, and the setup comes first.
        settings.showsCrew = true
        (isTraining, tab) = (false, .crew)
        crew.invitedCode = code
    }

    /// A tapped notice.
    func openCrew(_ id: UUID) {
        guard crew.isAvailable, settings.showsCrew, crew.crews.contains(where: { $0.id == id }) else { return }
        crew.pickedID = id
        (isTraining, tab) = (false, .crew)
    }

    /// This and the last week, this and the last month, and everything reached so far. Only sums, see `docs/crew.md`.
    func crewNumbers() -> (progress: CrewProgress, news: [CrewNews]) {
        let calendar = Calendar.crew
        let weeks = [0, -7].compactMap { offset -> CrewProgress.Week? in
            guard let start = calendar.date(byAdding: .day, value: offset, to: calendar.monday(of: .now)),
                let end = calendar.date(byAdding: .day, value: 7, to: start)
            else { return nil }
            let logs = read { try $0.finishedWorkouts(since: start, until: end) } ?? []
            let cardio = (read { try $0.cardio(since: start) } ?? []).filter { $0.endedAt < end }
            var days = TrainingDays()
            for date in logs.map(\.workout.startedAt) + cardio.map(\.endedAt) {
                let day = calendar.dateComponents([.day], from: start, to: calendar.startOfDay(for: date)).day ?? 0
                if (0..<7).contains(day) { days.insert(.day(day)) }
            }
            let plates = duelPlates(of: logs)
            // Only that there is a break, not why or until when.
            let isAway = offset == 0 && timeOff != nil
            return CrewProgress.Week(starting: start, plates: plates, days: days, isAway: isAway)
        }
        let months = [0, -1].compactMap { offset -> CrewProgress.Month? in
            guard let start = calendar.date(byAdding: .month, value: offset, to: calendar.firstOfMonth(of: .now)),
                let end = calendar.date(byAdding: .month, value: 1, to: start)
            else { return nil }
            let sets = read { try $0.loggedSets(since: start, until: end) } ?? []
            let kilograms = sets.reduce(0) { $0 + moved($1.exerciseID, $1.load, $1.reps) }
            return CrewProgress.Month(starting: start, kilograms: Int(kilograms))
        }
        let medals = Medals.earned(medalValues()).compactMap(CrewNews.medal)
        // Imported and own exercises can have any name, so they stay here.
        let goals = (read { try $0.goals() } ?? [])
            .filter { $0.reachedAt != nil && ExerciseCatalog.isBuiltIn($0.exerciseID) }
            .map { CrewNews.goal(id: $0.id, exerciseID: $0.exerciseID) }
        return (CrewProgress(weeks: weeks, months: months), medals + goals)
    }

    /// Plates of this week so far. Without a crew nobody has to count them.
    func duelPlates() -> Int {
        guard crew.current != nil else { return 0 }
        return duelPlates(of: read { try $0.finishedWorkouts(since: Calendar.crew.monday(of: .now), until: .distantFuture) } ?? [])
    }

    private func duelPlates(of logs: [WorkoutLog]) -> Int {
        CrewScore.plates(wins: logs.map { wins(in: $0, withFirstTimes: true) }, planned: plannedPerWeek)
    }

    /// How far each kind of plate is.
    func medalValues() -> [Medal.Kind: Int] {
        let sets = read { try $0.loggedSets() } ?? []
        func week(of date: Date) -> Int {
            let start = Calendar.current.dateInterval(of: .weekOfYear, for: date)?.start ?? date
            return Int((start.timeIntervalSinceReferenceDate / (7 * 86_400)).rounded())
        }
        let weeks = Set(sets.map { week(of: $0.date) })
        let paused = setup.timeOffs.reduce(into: Set<Int>()) { paused, timeOff in
            paused.formUnion(week(of: timeOff.startedAt)...week(of: max(timeOff.startedAt, min(timeOff.end ?? .now, .now))))
        }
        let kilograms = sets.reduce(0) { $0 + moved($1.exerciseID, $1.load, $1.reps) }
        var values: [Medal.Kind: Int] = [
            .workouts: Set(sets.map(\.workoutID)).count, .weeksInARow: Medals.longestStreak(weeks: weeks, paused: paused),
            .tonnes: Int(kilograms / 1000),
        ]
        for kind in Medal.Kind.allCases where !kind.exerciseIDs.isEmpty {
            let own = sets.filter { kind.exerciseIDs.contains($0.exerciseID) }
            values[kind] = kind == .pullUps
                ? own.filter { $0.load >= .zero }.map(\.reps).max() : own.map { Int($0.load.kilograms) }.max()
        }
        return values
    }

    /// A gym as the crew gets it: machines and weights, without photos, seat positions and notes.
    func shared(_ gym: Gym) -> SharedGym {
        let machines = setup.machines(in: gym.id).filter { ExerciseCatalog.isBuiltIn($0.exerciseID) }
        return SharedGym(
            name: String(gym.name.prefix(40)), equipment: gym.equipment,
            machines: machines.prefix(200).map { machine in
                var shared = SharedGym.Machine(
                    exerciseID: machine.exerciseID, name: String(machine.name.prefix(60)), lightest: machine.lightest,
                    heaviest: machine.heaviest, step: machine.step, addOn: machine.addOn)
                shared.loads = machine.loads
                if machine.unit != .kilograms { shared.unit = machine.unit }
                if machine.usesPlates { (shared.sides, shared.emptyWeight) = (machine.sides, machine.emptyWeight) }
                return shared
            })
    }

    /// Makes a shared gym one's own. Later changes on either side stay there.
    func adopt(_ shared: SharedGym) -> Bool {
        // Somebody has looked at it already.
        let gym = Gym(name: shared.name, equipment: shared.equipment, checkedAt: .now)
        // A newer version of the app may know exercises that this one does not.
        let machines = shared.machines.filter { ExerciseCatalog.isBuiltIn($0.exerciseID) }.map { shared in
            var machine = Machine(
                gymID: gym.id, exerciseID: shared.exerciseID, name: shared.name, lightest: shared.lightest, heaviest: shared.heaviest,
                step: shared.step, addOn: shared.addOn, checkedAt: .now, usesPlates: shared.usesPlates)
            (machine.loads, machine.unit) = (shared.loads, shared.unit ?? .kilograms)
            (machine.sides, machine.emptyWeight) = (shared.sides ?? 2, shared.emptyWeight ?? .zero)
            return machine
        }
        return save { try $0.setUp(plan: nil, gym: gym, machines: machines) }
    }
}
