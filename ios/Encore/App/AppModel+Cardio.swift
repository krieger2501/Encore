import Foundation
import TrainingCore
import TrainingStore

/// Cardio the user wants to do on a certain day.
struct CardioPlan: Codable, Equatable {
    var kind: CardioKind
    var load: CardioLoad
    var day: Date

    var isToday: Bool { Calendar.current.isDateInToday(day) }
}

/// Cardio with the clock on. Saved right away, so it survives if iOS closes the app.
struct RunningCardio: Codable, Equatable {
    var kind: CardioKind
    var clock: CardioClock
}

extension AppModel {
    func lastCardio(_ kind: CardioKind? = nil) -> CardioEntry? {
        read { try $0.lastCardio(kind) } ?? nil
    }

    /// What is planned for today, otherwise the next step after the last time.
    func nextCardio() -> (CardioKind, CardioLoad) {
        if let cardioPlan, cardioPlan.isToday { return (cardioPlan.kind, cardioPlan.load) }
        let kind = lastCardio()?.kind ?? .treadmill
        return (kind, nextLoad(for: kind, after: lastCardio(kind)))
    }

    /// - Parameter withIntervals: Asks for one of the two ways. `nil` stays with the last one.
    func nextLoad(for kind: CardioKind, after last: CardioEntry?, withIntervals: Bool? = nil) -> CardioLoad {
        let isFitting = { (entry: CardioEntry) in withIntervals == nil || (entry.intervals != nil) == withIntervals }
        let recent = read { try $0.cardio(limit: 60) } ?? []
        if let entry = recent.first(where: { $0.kind == kind && isFitting($0) }) ?? last.flatMap({ isFitting($0) ? $0 : nil }) {
            return CardioAdvisor.next(after: entry.load, feeling: entry.feeling)
        }
        var load = CardioLoad.start(for: kind)
        if withIntervals == true {
            var intervals = Intervals.short
            if kind.hasSpeed {
                load.speed = max(8000, (last?.speed ?? 5500) + 2500)
                load.incline = nil
            } else {
                intervals.easySpeed = nil
            }
            load.intervals = intervals
        }
        return load
    }

    // MARK: - The clock

    func startCardio(_ kind: CardioKind, _ load: CardioLoad) {
        let running = RunningCardio(
            kind: kind, clock: CardioClock(load: load, startedAt: Date.now.timeIntervalSinceReferenceDate))
        runningCardio = running
        CardioAlarm.schedule(running)
        watch?.openOnWatch(isCardio: true)
    }

    /// Finished on the Watch, where there is only one question left.
    func saveCardio(_ running: RunningCardio, endedAt: Date, feeling: CardioFeeling) {
        let time = endedAt.timeIntervalSinceReferenceDate
        let load = running.clock.load
        let entry = CardioEntry(
            id: UUID(), kind: running.kind, load: load, feeling: feeling,
            minutes: max(1, Int((running.clock.elapsed(at: time) / 60).rounded())), endedAt: endedAt)
        guard save({ try $0.save(entry) }) else { return }
        stopCardio()
        saved(entry)
    }

    /// Pauses, resumes or skips. The sounds move along.
    func changeCardio(_ change: (inout CardioClock, Double) -> Void) {
        guard var running = runningCardio else { return }
        change(&running.clock, Date.now.timeIntervalSinceReferenceDate)
        runningCardio = running
        CardioAlarm.schedule(running)
    }

    func stopCardio() {
        runningCardio = nil
        CardioAlarm.cancel()
    }

    /// The newest pulse of the last half minute, if something measures it.
    func currentPulse() async -> Int? {
        settings.usesHealth ? await Health.latestPulse(since: .now.addingTimeInterval(-30)) : nil
    }
}
