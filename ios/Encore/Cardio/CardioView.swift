import SwiftUI
import TrainingCore
import TrainingStore

/// Cardio from the choice to the end: say what it is, set it up, do it with a clock, say how it was. Also changes an entry.
struct CardioView: View {
    private enum Step {
        case kinds, setup, running, done
    }

    @Environment(AppModel.self) private var model
    /// What came right before, like the name of the workout.
    var context: String?
    /// An existing entry to change.
    var entry: CardioEntry?
    /// Starts with what was done instead of the numbers.
    var isReview = false
    let onClose: () -> Void

    /// Another session on the same day, so the entry stays as it is.
    @State private var isAgain = false
    @State private var step = Step.setup
    /// Nothing was ever done, so there is no kind to start with.
    @State private var isFirst = false
    @State private var kind = CardioKind.treadmill
    @State private var load = CardioLoad.start(for: .treadmill)
    /// Set when it was shorter or longer than planned.
    @State private var minutes: Int?
    @State private var rounds: Int?
    @State private var endedAt = Date.now

    private var edited: CardioEntry? { isAgain ? nil : entry }

    var body: some View {
        Group {
            switch step {
            case .kinds:
                CardioKinds(
                    bar: bar, closeLabel: isFirst ? closeLabel : "Back", isPast: edited != nil, selection: isFirst ? nil : kind,
                    onPick: pick, onClose: isFirst ? onClose : { step = .setup })
            case .setup:
                CardioSetup(
                    kind: kind, load: $load, bar: bar, closeLabel: closeLabel, entry: edited, onOtherKind: { step = .kinds },
                    onStart: start, onDone: { step = .done }, onClose: onClose)
            case .running:
                if let running = model.runningCardio {
                    CardioRunning(running: running, onFinish: finish, onClose: onClose)
                }
            case .done:
                CardioDone(
                    kind: kind, load: load, minutes: minutes ?? load.minutes, rounds: rounds ?? load.intervals?.rounds,
                    entry: edited, onBack: minutes == nil ? { step = .setup } : nil,
                    onAgain: isReview && !isAgain ? { again() } : nil, onSave: save, onDiscard: onClose)
            }
        }
        .trainingScreen()
        .onAppear(perform: prepare)
        .onChange(of: model.runningCardio == nil) { _, isOver in
            // Finished on the Watch. Here nothing is left to say.
            if isOver, step == .running { onClose() }
        }
    }

    private func prepare() {
        if let entry {
            (kind, load, endedAt) = (entry.kind, entry.load, entry.endedAt)
            if isReview { step = .done }
        } else if model.runningCardio != nil {
            step = .running
        } else {
            (kind, load) = model.nextCardio()
            isFirst = model.lastCardio() == nil
            if isFirst { step = .kinds }
        }
    }

    private var bar: String {
        edited?.endedAt.shortDay ?? context.map { localized("After \($0)") } ?? localized("Cardio for today")
    }

    private var closeLabel: LocalizedStringKey { context == nil ? "Cancel" : "Skip" }

    /// The numbers stay if it is the same kind again.
    private func pick(_ picked: CardioKind) {
        if picked != kind { (kind, load) = (picked, model.nextLoad(for: picked, after: model.lastCardio(picked))) }
        isFirst = false
        step = .setup
    }

    private func again() {
        isAgain = true
        (kind, load) = model.nextCardio()
        step = .setup
    }

    private func start() {
        model.startCardio(kind, load)
        step = .running
    }

    private func finish(_ running: RunningCardio) {
        let now = Date.now
        (kind, load) = (running.kind, running.clock.load)
        minutes = max(1, Int((running.clock.elapsed(at: now.timeIntervalSinceReferenceDate) / 60).rounded()))
        rounds = load.intervals == nil ? nil : running.clock.finishedRounds(at: now.timeIntervalSinceReferenceDate)
        endedAt = now
        model.stopCardio()
        step = .done
    }

    private func save(_ feeling: CardioFeeling) {
        var changed = CardioEntry(
            id: edited?.id ?? UUID(), kind: kind, load: load, feeling: feeling, minutes: minutes,
            endedAt: edited == nil && minutes == nil ? .now : endedAt)
        // Another duration means another average, so the pulse is read again.
        if let entry = edited, entry.minutes == changed.minutes { changed.pulse = entry.pulse }
        guard model.save({ try $0.save(changed) }) else { return }
        model.saved(changed)
        onClose()
    }
}

extension CardioLoad {
    static func start(for kind: CardioKind) -> CardioLoad {
        kind.hasSpeed ? CardioLoad(minutes: 20, speed: 5500, incline: 20) : CardioLoad(minutes: 20)
    }

    /// "25 min, 5.5 km/h, 3 %" or "4 × 4 min, 9.5 km/h"
    var summary: String {
        var parts = [intervals?.label ?? "\(minutes) min"]
        if let speed { parts.append(speedNumber(speed) + " km/h") }
        if let incline, incline > 0 { parts.append(inclineNumber(incline) + " %") }
        return parts.joined(separator: ", ")
    }
}

extension CardioKind {
    var name: String {
        switch self {
        case .treadmill: localized("Treadmill")
        case .bike: localized("Bike")
        case .crossTrainer: localized("Cross trainer")
        case .stairs: localized("Stairs")
        case .rowing: localized("Rowing machine")
        case .outdoorWalk: localized("Walk outside")
        case .outdoorRun: localized("Run outside")
        }
    }
}

extension CardioFeeling {
    var name: String {
        switch self {
        case .easy: localized("Easy")
        case .moderate: localized("Just right")
        case .hard: localized("Too hard")
        }
    }
}

extension Intervals {
    /// "4 × 4 min"
    var label: String {
        "\(rounds) × \(durationLabel(fastSeconds))"
    }
}

/// "4 min", "90 s"
func durationLabel(_ seconds: Int) -> String {
    seconds.isMultiple(of: 60) ? "\(seconds / 60) min" : "\(seconds) s"
}

/// "5.5"
func speedNumber(_ metersPerHour: Int) -> String {
    (Double(metersPerHour) / 1000).formatted(
        .number.precision(.fractionLength(1)).locale(AppLanguage.current.locale))
}

func inclineNumber(_ tenths: Int) -> String {
    (Double(tenths) / 10).formatted(.number.precision(.fractionLength(0...1)).locale(AppLanguage.current.locale))
}
