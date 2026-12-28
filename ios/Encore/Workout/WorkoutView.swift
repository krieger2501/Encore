import SwiftUI
import TrainingCore
import TrainingStore

/// The running workout. Everything is saved after each set, so closing the app loses nothing.
struct WorkoutView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    @State private var summary: WorkoutSummary?
    @State private var reachedGoals: [Goal] = []
    @State private var planDayID: UUID?
    @State private var isLoggingCardio = false
    @State private var isShowingList = false
    @State private var swapped: WorkoutLog.Exercise?

    var body: some View {
        Group {
            if let summary, isLoggingCardio {
                CardioView(context: summary.name) { dismiss() }
            } else if let summary {
                SummaryView(
                    summary: summary, goals: reachedGoals, upNext: model.tomorrow,
                    planDayID: planDayID, onCardio: model.showsCardio ? { isLoggingCardio = true } : nil, onClose: { dismiss() })
                    .preferredColorScheme(.light)
            } else if !model.showsSuggestions, let log = model.setup.activeWorkout, let exercise = current(in: log),
                let gym = model.gym(of: log) {
                LogbookView(
                    log: log, current: exercise, gym: gym, onSwap: { swapped = exercise }, onList: { isShowingList = true },
                    onLeave: { dismiss() }, onFinish: { finish(log) }
                )
                .preferredColorScheme(.light)
                .onAppear { model.focusID = exercise.id }
                .sheet(isPresented: $isShowingList) { list(log, exercise, gym) }
                .fullScreenCover(item: $swapped) {
                    SwapSheet(exercise: $0, gym: gym, planDayID: log.workout.planDayID, onSwap: showSwapped)
                }
            } else if let log = model.setup.activeWorkout, let exercise = current(in: log), let gym = model.gym(of: log) {
                VStack(spacing: 16) {
                    topBar(log, exercise)
                    SetView(
                        exercise: exercise, partners: log.group(of: exercise.id).filter { $0.id != exercise.id },
                        gym: gym, next: log.nextOpen(after: exercise.id), rest: model.rest(in: log), onSwap: { swapped = exercise },
                        onFinish: { finish(log) }
                    )
                    .id("\(exercise.id) \(exercise.slot.exerciseID) \(exercise.slot.machineID?.uuidString ?? "")")
                }
                .padding(.horizontal, Metrics.screenMargin)
                .padding(.vertical, 8)
                .trainingScreen()
                // Stay here after the last set. Without this the screen would jump to the next open exercise.
                .onAppear { model.focusID = exercise.id }
                .sheet(isPresented: $isShowingList) { list(log, exercise, gym) }
                .fullScreenCover(item: $swapped) {
                    SwapSheet(exercise: $0, gym: gym, planDayID: log.workout.planDayID, onSwap: showSwapped)
                }
            } else {
                Palette.ink.ignoresSafeArea().onAppear { if model.isLoaded { dismiss() } }
            }
        }
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
    }

    private func topBar(_ log: WorkoutLog, _ exercise: WorkoutLog.Exercise) -> some View {
        let number = (log.exercises.firstIndex { $0.id == exercise.id } ?? 0) + 1
        return HStack(spacing: 8) {
            Button { dismiss() } label: {
                Image(systemName: "chevron.down").textStyle(.section).frame(
                    width: Metrics.Height.touch, height: Metrics.Height.touch)
            }
            .accessibilityLabel(Text("Back to Today"))
            Spacer(minLength: 0)
            Button { isShowingList = true } label: {
                HStack(spacing: 8) {
                    Text("\(number) of \(log.exercises.count)")
                    Image(systemName: "list.bullet").imageScale(.small)
                }
                .darkChip()
            }
            .accessibilityIdentifier("exercise-list")
            Button { swapped = exercise } label: { Text("Taken?").darkChip() }
        }
        .buttonStyle(.plain)
    }

    private func list(_ log: WorkoutLog, _ exercise: WorkoutLog.Exercise, _ gym: Gym) -> some View {
        ExerciseList(log: log, currentID: exercise.id, gym: gym) {
            if $0.id != exercise.id { model.endRest() }
            model.focusID = $0.id
        } onFinish: {
            finish(log)
        }
        .preferredColorScheme(.light)
    }

    private func current(in log: WorkoutLog) -> WorkoutLog.Exercise? {
        log.exercises.first { $0.id == model.focusID } ?? log.exercises.first { !$0.isDone } ?? log.exercises.last
    }

    /// Finished sets stay with the old exercise. The new one is then right behind it.
    private func showSwapped(_ old: WorkoutLog.Exercise) {
        guard !old.sets.isEmpty, let exercises = model.setup.activeWorkout?.exercises,
            let index = exercises.firstIndex(where: { $0.id == old.id }), index + 1 < exercises.count
        else { return }
        model.focusID = exercises[index + 1].id
    }

    private func finish(_ log: WorkoutLog) {
        let machines = model.setup.machines
        func machine(of exercise: WorkoutLog.Exercise) -> Machine? {
            machines.first { $0.id == exercise.sets.first?.machineID }
        }
        // Read before saving: afterwards today is part of the history.
        var before: [WorkoutLog.Exercise.ID: SessionMark] = [:]
        for exercise in log.exercises {
            guard let id = exercise.sets.first?.exerciseID else { continue }
            before[exercise.id] = model.history(of: id, on: machine(of: exercise)).first.flatMap { SessionMark($0.sets) }
        }
        let gym = model.gym(of: log)
        guard model.save({ reachedGoals = try $0.finish(log.workout) }) else { return }
        model.dayChoice = nil
        planDayID = log.workout.planDayID
        if log.lastSet != nil { model.finished(log.workout) }
        let change = model.phase.countsHeldAsWin ? model.aim.flatMap { model.result(of: $0).weightChange } : nil
        let lighterBy = change.flatMap { $0.grams <= -500 ? Weight(grams: -$0.grams) : nil }
        let summary = WorkoutSummary(
            log: log, minutes: max(1, Int(Date.now.timeIntervalSince(log.workout.startedAt) / 60)),
            bodyWeight: model.bodyWeight, history: before, countsHeld: model.phase.countsHeldAsWin, lighterBy: lighterBy
        ) { exercise in
            guard let gym, let definition = exercise.slot.exercise else { return nil }
            return model.nextSession(
                of: definition, on: machine(of: exercise), in: gym, sets: exercise.slot.sets,
                reps: exercise.slot.minReps...exercise.slot.maxReps)
        }
        if summary.isEmpty { dismiss() } else { self.summary = summary }
    }
}
