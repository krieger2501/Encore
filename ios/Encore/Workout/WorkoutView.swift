import SwiftUI
import TrainingCore
import TrainingStore

/// The running workout. Everything is saved after each set, so closing the app loses nothing.
struct WorkoutView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    @State private var isLoggingCardio = false
    @State private var isShowingList = false
    @State private var isShowingWeek = false
    @State private var swapped: WorkoutLog.Exercise?

    var body: some View {
        Group {
            if let week = model.finishedWorkout?.week, isShowingWeek {
                FullWeekView(week: week) { dismiss() }
            } else if let finished = model.finishedWorkout, isLoggingCardio {
                CardioView(context: finished.summary.name, onClose: close).afterCelebration()
            } else if let finished = model.finishedWorkout {
                SummaryView(
                    summary: finished.summary, goals: finished.goals, duel: finished.duel,
                    // Without a plan nothing moved on, so today's training is still up.
                    upNext: finished.planDayID == nil ? model.nextTrainingDay : model.tomorrow,
                    freeWorkout: finished.planDayID == nil ? finished.log : nil,
                    onCardio: model.settings.showsCardio ? { isLoggingCardio = true } : nil, onClose: close)
            } else if let log = model.setup.activeWorkout, let exercise = current(in: log), let gym = model.gym(of: log) {
                VStack(spacing: 16) {
                    topBar(log, exercise)
                    if let definition = exercise.slot.exercise {
                        SetView(
                            session: SetSession(exercise, definition, in: gym, model: model), workout: log.workout,
                            group: log.group(of: exercise.id), next: log.nextOpen(after: exercise.id), rest: model.rest(in: log),
                            onSwap: { swapped = exercise }, onFinish: { model.finish(log) })
                        .id("\(exercise.id) \(exercise.slot.exerciseID) \(exercise.slot.machineID?.uuidString ?? "")")
                    }
                }
                .padding(.horizontal, Metrics.screenMargin)
                .padding(.vertical, 8)
                .trainingScreen()
                // Stay here after the last set. Without this the screen would jump to the next open exercise.
                .onAppear { model.focusID = exercise.id }
                .sheet(isPresented: $isShowingList) { list(log, exercise, gym) }
                .fullScreenCover(item: $swapped) {
                    SwapSheet(exercise: $0, gym: gym, onSwap: showSwapped)
                }
            } else if let log = model.setup.activeWorkout, let gym = model.gym(of: log) {
                FreeNext(log: log, gym: gym) { model.finish(log) }
                    .id(log.exercises.count)
            } else {
                Palette.ground.ignoresSafeArea().onAppear { if model.isLoaded { dismiss() } }
            }
        }
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
            model.finishedWorkout = nil
        }
    }

    /// A full week has a page of its own, after everything about the workout.
    private func close() {
        if model.finishedWorkout?.week == nil { dismiss() } else { isShowingWeek = true }
    }

    private func topBar(_ log: WorkoutLog, _ exercise: WorkoutLog.Exercise) -> some View {
        let number = (log.exercises.firstIndex { $0.id == exercise.id } ?? 0) + 1
        return HStack(spacing: 8) {
            Button { dismiss() } label: {
                Image(systemName: "chevron.down").textStyle(.section).frame(
                    width: Metrics.Height.touch, height: Metrics.Height.touch).contentShape(.rect)
            }
            .accessibilityLabel(Text("Back to Today"))
            Spacer(minLength: 0)
            Button { isShowingList = true } label: {
                HStack(spacing: 8) {
                    Text("\(number) of \(log.exercises.count)")
                    Image(systemName: "list.bullet").imageScale(.small)
                }
                .chip()
            }
            .accessibilityIdentifier("exercise-list")
            Button { swapped = exercise } label: { Text("Swap").chip() }.accessibilityIdentifier("swap")
        }
        .buttonStyle(.plain)
    }

    private func list(_ log: WorkoutLog, _ exercise: WorkoutLog.Exercise, _ gym: Gym) -> some View {
        ExerciseList(log: log, currentID: exercise.id, gym: gym) {
            if $0.id != exercise.id { model.endRest() }
            model.focusID = $0.id
        } onFinish: {
            model.finish(log)
        }
    }

    private func current(in log: WorkoutLog) -> WorkoutLog.Exercise? {
        if let exercise = log.exercises.first(where: { $0.id == model.focusID }) ?? log.exercises.first(where: { !$0.isDone }) { return exercise }
        // Without a plan the next exercise has to be chosen first.
        return log.isFree ? nil : log.exercises.last
    }

    /// Finished sets stay with the old exercise. The new one is then right behind it.
    private func showSwapped(_ old: WorkoutLog.Exercise) {
        guard !old.sets.isEmpty, let exercises = model.setup.activeWorkout?.exercises,
            let index = exercises.firstIndex(where: { $0.id == old.id }), index + 1 < exercises.count
        else { return }
        model.focusID = exercises[index + 1].id
    }
}
