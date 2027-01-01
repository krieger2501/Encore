import SwiftUI
import TrainingCore
import TrainingStore

/// Everything to tap during a set: the sets, one line for now, weight, repetitions, and the button. It keeps its place in
/// every state. After the last set the next exercise takes the place of weight and repetitions.
struct SetControls: View {
    @Environment(AppModel.self) private var model
    let session: SetSession
    let next: WorkoutLog.Exercise?
    let isFree: Bool
    let rest: ClosedRange<Date>?
    /// Opens how the exercise is done.
    let onInfo: () -> Void
    let onFinish: () -> Void

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let left = rest.map { max(0, Int($0.upperBound.timeIntervalSince(context.date).rounded(.up))) } ?? 0
            VStack(spacing: 12) {
                now(secondsLeft: left)
                if session.phase == .finished {
                    NextExerciseCard(next: next, isFree: isFree) { model.focusID = next?.id }
                } else {
                    steppers
                }
                buttons(isResting: left > 0)
            }
            .sensoryFeedback(.warning, trigger: left == 0) { _, isOver in isOver && rest != nil }
        }
    }

    /// The sets and one line. A question covers both, so nothing below it moves.
    private func now(secondsLeft: Int) -> some View {
        let asks = session.asksEffort
        return VStack(spacing: 8) {
            SetStrip(fields: session.fields)
            note(secondsLeft: secondsLeft)
        }
        .opacity(asks ? 0 : 1)
        .accessibilityHidden(asks)
        .overlay { if asks { EffortCard(secondsLeft: secondsLeft, onAnswer: session.answer) } }
    }

    @ViewBuilder
    private func note(secondsLeft: Int) -> some View {
        let after = session.afterRest(next: next, isFree: isFree)
        if case .edits(let set) = session.phase {
            TextNote(title: session.savedLabel(of: set), detail: localized("Suggestions follow along"), action: localized("Delete")) {
                session.delete(set)
            }
        } else if secondsLeft > 0 {
            RestNote(
                title: session.isBest ? localized("New best") : localized("Rest"), seconds: secondsLeft, share: share(of: secondsLeft),
                next: after, onMore: model.extendRest)
        } else if session.phase == .finished {
            TextNote(title: session.isBest ? localized("New best") : localized("\(session.exercise.sets.count) sets done"), detail: after)
        } else if session.warmUp != nil {
            TextNote(title: localized("Take it easy"), detail: session.afterWarmUp, action: localized("I am warm already")) {
                session.endWarmUp(isWarm: false)
            }
        } else if session.isFirstEver || session.test != nil {
            // Also when a rest just ended. How it is done matters more than being quick.
            TextNote(
                title: session.explanation, detail: session.firstHint,
                action: session.isFirstEver && !session.asksForCount ? localized("Show me how") : nil, onAction: onInfo)
        } else if rest != nil, session.phase == .lifts {
            GoNote(title: localized("Go, \(session.nextTitle)"), goal: session.goal, detail: session.explanation, onReset: resetLoad)
        } else if session.isEncore {
            TextNote(title: localized("One more on top"), detail: localized("Counts like the others"))
        } else if let goal = session.goal {
            GoalNote(goal: goal, onReset: resetLoad)
        } else if let last = session.lastSession, session.plan?.reason == .lastTime {
            TextNote(title: session.summary(of: last.sets), detail: localized("Last time"))
        } else {
            TextNote(title: session.explanation, detail: session.firstHint)
        }
    }

    /// How much of the rest is left, between 0 and 1.
    private func share(of seconds: Int) -> Double {
        rest.map { Double(seconds) / max(1, $0.upperBound.timeIntervalSince($0.lowerBound)) } ?? 0
    }

    /// The button changes its meaning when the rest is over. A tap that was meant for the rest must not count as a set.
    private func log() {
        if let rest, (0..<2).contains(Date.now.timeIntervalSince(rest.upperBound)) { return }
        session.log()
    }

    /// Only after another weight was chosen.
    private var resetLoad: (() -> Void)? {
        guard let load = session.plan?.load, load != session.currentLoad else { return nil }
        return { session.use(load) }
    }

    private var steppers: some View {
        let definition = session.definition
        let isHolding = if case .holds = session.phase { true } else { false }
        return VStack(spacing: 8) {
            LoadStepper(
                label: session.loadNumber, unit: session.loading.unit.label, onLess: session.lighter, onMore: session.heavier,
                lessLabel: Text("Lighter"), moreLabel: Text("Heavier"))
            LoadStepper(
                label: session.countNumber, unit: definition.countUnit, onLess: session.fewerReps,
                onMore: session.moreReps, lessLabel: definition.isTimed ? Text("Shorter") : Text("One rep less"),
                moreLabel: definition.isTimed ? Text("Longer") : Text("One rep more"))
        }
        // A warm-up does not need to be exact.
        .disabled(session.warmUp != nil || isHolding)
    }

    @ViewBuilder
    private func buttons(isResting: Bool) -> some View {
        let number = session.exercise.sets.count + 1
        switch session.phase {
        case .edits(let set):
            HStack(spacing: 8) {
                Button("Cancel", action: session.stopEditing).buttonStyle(.trainingOutlined).frame(width: Metrics.menuWidth)
                Button("Save set \(session.number(of: set))") { session.save(set) }.buttonStyle(.training)
            }
        case .warmsUp(let stage):
            Button("Warm \(stage + 1) done") { session.finishWarmUp(stage) }.buttonStyle(.training)
        case .finished:
            HStack(spacing: 8) {
                Button("Encore", action: session.startEncore).buttonStyle(.trainingOutlined).frame(width: Metrics.menuWidth)
                if let next {
                    Button("Go on") { model.focusID = next.id }.buttonStyle(.training).accessibilityIdentifier("go-on")
                } else if isFree {
                    Button("Next exercise") { model.focusID = nil }.buttonStyle(.training)
                } else {
                    Button("Finish workout", action: onFinish).buttonStyle(.training)
                }
            }
        case .holds(let hold):
            Button("Done") { session.finish(hold) }.buttonStyle(.training)
        default:
            if isResting {
                Button(session.isEncore ? "Start the encore" : "Start set \(number)", action: model.endRest).buttonStyle(.training)
            } else if session.definition.isTimed {
                Button("Go", action: session.startHold).buttonStyle(.training)
            } else {
                Button(session.isEncore ? "Encore done" : "Set \(number) done", action: log)
                    .buttonStyle(.training)
                    .disabled(session.asksForCount && session.needsCount)
            }
        }
    }
}

/// A large number between minus and plus.
struct LoadStepper: View {
    @Environment(\.isEnabled) private var isEnabled
    let label: String
    let unit: String
    let onLess: () -> Void
    let onMore: () -> Void
    let lessLabel: Text
    let moreLabel: Text

    var body: some View {
        HStack {
            RoundStepButton(systemImage: "minus", label: lessLabel, width: Metrics.stepperWidth, action: onLess)
                .opacity(isEnabled ? 1 : 0.4)
            Spacer(minLength: 0)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(label).textStyle(.numberLarge).contentTransition(.numericText())
                Text(unit).textStyle(.number).foregroundStyle(Palette.quiet)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            Spacer(minLength: 0)
            RoundStepButton(systemImage: "plus", label: moreLabel, width: Metrics.stepperWidth, action: onMore)
                .opacity(isEnabled ? 1 : 0.4)
        }
        .frame(height: Metrics.Height.stepper)
    }
}
