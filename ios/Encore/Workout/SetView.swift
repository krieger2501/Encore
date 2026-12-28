import SwiftUI
import TrainingCore
import TrainingStore

/// One exercise during the workout: load, repetitions, and the button that saves the set.
struct SetView: View {
    @Environment(AppModel.self) private var model
    let exercise: WorkoutLog.Exercise
    /// Exercises done in turns with this one.
    let partners: [WorkoutLog.Exercise]
    let gym: Gym
    let next: WorkoutLog.Exercise?
    /// The rest after the last set of the workout, unless the user ended it.
    let rest: ClosedRange<Date>?
    let onSwap: () -> Void
    let onFinish: () -> Void

    /// Load without the add-on weight.
    @State private var plate = Weight.zero
    @State private var hasAddOn = false
    @State private var reps = 8
    @State private var plan: SessionPlanner.Session?
    @State private var lastSession: PastSession?
    @State private var warmUpStage = 0
    /// A saved set that is being corrected, and what was picked before.
    @State private var edited: SetEntry?
    @State private var beforeEdit = SetRecord(load: .zero, reps: 8)
    /// One more set than planned.
    @State private var isEncore = false
    @State private var asksEffort = false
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
                    if asksForCheck(definition) {
                        EquipmentCheck(exercise: definition, machine: machine, gym: gym, onMissing: onSwap) {
                            plan = nil
                            prepare(definition)
                        }
                    }
                    if let stages = warmUp(loading) {
                        StageCards(
                            warmUps: stages.map { "\($0.load.number) × \($0.reps)" }, work: currentLoad.formatted,
                            selection: Binding { warmUpStage } set: { setWarmUp($0, of: stages.count) })
                    }
                    picker(definition, loading)
                    bottom(definition, loading)
                }
            }
            .onAppear { prepare(definition) }
            .onChange(of: exercise.sets.count) { old, new in
                // The set may also come from the Lock Screen.
                if new > old { nextSet() }
                asksEffort = model.isLargeStepAhead(after: exercise, in: gym)
            }
            .onChange(of: draft) { model.draft = draft }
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
                Text(place(definition))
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

    private func place(_ definition: ExerciseDefinition) -> String {
        if let edited { return localized("Change set \(number(of: edited))") }
        let name = plan?.reason == .firstTime && definition.needsMachine ? localized("First time here") : machine?.name
        let place = [name, machine?.setup].compactMap(\.self).filter { !$0.isEmpty && $0 != definition.localizedName }
        return place.isEmpty ? definition.equipment.name : place.joined(separator: ", ")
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
        let stage = warmUp(loading).map { $0[warmUpStage] }
        // While warming up, the pin shows the light set. The real one is not touched.
        let plate = stage.map { stage in Binding { stage.load } set: { _ in } } ?? $plate
        let working = stage == nil ? nil : loading.plates.closest(notAbove: self.plate)
        switch loading.kind {
        case .stack(let addOn):
            HStack(alignment: .top, spacing: 20) {
                StackPicker(loads: loading.plates.loads, selection: plate, last: working ?? lastLoad(in: loading))
                    .allowsHitTesting(stage == nil)
                fitted { isCompact in
                    loadLabel(definition, stage?.load ?? currentLoad)
                    if let stage { warmUpReps(stage) } else { repsPicker }
                    if let addOn, stage == nil {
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
                    loads: loading.plates.loads, selection: plate, last: working ?? lastLoad(in: loading), isCompact: isCompact)
                    .allowsHitTesting(stage == nil)
                Text(explanation).textStyle(.body).foregroundStyle(Palette.steel).frame(maxWidth: .infinity)
                if let stage {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(stage.load.number).textStyle(.numberLarge)
                        Text(verbatim: "kg").textStyle(.number).foregroundStyle(Palette.steel)
                    }
                    .frame(maxWidth: .infinity)
                    warmUpReps(stage)
                } else {
                    LoadStepper(
                        label: self.plate.number, unit: "kg",
                        onLess: { self.plate = loading.ladder.previous(before: self.plate) ?? self.plate },
                        onMore: { self.plate = loading.ladder.next(after: self.plate) ?? self.plate },
                        lessLabel: Text("Lighter"), moreLabel: Text("Heavier"))
                    repsRow
                }
            } rows: {
                setRows(definition)
            }
        case .barbell(let bar, let plates):
            fitted { isCompact in
                BarbellPicker(
                    bar: bar, plates: plates, ladder: loading.ladder, load: plate, stage: $warmUpStage,
                    showsWarmUp: exercise.sets.isEmpty, isCompact: isCompact)
                repsRow
            } rows: {
                setRows(definition)
            }
        case .bodyWeight:
            fitted { isCompact in
                BodyWeightPicker(
                    exerciseID: definition.id, ladder: loading.ladder, explanation: explanation, load: plate,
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

    /// No buttons here, a warm-up does not need to be exact.
    private func warmUpReps(_ stage: WarmUp.Stage) -> some View {
        VStack(spacing: 4) {
            Text(stage.reps, format: .number).textStyle(.numberLarge).contentTransition(.numericText())
            Text("Reps").textStyle(.caption).foregroundStyle(Palette.steel)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    private func loadLabel(_ definition: ExerciseDefinition, _ load: Weight) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            let isLong = load.number.count > 3
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(load.number)
                    .textStyle(isLong ? .numberHeroSmall : .numberHero)
                    .contentTransition(.numericText())
                Text(verbatim: "kg").textStyle(.number).foregroundStyle(Palette.steel)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            Text(definition.isAssisted && edited == nil && firstEffort == nil ? localized("Help, less is stronger") : explanation)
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
        VStack(spacing: 0) {
            if let lastSession {
                row(Text("Last time"), summary(of: lastSession.sets, definition), isDone: false)
            }
            ForEach(0..<max(exercise.slot.sets, exercise.sets.count + (isEncore ? 1 : 0)), id: \.self) { index in
                let title = index < exercise.slot.sets ? Text("Set \(index + 1)") : Text("Encore")
                if exercise.sets.indices.contains(index) {
                    let set = exercise.sets[index]
                    Button { edit(set) } label: { doneRow(title, set, definition) }
                        .buttonStyle(.plain)
                        .accessibilityHint(Text("Change set \(index + 1)"))
                        .accessibilityIdentifier("set-\(index + 1)")
                } else {
                    row(title, localized("open"), isDone: false)
                }
            }
            if let edited {
                Button("Delete set") { delete(edited) }
                    .textStyle(.headline)
                    .underline()
                    .buttonStyle(.plain)
                    .frame(maxWidth: .infinity, minHeight: Metrics.Height.touch, alignment: .trailing)
            }
        }
    }

    private func doneRow(_ title: Text, _ set: SetEntry, _ definition: ExerciseDefinition) -> some View {
        let isEdited = edited?.id == set.id
        let record = isEdited ? SetRecord(load: currentLoad, reps: reps) : set.record
        return HStack(spacing: 8) {
            row(title, setLabel(record, of: definition), isDone: true)
            if !isEdited { Image(systemName: "pencil").textStyle(.caption).accessibilityHidden(true) }
        }
        .padding(.horizontal, isEdited ? 8 : 0)
        .background {
            if isEdited {
                RoundedRectangle(cornerRadius: Metrics.Radius.control)
                    .fill(Palette.raised)
                    .strokeBorder(Palette.card, lineWidth: Metrics.selectionLine)
            }
        }
        .padding(.horizontal, isEdited ? -8 : 0)
        .contentShape(.rect)
    }

    private func row(_ title: Text, _ value: String, isDone: Bool) -> some View {
        HStack {
            title.textStyle(.body)
            Spacer(minLength: 8)
            Text(value).textStyle(.headline).lineLimit(1).minimumScaleFactor(0.7)
        }
        // Without this, a crowded screen shrinks the numbers instead of leaving out a picture.
        .fixedSize(horizontal: false, vertical: true)
        // Rows of finished sets are buttons.
        .padding(.vertical, 6)
        .foregroundStyle(isDone ? Palette.card : Palette.steel)
        .accessibilityElement(children: .combine)
    }

    // MARK: - Bottom of the screen

    @ViewBuilder
    private func bottom(_ definition: ExerciseDefinition, _ loading: Loading) -> some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let left = secondsLeft(at: context.date)
            VStack(spacing: 12) {
                if let edited {
                    HStack(spacing: 8) {
                        Button("Cancel", action: stopEditing).buttonStyle(.outlinedOnDark).frame(width: Metrics.menuWidth)
                        Button("Save set \(number(of: edited))") { save(edited) }.buttonStyle(.training)
                    }
                } else if let stages = warmUp(loading) {
                    Button("I am warm already") { setWarmUp(stages.count, of: stages.count) }
                        .textStyle(.headline)
                        .underline()
                        .buttonStyle(.plain)
                        .frame(minHeight: Metrics.Height.touch)
                    Button("Warmed up, go on") { setWarmUp(warmUpStage + 1, of: stages.count) }.buttonStyle(.training)
                } else if exercise.isDone, !isEncore {
                    if asksEffort {
                        EffortCard { effort in
                            if model.save({ try $0.setEffort(effort, of: exercise.slot) }) { asksEffort = false }
                        }
                    } else if left > 0 {
                        RestClock(seconds: left, onMore: model.extendRest)
                    }
                    HStack(spacing: 8) {
                        Button("Encore") {
                            isEncore = true
                            nextSet()
                        }
                        .buttonStyle(.outlinedOnDark)
                        .frame(width: Metrics.menuWidth)
                        if let next {
                            Button("Next: \(next.slot.name)") { model.focusID = next.id }.buttonStyle(.training)
                        } else {
                            Button("Finish workout", action: onFinish).buttonStyle(.training)
                        }
                    }
                } else if left > 0 || asksFirstEffort {
                    if asksFirstEffort {
                        EffortCard { answer($0, loading) }
                    } else {
                        RestClock(seconds: left, onMore: model.extendRest)
                    }
                    Button(isEncore ? "Start the encore" : "Start set \(exercise.sets.count + 1)") {
                        if asksFirstEffort { answer(.right, loading) }
                        model.endRest()
                    }
                    .buttonStyle(.training)
                } else if isWarmingUp(loading) {
                    Button("Warmed up, go on") { warmUpStage += 1 }.buttonStyle(.training)
                } else {
                    Button(isEncore ? "Encore done" : "Set \(exercise.sets.count + 1) done", action: log).buttonStyle(.training)
                }
            }
            .sensoryFeedback(.warning, trigger: left == 0) { _, isOver in isOver && rest != nil }
        }
    }

    private func secondsLeft(at date: Date) -> Int {
        rest.map { max(0, Int($0.upperBound.timeIntervalSince(date).rounded(.up))) } ?? 0
    }

    /// Light sets on machines and with dumbbells. A bar has its own way there, with the plates to put on.
    private func warmUp(_ loading: Loading) -> [WarmUp.Stage]? {
        switch loading.kind {
        case .barbell, .bodyWeight: return nil
        case .stack, .dumbbells: break
        }
        // The first weight on a new machine is a light one anyway.
        guard let plan, plan.reason != .firstTime, model.needsWarmUp(exercise) else { return nil }
        let stages = WarmUp.stages(for: currentLoad, on: loading.plates)
        return stages.indices.contains(warmUpStage) ? stages : nil
    }

    private func setWarmUp(_ stage: Int, of count: Int) {
        warmUpStage = stage
        if stage >= count { model.warmedUp.insert(exercise.id) }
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
                Button { model.focusID = next.id } label: {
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

    private var draft: SetDraft? {
        // Not while a saved set is on the screen.
        guard plan != nil, edited == nil, !exercise.isDone || isEncore else { return nil }
        return SetDraft(slotID: exercise.id, record: SetRecord(load: currentLoad, reps: reps))
    }

    private var firstEffort: Effort? { model.firstEfforts[exercise.id] }

    /// Nobody knows a new machine. After the first set one question finds the right weight.
    private var asksFirstEffort: Bool {
        plan?.reason == .firstTime && exercise.sets.count == 1 && !exercise.isDone && firstEffort == nil
            && exercise.sets[0].load != .zero
    }

    /// Before the first set. Whoever has a history here knows the weights.
    private func asksForCheck(_ definition: ExerciseDefinition) -> Bool {
        exercise.sets.isEmpty && openSession == nil && plan?.reason == .firstTime
            && EquipmentCheck.isNeeded(for: definition, on: machine, in: gym)
    }

    private var explanation: String {
        guard let plan, let definition else { return "" }
        if let edited { return localized("Saved: \(setLabel(edited.record, of: definition))") }
        let loading = Loading(exercise: definition, machine: machine, equipment: gym.equipment)
        if warmUp(loading) != nil { return localized("Easy, no rest after it") }
        if isEncore { return localized("One more on top") }
        if exercise.isDone { return localized("\(exercise.sets.count) sets done") }
        if let firstEffort, exercise.sets.count == 1, currentLoad == firstEffort.nextLoad(after: exercise.sets[0].load, on: loading.ladder) {
            switch firstEffort {
            case .easy: return localized("Set 2, a bit heavier")
            case .right: return localized("Set 2, the same again")
            case .hard: return localized("Set 2, a bit lighter")
            }
        }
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
        let loading = Loading(exercise: definition, machine: machine, equipment: gym.equipment)
        let afterFirst = exercise.sets.count == 1 ? firstEffort?.nextLoad(after: exercise.sets[0].load, on: loading.ladder) : nil
        use(afterFirst ?? exercise.sets.last?.load ?? session.load)
        nextSet()
        asksEffort = model.isLargeStepAhead(after: exercise, in: gym)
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

    private func number(of set: SetEntry) -> Int {
        (exercise.sets.firstIndex { $0.id == set.id } ?? 0) + 1
    }

    private func nextSet() {
        reps = target(for: exercise.sets.count)
    }

    private func log() {
        withAnimation(.snappy) {
            if model.logSet(SetRecord(load: currentLoad, reps: reps), in: exercise.slot) { isEncore = false }
        }
    }

    private func answer(_ effort: Effort, _ loading: Loading) {
        guard let last = exercise.sets.last else { return }
        model.firstEfforts[exercise.id] = effort
        withAnimation(.snappy) { use(effort.nextLoad(after: last.load, on: loading.ladder)) }
    }

    // MARK: - Correcting a set

    private func edit(_ set: SetEntry) {
        if edited == nil { beforeEdit = SetRecord(load: currentLoad, reps: reps) }
        edited = set
        use(set.load)
        reps = set.reps
    }

    private func stopEditing() {
        edited = nil
        use(beforeEdit.load)
        reps = beforeEdit.reps
    }

    private func save(_ set: SetEntry) {
        var set = set
        (set.load, set.reps) = (currentLoad, reps)
        if model.save({ try $0.update(set) }) { stopEditing() }
    }

    /// The deleted set is next, with what it had.
    private func delete(_ set: SetEntry) {
        guard model.save({ try $0.delete(set) }) else { return }
        edited = nil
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
    let onMore: () -> Void

    var body: some View {
        HStack {
            Text("Rest").textStyle(.headline).foregroundStyle(Palette.steel)
            Spacer()
            Text(clockLabel(seconds)).textStyle(.numberLarge).monospacedDigit()
            Button(action: onMore) {
                Text("+30 s")
                    .textStyle(.headline)
                    .padding(.horizontal, 12)
                    .frame(minHeight: Metrics.Height.stepper)
                    .background(Palette.ink, in: .rect(cornerRadius: Metrics.Radius.group))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("Rest 30 seconds longer"))
        }
        .padding(.leading, 16)
        .padding(.trailing, 8)
        .padding(.vertical, 8)
        .background(Palette.raised, in: .rect(cornerRadius: Metrics.Radius.card))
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
