import SwiftUI
import TrainingCore
import TrainingStore

/// The whole workout on one screen, for users who only want to write down what they did.
struct LogbookView: View {
    @Environment(AppModel.self) private var model
    let log: WorkoutLog
    let current: WorkoutLog.Exercise
    let gym: Gym
    let restStart: Date?
    let onPick: (WorkoutLog.Exercise) -> Void
    let onSwap: () -> Void
    let onSkipRest: () -> Void
    let onLeave: () -> Void
    let onFinish: () -> Void

    @State private var isConfirmingDiscard = false

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    topBar
                    Text(log.workout.name)
                        .textStyle(.display)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .accessibilityAddTraits(.isHeader)
                    LogbookCard(
                        exercise: current, partners: log.group(of: current.id).filter { $0.id != current.id },
                        turn: log.turn(after: current.id, extraSets: 1), gym: gym, next: nextOpen,
                        onDone: { nextOpen.map(onPick) })
                        .id("\(current.id) \(current.slot.exerciseID) \(current.slot.machineID?.uuidString ?? "")")
                    others
                }
                .padding(.horizontal, Metrics.screenMargin)
                .padding(.vertical, 8)
            }
            .scrollIndicators(.hidden)
            bottom.padding(.horizontal, Metrics.screenMargin).padding(.vertical, 8)
        }
        .foregroundStyle(Palette.ink)
        .background(Palette.ground)
        .confirmationDialog("Discard this workout?", isPresented: $isConfirmingDiscard, titleVisibility: .visible) {
            Button("Discard workout", role: .destructive) {
                RestAlarm.cancel()
                model.save { try $0.discard(log.workout) }
            }
        } message: {
            Text("All sets of today are deleted.")
        }
    }

    private var topBar: some View {
        HStack(spacing: 8) {
            Button(action: onLeave) {
                Image(systemName: "chevron.down").textStyle(.section).frame(
                    width: Metrics.Height.touch, height: Metrics.Height.touch)
            }
            .accessibilityLabel(Text("Back to Today"))
            Spacer(minLength: 0)
            Button(action: onSwap) { Text("Taken?").chip() }
            Menu {
                Button("Discard workout", systemImage: "trash", role: .destructive) { isConfirmingDiscard = true }
            } label: {
                Image(systemName: "ellipsis").chip()
            }
            .accessibilityLabel(Text("More"))
        }
        .buttonStyle(.plain)
    }

    private var nextOpen: WorkoutLog.Exercise? {
        guard let index = log.exercises.firstIndex(where: { $0.id == current.id }) else { return nil }
        return (log.exercises[(index + 1)...] + log.exercises[..<index]).first { !$0.isDone }
    }

    private var others: some View {
        VStack(spacing: 0) {
            let rest = log.exercises.filter { $0.id != current.id }
            ForEach(rest) { exercise in
                if exercise.id != rest.first?.id { Palette.steel.frame(height: 1) }
                Button { onPick(exercise) } label: {
                    HStack(spacing: 12) {
                        if exercise.isDone { Image(systemName: "checkmark").textStyle(.headline) }
                        Text(exercise.slot.name).textStyle(.headline).multilineTextAlignment(.leading)
                        Spacer(minLength: 0)
                        Text(result(of: exercise)).textStyle(.body).foregroundStyle(Palette.quiet).fixedSize()
                    }
                    .padding(.horizontal, 16)
                    .frame(minHeight: Metrics.Height.row)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
            }
        }
    }

    /// What was done today, otherwise the last time.
    private func result(of exercise: WorkoutLog.Exercise) -> String {
        if !exercise.sets.isEmpty { return setList(exercise.sets.map(\.record)) }
        let machine = model.setup.machines.first { $0.id == exercise.slot.machineID }
        return model.history(of: exercise.slot.exerciseID, on: machine).first.map { setList($0.sets) } ?? ""
    }

    @ViewBuilder
    private var bottom: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let left = restStart.map { max(0, model.restSeconds - Int(context.date.timeIntervalSince($0))) } ?? 0
            if left > 0 {
                Button(action: onSkipRest) {
                    HStack {
                        Text("Rest").textStyle(.headline)
                        Spacer()
                        Text(clockLabel(left)).textStyle(.numberLarge).monospacedDigit()
                    }
                    .padding(.horizontal, 20)
                    .frame(minHeight: Metrics.Height.training)
                    .background(Palette.ink, in: .rect(cornerRadius: Metrics.Radius.card))
                    .foregroundStyle(Palette.card)
                }
                .buttonStyle(.plain)
                .accessibilityHint(Text("Ends the rest"))
            } else if nextOpen == nil, current.isDone {
                Button("Finish workout", action: onFinish).buttonStyle(.primary)
            } else {
                Button("Finish workout", action: onFinish).buttonStyle(.outlined)
            }
        }
    }
}

