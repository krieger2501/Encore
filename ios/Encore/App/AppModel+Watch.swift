import Foundation
import OSLog
import TrainingCore
import TrainingStore

private let trace = Logger(subsystem: "com.krieger2501.encore", category: "Watch")

extension AppModel {
    /// Loads to each side of the suggestion. More would only be a long way with the crown.
    private static let choices = 20

    func perform(_ action: WatchAction) async -> WatchState {
        loadIfNeeded()
        // The same tap can arrive twice, so each one checks whether it still fits.
        switch action {
        case .refresh: break
        case .startWorkout:
            if setup.activeWorkout == nil, let day = currentDay, let gym = currentGym { start(day, in: gym) }
        case .finishSet(let slotID, let number, let grams, let reps):
            finishSet(number, SetRecord(load: Weight(grams: grams), reps: reps), in: slotID)
        case .extendRest: extendRest()
        case .endRest: endRest()
        case .finishWorkout:
            if let log = setup.activeWorkout, log.exercises.allSatisfy(\.isDone) { finish(log) }
        case .startCardio:
            if runningCardio == nil, setup.activeWorkout == nil {
                let (kind, load) = nextCardio()
                startCardio(kind, load)
            }
        case .toggleCardio: changeCardio { $0.isPaused ? $0.resume(at: $1) : $0.pause(at: $1) }
        case .finishCardio(let feeling, let endedAt):
            if let runningCardio { saveCardio(runningCardio, endedAt: endedAt, feeling: feeling) }
        }
        trace.notice("Tap on the Watch: \(action.name, privacy: .public)")
        return watchState
    }

    var watchState: WatchState { WatchState(language: settings.language, screen: watchScreen) }

    private var watchScreen: WatchState.Screen {
        if let running = runningCardio { return .cardio(cardio(running)) }
        if let log = setup.activeWorkout { return screen(of: log) }
        guard let day = currentDay else { return .setup }
        return .start(start(day))
    }

    private func start(_ day: TrainingSetup.Day) -> WatchState.Start {
        let (kind, load) = nextCardio()
        let cardio = settings.showsCardio ? localized("\(kind.name), \(load.minutes) min") : nil
        if timeOff != nil {
            return .init(caption: "", name: localized("Time off"), detail: localized("Everything waits for you."), canStart: false)
        }
        if isDoneForToday {
            return .init(caption: "", name: localized("Done for today"), detail: "", canStart: false, cardio: cardio)
        }
        guard !day.slots.isEmpty else {
            return .init(
                caption: localized("Up today"), name: localized("Rest day"), detail: localized("Your muscles grow today."), canStart: false,
                cardio: cardio)
        }
        return .init(
            caption: localized("Up today"), name: day.day.displayName, detail: localized("\(day.slots.count) exercises"),
            canStart: currentGym != nil, cardio: cardio)
    }

    private func screen(of log: WorkoutLog) -> WatchState.Screen {
        guard let next = nextSet(in: log) else { return .allDone(name: log.workout.name) }
        let name = next.exercise.slot.name
        guard let record = next.record, let definition = next.exercise.slot.exercise, let gym = gym(of: log) else {
            return .needsPhone(name: name, reason: localized("This gym has no machine for it. Choose one on your iPhone."))
        }
        let loading = Loading(exercise: definition, machine: next.machine, equipment: gym.equipment)
        let ladder = loading.ladder
        let lighter = steps(from: record.load, ladder.previous(before:)).reversed()
        let heavier = steps(from: record.load, ladder.next(after:))
        let loads = (lighter + [record.load] + heavier).map { load in
            WatchState.Load(grams: load.grams, label: (definition.movesBodyWeight && load > .zero ? "+" : "") + load.number(in: loading.unit))
        }
        let rest = rest(in: log).flatMap { $0.upperBound > .now ? $0 : nil }
        return .set(
            .init(
                slotID: next.exercise.id, name: name, detail: next.machine?.setup ?? "", number: next.number, loads: loads,
                load: lighter.count, unit: loading.unit.label, reps: record.reps, isTimed: definition.isTimed, needsCount: next.needsCount, rest: rest))
    }

    private func steps(from load: Weight, _ step: @escaping (Weight) -> Weight?) -> [Weight] {
        Array(sequence(first: load, next: step).dropFirst().prefix(Self.choices))
    }

    private func cardio(_ running: RunningCardio) -> WatchState.Cardio {
        let load = running.clock.load
        var parts: [String] = []
        if let speed = load.speed { parts.append(speedNumber(speed) + " km/h") }
        if let incline = load.incline, incline > 0 { parts.append(inclineNumber(incline) + " %") }
        return .init(name: running.kind.name, clock: running.clock, detail: parts.joined(separator: ", "))
    }
}

extension WatchAction {
    /// No loads and no names.
    fileprivate var name: String {
        switch self {
        case .refresh: "refresh"
        case .startWorkout: "start workout"
        case .finishSet(_, let number, _, _): "finish set \(number)"
        case .extendRest: "extend rest"
        case .endRest: "end rest"
        case .finishWorkout: "finish workout"
        case .startCardio: "start cardio"
        case .toggleCardio: "toggle cardio"
        case .finishCardio: "finish cardio"
        }
    }
}
