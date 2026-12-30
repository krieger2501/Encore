import Foundation
import TrainingCore
import TrainingStore

/// Something that would fit into a workout without a plan.
struct FreeSuggestion: Identifiable {
    let exercise: ExerciseDefinition
    /// "Legs, last time 6 days ago"
    let detail: String
    /// "120 kg", empty the first time
    let load: String

    var id: String { exercise.id }
}

// A workout without a plan: one exercise after the other.
extension AppModel {
    /// The first exercise starts the workout, all others join it.
    func train(_ exercise: ExerciseDefinition, in gym: Gym) {
        let running = setup.activeWorkout
        var slot: WorkoutSlot?
        // The plan knows how somebody does this exercise.
        let planned = setup.days.flatMap(\.slots).first { $0.exerciseID == exercise.id }
        let isSaved = save { store in
            let workout = try running?.workout ?? store.startFreeWorkout(named: localized("Free workout"), in: gym)
            slot = try store.add(
                exercise.id, machineID: setup.machines(for: exercise.id, in: gym.id).first?.id, sets: planned?.sets ?? 2,
                reps: planned.map { $0.minReps...$0.maxReps } ?? RepLevel.usual(for: exercise).range, to: workout, after: running?.exercises.last?.slot)
        }
        guard isSaved, let slot else { return }
        if running == nil {
            (draft, restChange, warmUpRest, firstEfforts, warmedUp) = (nil, nil, nil, [:], [])
            learnPlace(of: gym)
            watch?.openOnWatch(isCardio: false)
        }
        focusID = slot.id
    }

    /// What still has work to do this week, and what somebody does anyway. Only what this gym has.
    func freeSuggestions(in gym: Gym) -> (open: [FreeSuggestion], often: [FreeSuggestion]) {
        let calendar = Calendar.current
        let monday = calendar.dateInterval(of: .weekOfYear, for: .now)?.start ?? .now
        let today = setup.activeWorkout?.exercises ?? []
        let done = (read { try $0.finishedWorkouts(since: monday) } ?? []).flatMap(\.exercises) + today
        let work = WeekBalance.work(
            done: MuscleVolume.sets(done.flatMap(\.sets).compactMap { set in ExerciseCatalog.definition(id: set.exerciseID).map { ($0, 1) } }),
            planned: plannedVolumePerWeek)

        var sessions: [String: [ExerciseSession]] = [:]
        for id in read({ try $0.trainedExerciseIDs() }) ?? [] { sessions[id] = read { try $0.sessions(of: id) } }
        func recent(_ id: String) -> Int { sessions[id]?.count { Self.days(since: $0.date) <= 60 } ?? 0 }
        let known = Set(sessions.keys).union(setup.days.flatMap(\.slots).map(\.exerciseID)).subtracting(today.map(\.slot.exerciseID))
        let candidates = known.compactMap { ExerciseCatalog.definition(id: $0) }
            .filter { !$0.needsMachine || !setup.machines(for: $0.id, in: gym.id).isEmpty }
            .sorted { (recent($0.id), $1.id) > (recent($1.id), $0.id) }

        func suggestion(_ exercise: ExerciseDefinition, _ detail: String) -> FreeSuggestion {
            let machine = setup.machines(for: exercise.id, in: gym.id).first
            let session = nextSession(of: exercise, on: machine, in: gym, sets: 2, reps: RepLevel.usual(for: exercise).range)
            let unit = Loading(exercise: exercise, machine: machine, equipment: gym.equipment).unit
            let hasLoad = session.reason != .firstTime && session.load != .zero
            return FreeSuggestion(exercise: exercise, detail: detail, load: hasLoad ? exercise.label(for: session.load, in: unit) : "")
        }

        // One exercise per muscle, the untouched ones first.
        var open: [FreeSuggestion] = []
        var covered: Set<Muscle> = []
        for state in [MuscleWork.open, .started] {
            for exercise in candidates where open.count < (today.isEmpty ? 2 : 3) {
                let muscles = exercise.direct.filter { work[$0] == state && WeekBalance.isWorthNaming($0) }
                guard !muscles.isEmpty, covered.isDisjoint(with: exercise.direct) else { continue }
                covered.formUnion(exercise.direct)
                let muscle = Muscle.allCases.first(where: muscles.contains)?.name ?? exercise.region.name
                open.append(suggestion(exercise, today.isEmpty ? lastTime(exercise, sessions) : localized("\(muscle), still open")))
            }
        }
        let often = candidates.filter { exercise in recent(exercise.id) > 0 && !open.contains { $0.id == exercise.id } }
            .prefix(today.isEmpty ? 3 : 1)
            .map { suggestion($0, today.isEmpty ? lastTime($0, sessions) : localized("You do it often")) }
        return (open, Array(often))
    }

    /// "Legs, last time 6 days ago"
    private func lastTime(_ exercise: ExerciseDefinition, _ sessions: [String: [ExerciseSession]]) -> String {
        guard let date = sessions[exercise.id]?.last?.date else { return exercise.region.name }
        let days = Self.days(since: date)
        let ago = days == 0 ? localized("today") : days == 1 ? localized("yesterday") : localized("\(days) days ago")
        return localized("\(exercise.region.name), last time \(ago)")
    }
}