/// "40 × 10, 9", or every set on its own if the loads differ
private func setList(_ sets: [SetRecord]) -> String {
    guard let first = sets.first else { return "" }
    if sets.allSatisfy({ $0.load == first.load }) {
        return "\(first.load.number) × " + sets.map { "\($0.reps)" }.joined(separator: ", ")
    }
    return sets.map { "\($0.load.number) × \($0.reps)" }.joined(separator: ", ")
}

/// The current exercise with all its sets. Tapping a value makes plus and minus change it.
private struct LogbookCard: View {
    private enum Value {
        case load, reps
    }

    @Environment(AppModel.self) private var model
    let exercise: WorkoutLog.Exercise
    let partners: [WorkoutLog.Exercise]
    let turn: WorkoutLog.Turn?
    let gym: Gym
    let next: WorkoutLog.Exercise?
    let onDone: () -> Void

    @State private var load = Weight.zero
    @State private var reps = 8
    @State private var edited = Value.load
    @State private var lastTime = ""
    @State private var newMachine: NewMachine?

    private var machine: Machine? { model.setup.machines.first { $0.id == exercise.slot.machineID } }

    var body: some View {
        if let definition = exercise.slot.exercise {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                    ExerciseFigure(exerciseID: definition.id).frame(width: 60, height: 52)
                    TwoLineLabel(
                        title: Text(definition.localizedName),
                        detail: Text([machine?.name, machine?.setup].compactMap(\.self)
                            .filter { !$0.isEmpty && $0 != definition.localizedName }.joined(separator: ", ")))
                }
                if !partners.isEmpty {
                    PairLabel(text: Text("In turns with \(partners.map(\.slot.name).joined(separator: ", "))"))
                        .foregroundStyle(Palette.quiet)
                }
                if definition.needsMachine, machine == nil {
                    Button("Add machine") { newMachine = NewMachine(gym: gym, exercise: definition) }.buttonStyle(.quiet)
                } else {
                    ForEach(0..<max(exercise.slot.sets, exercise.sets.count), id: \.self) { index in
                        row(index, definition)
                    }
                    if !exercise.isDone { stepper(definition) }
                    if !lastTime.isEmpty {
                        Text("Last time here: \(lastTime)").textStyle(.body).foregroundStyle(Palette.quiet)
                    }
                    if let last = exercise.sets.last {
                        Button("Undo last set") {
                            if model.save({ try $0.delete(last) }) {
                                RestAlarm.cancel()
                                (load, reps) = (last.load, last.reps)
                            }
                        }
                        .textStyle(.headline)
                        .underline()
                        .buttonStyle(.plain)
                        .frame(minHeight: Metrics.Height.touch)
                    }
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .card()
            .onAppear { prepare(definition) }
            .sensoryFeedback(.impact(weight: .light), trigger: exercise.sets.count)
            .sheet(item: $newMachine) { MachineEditor(gym: $0.gym, exercise: $0.exercise) }
            .onChange(of: model.setup.machines.count) { useNewMachine() }
        }
    }

