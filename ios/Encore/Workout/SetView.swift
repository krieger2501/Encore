import SwiftUI
import TrainingCore
import TrainingStore

/// One exercise during the workout: load, repetitions, and the button that saves the set.
struct SetView: View {
    @Environment(AppModel.self) private var model
    let exercise: WorkoutLog.Exercise
    /// Exercises done in turns with this one.
    let partners: [WorkoutLog.Exercise]
    /// Whose turn it is after the set that is being done now.
    let turn: WorkoutLog.Turn?
    let gym: Gym
    let next: WorkoutLog.Exercise?
    /// When the last set of the workout ended, unless the rest was skipped.
    let restStart: Date?
    let onSkipRest: () -> Void
    let onNext: (WorkoutLog.Exercise?) -> Void
    let onFinish: () -> Void

    /// Load without the add-on weight.
    @State private var plate = Weight.zero
    @State private var hasAddOn = false
    @State private var reps = 8
    @State private var plan: SessionPlanner.Session?
    @State private var lastSession: PastSession?
    @State private var warmUpStage = 0
    @State private var newMachine: NewMachine?
    @State private var isShowingInfo = false
    /// Imported sets of this exercise that nobody assigned to a machine yet.
    @State private var openSession: PastSession?

    private var definition: ExerciseDefinition? { exercise.slot.exercise }
    private var machine: Machine? { model.setup.machines.first { $0.id == exercise.slot.machineID } }

    var body: some View {
        if let definition {
            VStack(alignment: .leading, spacing: 16) {
                header(definition)
                if definition.needsMachine, machine == nil {
                    missingMachine(definition)
                } else {
                    let loading = Loading(exercise: definition, machine: machine, equipment: gym.equipment)
                    if let openSession, let machine { claimCard(openSession, definition, machine) }
                    picker(definition, loading)
                    bottom(definition, loading)
                }
            }
            .onAppear { prepare(definition) }
            .sheet(isPresented: $isShowingInfo) { ExerciseInfo(exercise: definition).preferredColorScheme(.light) }
            .sensoryFeedback(.selection, trigger: plate)
            .sensoryFeedback(.impact(weight: .light), trigger: exercise.sets.count)
        }
    }

