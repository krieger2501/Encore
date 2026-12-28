import SwiftUI
import TrainingCore
import TrainingStore

/// The whole workout on one screen, for users who only want to write down what they did.
struct LogbookView: View {
    @Environment(AppModel.self) private var model
    let log: WorkoutLog
    let current: WorkoutLog.Exercise
    let gym: Gym
    let onSwap: () -> Void
    let onList: () -> Void
    let onLeave: () -> Void
    let onFinish: () -> Void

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
                        gym: gym, day: log.workout.startedAt)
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
            Button(action: onList) { Image(systemName: "list.bullet").chip() }
                .accessibilityLabel(Text("All exercises"))
                .accessibilityIdentifier("exercise-list")
        }
        .buttonStyle(.plain)
    }

    private var others: some View {
        VStack(spacing: 0) {
            let rest = log.exercises.filter { $0.id != current.id }
            ForEach(rest) { exercise in
                if exercise.id != rest.first?.id { Palette.steel.frame(height: 1) }
                Button { model.focusID = exercise.id } label: {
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
            let left = model.rest(in: log).map { max(0, Int($0.upperBound.timeIntervalSince(context.date).rounded(.up))) } ?? 0
            if left > 0 {
                HStack(spacing: 8) {
                    Button(action: model.endRest) {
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
                    Button("+30 s", action: model.extendRest)
                        .buttonStyle(.outlined)
                        .frame(width: 96)
                        .accessibilityLabel(Text("Rest 30 seconds longer"))
                }
            } else if log.nextOpen(after: current.id) == nil, current.isDone {
                Button("Finish workout", action: onFinish).buttonStyle(.primary)
            } else {
                Button("Finish workout", action: onFinish).buttonStyle(.outlined)
            }
        }
    }
}

/// "40 × 10, 9", or every set on its own if the loads differ
func setList(_ sets: [SetRecord]) -> String {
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
    let gym: Gym
    let day: Date

    @State private var load = Weight.zero
    @State private var reps = 8
    @State private var edited = Value.load
    @State private var lastTime = ""
    @State private var newMachine: NewMachine?
    @State private var corrected: SetEntry?
    /// One more set than planned.
    @State private var isEncore = false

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
                    ForEach(0..<max(exercise.slot.sets, exercise.sets.count + (isEncore ? 1 : 0)), id: \.self) { index in
                        row(index, definition)
                    }
                    if !exercise.isDone || isEncore {
                        stepper(definition)
                    } else {
                        Button("Encore") { isEncore = true }.buttonStyle(.outlined)
                    }
                    if !lastTime.isEmpty {
                        Text("Last time here: \(lastTime)").textStyle(.body).foregroundStyle(Palette.quiet)
                    }
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .card()
            .onAppear { prepare(definition) }
            .sensoryFeedback(.impact(weight: .light), trigger: exercise.sets.count)
            .sheet(item: $newMachine) { MachineEditor(gym: $0.gym, exercise: $0.exercise) }
            .sheet(item: $corrected) { SetEditor(exercise: exercise, gym: gym, day: day, selected: $0.id) }
            .onChange(of: draft) { model.draft = draft }
            .onChange(of: exercise.sets.count) { old, new in if new > old { prepare(definition) } }
            .onChange(of: model.setup.machines.count) { useNewMachine() }
        }
    }

    @ViewBuilder
    private func row(_ index: Int, _ definition: ExerciseDefinition) -> some View {
        let isDone = index < exercise.sets.count
        let isCurrent = index == exercise.sets.count && (!exercise.isDone || isEncore)
        HStack(spacing: 8) {
            Group { if index < exercise.slot.sets { Text("Set \(index + 1)") } else { Text("Encore") } }
                .textStyle(.body)
                .foregroundStyle(Palette.quiet)
            Spacer(minLength: 0)
            if isDone {
                Button { corrected = exercise.sets[index] } label: {
                    HStack(spacing: 8) {
                        Text(definition.label(for: exercise.sets[index].load))
                        Text("× \(exercise.sets[index].reps)")
                    }
                    .textStyle(.numberMedium)
                    .frame(minHeight: Metrics.Height.touch)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityHint(Text("Change set \(index + 1)"))
                .accessibilityIdentifier("set-\(index + 1)")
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

    private var draft: SetDraft? {
        guard !exercise.isDone || isEncore else { return nil }
        return SetDraft(slotID: exercise.id, record: SetRecord(load: load, reps: reps))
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
        withAnimation(.snappy) {
            guard model.logSet(SetRecord(load: load, reps: reps), in: exercise.slot) else { return }
            isEncore = false
            // The partner of an exercise in turns is on the screen already.
            guard model.focusID == exercise.id, let log = model.setup.activeWorkout,
                log.exercises.first(where: { $0.id == exercise.id })?.isDone == true, let next = log.nextOpen(after: exercise.id)
            else { return }
            model.focusID = next.id
        }
    }

    private func useNewMachine() {
        let slot = exercise.slot
        guard slot.machineID == nil, let machine = model.setup.machines(for: slot.exerciseID, in: gym.id).first else { return }
        model.save { try $0.swap(slot, to: slot.exerciseID, machineID: machine.id) }
    }
}