    @ViewBuilder
    private func row(_ index: Int, _ definition: ExerciseDefinition) -> some View {
        let isDone = index < exercise.sets.count
        let isCurrent = index == exercise.sets.count
        HStack(spacing: 8) {
            Text("Set \(index + 1)").textStyle(.body).foregroundStyle(Palette.quiet)
            Spacer(minLength: 0)
            if isDone {
                Text(definition.label(for: exercise.sets[index].load)).textStyle(.numberMedium)
                Text("× \(exercise.sets[index].reps)").textStyle(.numberMedium)
                Image(systemName: "checkmark").textStyle(.section)
                    .frame(width: Metrics.Height.stepper, height: Metrics.Height.touch)
            } else if isCurrent {
                value(definition.label(for: load), .load)
                value("× \(reps)", .reps)
                Button { log(definition) } label: {
                    Image(systemName: "checkmark")
                        .textStyle(.section)
                        .frame(width: Metrics.Height.stepper, height: Metrics.Height.stepper)
                        .background(Palette.pin, in: .rect(cornerRadius: Metrics.Radius.group))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("Set \(index + 1) done"))
            } else {
                Text("open").textStyle(.body).foregroundStyle(Palette.quiet)
                    .frame(minHeight: Metrics.Height.touch)
            }
        }
        .lineLimit(1)
    }

    private func value(_ text: String, _ kind: Value) -> some View {
        Button { edited = kind } label: {
            Text(text)
                .textStyle(.numberMedium)
                .minimumScaleFactor(0.6)
                .padding(.horizontal, 8)
                .frame(minHeight: Metrics.Height.stepper)
                .background(edited == kind ? Palette.ground : Palette.card, in: .rect(cornerRadius: Metrics.Radius.control))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(edited == kind ? .isSelected : [])
    }

    private func stepper(_ definition: ExerciseDefinition) -> some View {
        HStack {
            RoundStepButton(
                systemImage: "minus", label: Text(edited == .load ? "Lighter" : "One rep less"), isOnDark: false
            ) { change(by: -1, definition) }
            Text(edited == .load ? "Weight" : "Reps").textStyle(.headline).frame(maxWidth: .infinity)
            RoundStepButton(
                systemImage: "plus", label: Text(edited == .load ? "Heavier" : "One rep more"), isOnDark: false
            ) { change(by: 1, definition) }
        }
    }

    private func change(by step: Int, _ definition: ExerciseDefinition) {
        guard edited == .load else {
            reps = min(99, max(1, reps + step))
            return
        }
        let ladder = Loading(exercise: definition, machine: machine, equipment: gym.equipment).ladder
        load = (step > 0 ? ladder.next(after: load) : ladder.previous(before: load)) ?? load
    }

    private func prepare(_ definition: ExerciseDefinition) {
        let session = model.nextSession(
            of: definition, on: machine, in: gym, sets: exercise.slot.sets,
            reps: exercise.slot.minReps...exercise.slot.maxReps)
        load = exercise.sets.last?.load ?? session.load
        reps = session.reps.indices.contains(exercise.sets.count) ? session.reps[exercise.sets.count] : session.reps.last ?? reps
        lastTime = model.history(of: definition.id, on: machine).first.map { setList($0.sets) } ?? ""
    }

    private func log(_ definition: ExerciseDefinition) {
        let done = exercise.sets.count + 1
        guard model.save({ try $0.logSet(SetRecord(load: load, reps: reps), in: exercise.slot) }) else { return }
        if let turn {
            // The screen moves on by itself.
            RestAlarm.scheduleTurn(turn, in: model.restSeconds)
        } else if done < exercise.slot.sets {
            RestAlarm.schedule(
                in: model.restSeconds, next: definition.localizedName,
                detail: "\(localized("Set \(done + 1)")), \(definition.label(for: load))")
        } else {
            if let next {
                RestAlarm.schedule(
                    in: model.restSeconds, next: next.slot.name,
                    detail: targetLabel(sets: next.slot.sets, minReps: next.slot.minReps, maxReps: next.slot.maxReps))
            }
            withAnimation(.snappy) { onDone() }
        }
    }

    private func useNewMachine() {
        let slot = exercise.slot
        guard slot.machineID == nil, let machine = model.setup.machines(for: slot.exerciseID, in: gym.id).first else { return }
        model.save { try $0.swap(slot, to: slot.exerciseID, machineID: machine.id) }
    }
}
