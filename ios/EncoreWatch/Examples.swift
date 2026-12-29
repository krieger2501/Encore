#if DEBUG
    import Foundation
    import OSLog
    import TrainingCore

    /// Every screen without an iPhone, for screenshots: `-example rest`.
    struct Example {
        var state: WatchState?
        var isOffline = false
        var cardioEndedAt: Date?
        var pulse: Int?

        static var fromArguments: Example? {
            let arguments = ProcessInfo.processInfo.arguments
            guard let index = arguments.firstIndex(of: "-example"), index + 1 < arguments.count else { return nil }
            func show(_ screen: WatchState.Screen, pulse: Int? = nil, endedAt: Date? = nil) -> Example {
                Example(state: WatchState(language: .german, screen: screen), cardioEndedAt: endedAt, pulse: pulse)
            }
            var set = WatchState.NextSet(
                slotID: UUID(), name: "Brustpresse", detail: "Sitz 4, Griff eng", number: 1,
                loads: stride(from: 5, through: 100, by: 5).map { .init(grams: $0 * 1000, label: "\($0)") }, load: 8, unit: "kg", reps: 7)
            var load = CardioLoad(minutes: 25, speed: 5500, incline: 30)
            let clock = CardioClock(load: load, startedAt: Date.now.timeIntervalSinceReferenceDate - 1104)
            let cardio = WatchState.Cardio(name: "Laufband", clock: clock, detail: "5,5 km/h, 3 %")
            switch arguments[index + 1] {
            case "start":
                return show(
                    .start(.init(caption: "Heute dran", name: "Torso B", detail: "8 Übungen", canStart: true, cardio: "Laufband, 25 min")))
            case "set": return show(.set(set))
            case "rest":
                set.number = 2
                set.rest = Date.now.addingTimeInterval(-42)...Date.now.addingTimeInterval(108)
                return show(.set(set), pulse: 118)
            case "done": return show(.allDone(name: "Torso B"))
            case "cardio": return show(.cardio(cardio), pulse: 132)
            case "intervals":
                load.intervals = .long
                let clock = CardioClock(load: load, startedAt: Date.now.timeIntervalSinceReferenceDate - 400)
                return show(.cardio(.init(name: "Laufband", clock: clock, detail: "")), pulse: 158)
            case "feeling": return show(.cardio(cardio), endedAt: .now)
            case "machine": return show(.needsPhone(name: "Brustpresse", reason: "In diesem Gym fehlt das Gerät dafür. Wähl am iPhone ein anderes."))
            default: return Example(isOffline: true)
            }
        }
    }

    extension WatchModel {
        /// Taps through a workout and cardio with a real iPhone app behind it. The log shows whether both agree.
        func takeTour() async {
            func wait() async { try? await Task.sleep(for: .seconds(3)) }
            // A fresh pair of simulators needs a while until both apps know each other.
            for _ in 0..<30 {
                await wait()
                if await perform(.refresh) { break }
            }
            await perform(.startWorkout)
            for _ in 0..<2 {
                await wait()
                guard case .set(let next) = state?.screen else { return }
                await perform(.finishSet(slotID: next.slotID, number: next.number, grams: next.loads[next.load].grams, reps: next.reps))
                await perform(.extendRest)
                await perform(.endRest)
            }
            // The script that takes the screenshots waits for this line.
            Logger(subsystem: "com.krieger2501.encore", category: "Watch").notice("tour done")
        }
    }
#endif