    private func header(_ definition: ExerciseDefinition) -> some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(definition.localizedName)
                    .textStyle(.title)
                    .lineLimit(2)
                    .minimumScaleFactor(0.55)
                    .accessibilityAddTraits(.isHeader)
                let place = [machine?.name, machine?.setup].compactMap(\.self).filter {
                    !$0.isEmpty && $0 != definition.localizedName
                }
                Text(place.isEmpty ? definition.equipment.name : place.joined(separator: ", "))
                    .textStyle(.body)
                    .foregroundStyle(Palette.steel)
                    .lineLimit(1)
                if !partners.isEmpty {
                    PairLabel(text: Text("In turns with \(partners.map(\.slot.name).joined(separator: ", "))"))
                        .foregroundStyle(Palette.steel)
                        .lineLimit(1)
                }
            }
            // Stack and body weight show the figure further down, where there is more room.
            if definition.usesBarOrDumbbells {
                Spacer(minLength: 0)
                figure(definition).frame(width: 108)
            }
        }
    }

    private func figure(_ definition: ExerciseDefinition) -> some View {
        Button { isShowingInfo = true } label: {
            ExerciseFigure(exerciseID: definition.id, isOnDark: true, isMoving: true)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("About this exercise"))
    }

    private func claimCard(_ session: PastSession, _ definition: ExerciseDefinition, _ machine: Machine) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            TwoLineLabelOnDark(
                title: Text("Was it this machine?"),
                detail: Text("\(summary(of: session.sets, definition)) on \(session.date.shortDay)"))
            HStack(spacing: 8) {
                Button {
                    guard model.save({ try $0.assignOpenSets(of: definition.id, to: machine) }) else { return }
                    openSession = nil
                    plan = nil
                    prepare(definition)
                } label: {
                    Text("Yes").frame(maxWidth: .infinity).darkChip(isOn: true)
                }
                Button { openSession = nil } label: {
                    Text("No").frame(maxWidth: .infinity).chip(isOn: true)
                }
            }
            .buttonStyle(.plain)
        }
        .padding(16)
        .background(Palette.raised, in: .rect(cornerRadius: Metrics.Radius.card))
    }

    // MARK: - Picking load and repetitions

    @ViewBuilder
    private func picker(_ definition: ExerciseDefinition, _ loading: Loading) -> some View {
        switch loading.kind {
        case .stack(let addOn):
            HStack(alignment: .top, spacing: 20) {
                StackPicker(loads: loading.plates.loads, selection: $plate, last: lastLoad(in: loading))
                fitted { isCompact in
                    loadLabel(definition, addOn: addOn)
                    repsPicker
                    if let addOn {
                        Button { hasAddOn.toggle() } label: {
                            Text("Extra \(addOn.formatted)").frame(maxWidth: .infinity).darkChip(isOn: hasAddOn)
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(hasAddOn ? .isSelected : [])
                    }
                    if !isCompact { figure(definition).frame(maxWidth: .infinity).frame(height: 132) }
                } rows: {
                    setRows(definition)
                }
            }
        case .dumbbells:
            fitted { isCompact in
                DumbbellPicker(
                    loads: loading.plates.loads, selection: $plate, last: lastLoad(in: loading), isCompact: isCompact)
                Text(explanation).textStyle(.body).foregroundStyle(Palette.steel).frame(maxWidth: .infinity)
                LoadStepper(
                    label: plate.number, unit: "kg",
                    onLess: { plate = loading.ladder.previous(before: plate) ?? plate },
                    onMore: { plate = loading.ladder.next(after: plate) ?? plate },
                    lessLabel: Text("Lighter"), moreLabel: Text("Heavier"))
                repsRow
            } rows: {
                setRows(definition)
            }
        case .barbell(let bar, let plates):
            fitted { isCompact in
                BarbellPicker(
                    bar: bar, plates: plates, ladder: loading.ladder, load: $plate, stage: $warmUpStage,
                    showsWarmUp: exercise.sets.isEmpty, isCompact: isCompact)
                repsRow
            } rows: {
                setRows(definition)
            }
        case .bodyWeight:
            fitted { isCompact in
                BodyWeightPicker(
                    exerciseID: definition.id, ladder: loading.ladder, explanation: explanation, load: $plate,
                    isCompact: isCompact)
                repsRow
            } rows: {
                setRows(definition)
            }
        }
    }

    /// Set rows sit at the bottom. If the screen is too small, first the pictures go, then everything scrolls.
    private func fitted(
        @ViewBuilder _ controls: (_ isCompact: Bool) -> some View, @ViewBuilder rows: () -> some View
    ) -> some View {
        let rows = rows()
        return ViewThatFits(in: .vertical) {
            VStack(alignment: .leading, spacing: 16) {
                controls(false)
                Spacer(minLength: 0)
                rows
            }
            VStack(alignment: .leading, spacing: 12) {
                controls(true)
                Spacer(minLength: 0)
                rows
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    controls(true)
                    rows
                }
            }
            .scrollIndicators(.hidden)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func loadLabel(_ definition: ExerciseDefinition, addOn: Weight?) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            let isLong = currentLoad.number.count > 3
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(currentLoad.number)
                    .textStyle(isLong ? .numberHeroSmall : .numberHero)
                    .contentTransition(.numericText())
                Text(verbatim: "kg").textStyle(.number).foregroundStyle(Palette.steel)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            Text(definition.isAssisted ? localized("Help, less is stronger") : explanation)
                .textStyle(.body)
                .foregroundStyle(Palette.steel)
        }
    }

    private var repsPicker: some View {
        VStack(spacing: 4) {
            HStack {
                RoundStepButton(systemImage: "minus", label: Text("One rep less")) { reps = max(1, reps - 1) }
                Spacer(minLength: 0)
                Text(reps, format: .number).textStyle(.numberLarge).contentTransition(.numericText())
                Spacer(minLength: 0)
                RoundStepButton(systemImage: "plus", label: Text("One rep more")) { reps = min(99, reps + 1) }
            }
            Text("Reps").textStyle(.caption).foregroundStyle(Palette.steel)
        }
    }

    private var repsRow: some View {
        LoadStepper(
            label: "\(reps)", unit: localized("reps"),
            onLess: { reps = max(1, reps - 1) }, onMore: { reps = min(99, reps + 1) },
            lessLabel: Text("One rep less"), moreLabel: Text("One rep more"))
    }

    private func setRows(_ definition: ExerciseDefinition) -> some View {
        VStack(spacing: 8) {
            if let lastSession {
                row(Text("Last time"), summary(of: lastSession.sets, definition), isDone: false)
            }
            ForEach(0..<max(exercise.slot.sets, exercise.sets.count), id: \.self) { index in
                let set = exercise.sets.indices.contains(index) ? exercise.sets[index] : nil
                row(
                    Text("Set \(index + 1)"),
                    set.map { "\($0.load.number) × \($0.reps)" } ?? localized("open"), isDone: set != nil)
            }
            if let last = exercise.sets.last {
                Button("Undo last set") { undo(last) }
                    .textStyle(.headline)
                    .underline()
                    .buttonStyle(.plain)
                    .frame(maxWidth: .infinity, minHeight: Metrics.Height.touch, alignment: .trailing)
            }
        }
    }

    private func row(_ title: Text, _ value: String, isDone: Bool) -> some View {
        HStack {
            title.textStyle(.body)
            Spacer(minLength: 8)
            Text(value).textStyle(.headline).lineLimit(1).minimumScaleFactor(0.7)
        }
        // Without this, a crowded screen shrinks the numbers instead of leaving out a picture.
        .fixedSize(horizontal: false, vertical: true)
        .foregroundStyle(isDone ? Palette.card : Palette.steel)
        .accessibilityElement(children: .combine)
    }

    // MARK: - Bottom of the screen

    @ViewBuilder
    private func bottom(_ definition: ExerciseDefinition, _ loading: Loading) -> some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let left = secondsLeft(at: context.date)
            VStack(spacing: 12) {
                if left > 0 { RestClock(seconds: left) }
                if exercise.isDone {
                    if let next {
                        Button("Next: \(next.slot.name)") { onNext(next) }.buttonStyle(.training)
                    } else {
                        Button("Finish workout", action: onFinish).buttonStyle(.training)
                    }
                } else if left > 0 {
                    Button("Start set \(exercise.sets.count + 1)") {
                        RestAlarm.cancel()
                        onSkipRest()
                    }
                    .buttonStyle(.training)
                } else if isWarmingUp(loading) {
                    Button("Warmed up, go on") { warmUpStage += 1 }.buttonStyle(.training)
                } else {
                    Button("Set \(exercise.sets.count + 1) done") { log(definition) }.buttonStyle(.training)
                }
            }
            .sensoryFeedback(.warning, trigger: left == 0) { _, isOver in isOver && restStart != nil }
        }
    }

    private func secondsLeft(at date: Date) -> Int {
        guard let restStart else { return 0 }
        return max(0, Int((Double(model.restSeconds) - date.timeIntervalSince(restStart)).rounded(.up)))
    }

    private func isWarmingUp(_ loading: Loading) -> Bool {
        guard case .barbell(let bar, let plates) = loading.kind, exercise.sets.isEmpty else { return false }
        let stages = PlatePlanner(bar: bar, plates: plates).plan(for: plate)?.stages.count ?? 1
        return warmUpStage < stages - 1
    }

    private func missingMachine(_ definition: ExerciseDefinition) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("There is no machine for this in \(gym.name) yet. Add it once, then Encore remembers it. Or tap “Taken?” and do something else.")
                .textStyle(.body)
                .foregroundStyle(Palette.steel)
            Spacer()
            if let next {
                Button { onNext(next) } label: {
                    Text("Skip for now").frame(maxWidth: .infinity).darkChip()
                }
                .buttonStyle(.plain)
            }
            Button("Add machine") { newMachine = NewMachine(gym: gym, exercise: definition) }
                .buttonStyle(.training)
        }
        .sheet(item: $newMachine, onDismiss: useNewMachine) {
            MachineEditor(gym: $0.gym, exercise: $0.exercise).preferredColorScheme(.light)
        }
    }

    // MARK: - Actions

    private var currentLoad: Weight {
        guard hasAddOn, let addOn = machine?.addOn else { return plate }
        return plate + addOn
    }

    private var explanation: String {
        guard let plan else { return "" }
        // Without a history there is no suggestion to compare with.
        if plan.reason == .firstTime || currentLoad == plan.load { return plan.reason.explanation }
        return currentLoad > plan.load ? localized("Heavier than suggested") : localized("Lighter than suggested")
    }

    private func lastLoad(in loading: Loading) -> Weight? {
        guard let load = lastSession?.sets.map(\.load).max() else { return nil }
        return loading.plates.closest(notAbove: load)
    }

    private func summary(of sets: [SetRecord], _ definition: ExerciseDefinition) -> String {
        guard let load = sets.map(\.load).max() else { return "" }
        let reps = sets.filter { $0.load == load }.map { "\($0.reps)" }
        return "\(load.number) × \(reps.joined(separator: ", "))"
    }

    private func prepare(_ definition: ExerciseDefinition) {
        guard plan == nil else { return }
        let session = model.nextSession(
            of: definition, on: machine, in: gym, sets: exercise.slot.sets,
            reps: exercise.slot.minReps...exercise.slot.maxReps)
        plan = session
        lastSession = model.history(of: definition.id, on: machine).first
        // Coming back to a started exercise continues with the load that was used.
        use(exercise.sets.last?.load ?? session.load)
        reps = target(for: exercise.sets.count)
        if session.reason == .firstTime, definition.needsMachine, exercise.sets.isEmpty {
            openSession = model.history(of: definition.id, on: nil).first
        }
    }

    private func use(_ load: Weight) {
        guard let definition else { return }
        let loading = Loading(exercise: definition, machine: machine, equipment: gym.equipment)
        if case .stack(let addOn?) = loading.kind, !loading.plates.loads.contains(load),
            loading.plates.loads.contains(load - addOn) {
            hasAddOn = true
            plate = load - addOn
        } else {
            hasAddOn = false
            plate = loading.plates.closest(notAbove: load) ?? load
        }
    }

    private func target(for index: Int) -> Int {
        guard let targets = plan?.reps, !targets.isEmpty else { return exercise.slot.minReps }
        return targets[min(index, targets.count - 1)]
    }

    private func log(_ definition: ExerciseDefinition) {
        let done = exercise.sets.count + 1
        guard model.save({ try $0.logSet(SetRecord(load: currentLoad, reps: reps), in: exercise.slot) }) else { return }
        reps = target(for: done)
        if let turn {
            RestAlarm.scheduleTurn(turn, in: model.restSeconds)
        } else if done < exercise.slot.sets {
            RestAlarm.schedule(
                in: model.restSeconds, next: definition.localizedName,
                detail: "\(localized("Set \(done + 1)")), \(definition.label(for: currentLoad))")
        } else if let next {
            RestAlarm.schedule(
                in: model.restSeconds, next: next.slot.name,
                detail: targetLabel(sets: next.slot.sets, minReps: next.slot.minReps, maxReps: next.slot.maxReps))
        }
    }

    private func undo(_ entry: SetEntry) {
        guard model.save({ try $0.delete(entry) }) else { return }
        RestAlarm.cancel()
        use(entry.load)
        reps = entry.reps
    }

    private func useNewMachine() {
        let slot = exercise.slot
        guard let machine = model.setup.machines(for: slot.exerciseID, in: gym.id).first else { return }
        model.save { try $0.swap(slot, to: slot.exerciseID, machineID: machine.id) }
    }
}

extension ExerciseDefinition {
    fileprivate var usesBarOrDumbbells: Bool {
        [.barbell, .ezBar, .dumbbell].contains(equipment)
    }
}

/// Time left until the next set.
private struct RestClock: View {
    let seconds: Int

    var body: some View {
        HStack {
            Text("Rest").textStyle(.headline).foregroundStyle(Palette.steel)
            Spacer()
            Text(clockLabel(seconds)).textStyle(.numberLarge).monospacedDigit()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(Palette.raised, in: .rect(cornerRadius: Metrics.Radius.card))
        .accessibilityElement(children: .combine)
    }
}

/// A large number between minus and plus.
struct LoadStepper: View {
    let label: String
    let unit: String
    let onLess: () -> Void
    let onMore: () -> Void
    let lessLabel: Text
    let moreLabel: Text

    var body: some View {
        HStack {
            RoundStepButton(systemImage: "minus", label: lessLabel, action: onLess)
            Spacer(minLength: 0)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(label).textStyle(.numberLarge).contentTransition(.numericText())
                Text(unit).textStyle(.number).foregroundStyle(Palette.steel)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            Spacer(minLength: 0)
            RoundStepButton(systemImage: "plus", label: moreLabel, action: onMore)
        }
    }
}
