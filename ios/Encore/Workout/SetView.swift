import SwiftUI
import TrainingCore
import TrainingStore

/// One exercise during the workout. The picture shows what to set up, and everything to tap sits below it in one place
/// that never moves: the sets, one line for now, weight, repetitions, and the button.
struct SetView: View {
    @Environment(AppModel.self) private var model
    let exercise: WorkoutLog.Exercise
    let workout: Workout
    /// Everything done in turns, this one included.
    let group: [WorkoutLog.Exercise]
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
    /// Light sets before the first one. They stay visible afterwards.
    @State private var warmUps: [WarmUp.Stage] = []
    /// `nil` when it is time for the real sets.
    @State private var warmUpStage: Int?
    /// Whether the light sets were really done, so a bar has their plates on it already.
    @State private var isWarm = false
    /// A saved set that is being corrected, and what was picked before.
    @State private var edited: SetEntry?
    @State private var beforeEdit = SetRecord(load: .zero, reps: 8)
    /// One more set than planned.
    @State private var isEncore = false
    @State private var asksEffort = false
    @State private var newMachine: NewMachine?
    @State private var isShowingInfo = false
    @State private var isWritingNote = false
    /// Plates that fit the history better than the ones the machine has.
    @State private var stackSuggestion: StackPattern?
    /// Imported sets of this exercise that nobody assigned to a machine yet.
    @State private var openSession: PastSession?

    private var definition: ExerciseDefinition? { exercise.slot.exercise }
    private var machine: Machine? { model.setup.machines.first { $0.id == exercise.slot.machineID } }

    var body: some View {
        if let definition {
            VStack(alignment: .leading, spacing: 16) {
                header(definition)
                if group.count > 1 { PairBar(exercises: group, currentID: exercise.id) { model.focusID = $0.id } }
                if let note = model.setup.note(for: definition.id, in: workout), edited == nil {
                    NoteBar(note: note) { isWritingNote = true }
                }
                if definition.needsMachine, machine == nil {
                    missingMachine(definition)
                } else {
                    let loading = Loading(exercise: definition, machine: machine, equipment: gym.equipment)
                    Group {
                        if hasQuestion(definition) {
                            ViewThatFits(in: .vertical) {
                                questions(definition)
                                ScrollView { questions(definition) }.scrollIndicators(.hidden)
                            }
                        } else {
                            picture(definition, loading)
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    panel(definition, loading)
                }
            }
            .onAppear { prepare(definition) }
            .onChange(of: exercise.sets.count) { old, new in
                // The set may also come from the Lock Screen.
                if new > old {
                    model.hold = nil
                    nextSet()
                }
                warmUpStage = nil
                asksEffort = model.isLargeStepAhead(after: exercise, in: gym)
            }
            .onChange(of: currentLoad) { barChanged(definition) }
            .onChange(of: draft) { model.draft = draft }
            .sheet(isPresented: $isShowingInfo) { ExerciseInfo(exercise: definition).preferredColorScheme(.light) }
            .sheet(isPresented: $isWritingNote) { NoteSheet(exercise: definition, machine: machine) }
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
                Button { isWritingNote = true } label: {
                    HStack(spacing: 8) {
                        Text(place(definition)).lineLimit(1).minimumScaleFactor(0.8)
                        Image(systemName: "pencil").imageScale(.small)
                    }
                    .textStyle(.body)
                    .foregroundStyle(Palette.steel)
                    // Easy to hit without moving anything apart.
                    .padding(.vertical, 12)
                    .contentShape(.rect)
                    .padding(.vertical, -12)
                }
                .buttonStyle(.plain)
                .disabled(edited != nil)
                .accessibilityHint(Text("Settings and notes"))
                .accessibilityIdentifier("place")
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
        if definition.isAssisted { return localized("Help, less is stronger") }
        if group.count > 1 {
            let order = exercise.id != group.last?.id
                ? localized("Both first, then rest") : localized("Then rest, then \(group[0].slot.name)")
            return [machine?.setup ?? "", order].filter { !$0.isEmpty }.joined(separator: ". ")
        }
        let name = plan?.reason == .firstTime && definition.needsMachine ? localized("First time here") : machine?.name
        let place = [name, machine?.setup].compactMap(\.self).filter { !$0.isEmpty && $0 != definition.localizedName }
        if !place.isEmpty { return place.joined(separator: ". ") }
        if definition.isTimed { return localized("Hold it as long as it stays clean") }
        if definition.isOneSided { return localized("One side after the other, both are one set") }
        if let machine, !machine.usesPlates, machine.unit != .current {
            let heavy = machine.unit.weight(100)
            return localized(
                "Labelled in \(machine.unit.name), \(heavy.formatted(in: machine.unit)) are \(heavy.rough(in: .current))")
        }
        return localized("For \(exercise.slot.minReps) to \(exercise.slot.maxReps) reps")
    }

    private func figure(_ definition: ExerciseDefinition) -> some View {
        Button { isShowingInfo = true } label: {
            ExerciseFigure(exerciseID: definition.id, isOnDark: true, isMoving: true)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("About this exercise"))
    }

    // MARK: - Questions before the first set

    private func hasQuestion(_ definition: ExerciseDefinition) -> Bool {
        openSession != nil || asksForCheck(definition)
    }

    /// They take the place of the picture, so the controls stay where they are.
    private func questions(_ definition: ExerciseDefinition) -> some View {
        VStack(spacing: 12) {
            if let openSession, let machine { claimCard(openSession, definition, machine) }
            if asksForCheck(definition) {
                EquipmentCheck(
                    exercise: definition, machine: machine, gym: gym, suggestion: stackSuggestion, onMissing: onSwap
                ) {
                    plan = nil
                    prepare(definition)
                }
            }
        }
    }

    private func claimCard(_ session: PastSession, _ definition: ExerciseDefinition, _ machine: Machine) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            TwoLineLabelOnDark(
                title: Text("Was it this machine?"),
                detail: Text("\(summary(of: session.sets, definition, machine.unit)) on \(session.date.shortDay)"))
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

    // MARK: - The picture

    @ViewBuilder
    private func picture(_ definition: ExerciseDefinition, _ loading: Loading) -> some View {
        let warmUp = currentWarmUp
        // While warming up, the pin shows the light set. The real one is not touched.
        let plate = Binding { warmUp?.load ?? self.plate } set: { self.plate = $0 }
        let last = warmUp == nil ? lastLoad(in: loading) : loading.plates.closest(notAbove: self.plate)
        let canChange = warmUp == nil && !isFinished
        if let hold {
            HoldClock(hold: hold, goal: reps)
        } else {
            switch loading.kind {
            case .stack(let addOn):
                HStack(spacing: 20) {
                    StackPicker(loads: loading.plates.loads, unit: loading.unit, selection: plate, last: last).allowsHitTesting(canChange)
                    VStack(spacing: 12) {
                        figure(definition).frame(maxWidth: .infinity, maxHeight: 180)
                        if let addOn {
                            Button { hasAddOn.toggle() } label: {
                                Text("Extra \(addOn.formatted(in: loading.unit))").darkChip(isOn: hasAddOn)
                            }
                            .buttonStyle(.plain)
                            .disabled(!canChange)
                            .accessibilityAddTraits(hasAddOn ? .isSelected : [])
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            case .dumbbells:
                fitted {
                    DumbbellPicker(loads: loading.plates.loads, unit: loading.unit, selection: plate, last: last, isCompact: $0)
                        .allowsHitTesting(canChange)
                }
            case .plates(let load):
                let stages = load.stages(for: self.plate)
                let shown = warmUpStage.map { min($0, stages.count - 1) } ?? stages.count - 1
                fitted {
                    BarbellPicture(
                        load: load, stages: stages, shown: shown,
                        firstNew: !exercise.sets.isEmpty ? nil : isWarm || warmUpStage != nil ? shown : 0, isCompact: $0
                    ) { figure(definition) }
                }
            case .bodyWeight:
                fitted { BodyWeightPicker(exerciseID: definition.id, load: plate, isCompact: $0).allowsHitTesting(canChange) }
            }
        }
    }

    /// On a small screen the picture gets smaller, the controls never do.
    private func fitted(@ViewBuilder _ picture: (_ isCompact: Bool) -> some View) -> some View {
        ViewThatFits(in: .vertical) {
            picture(false)
            picture(true)
            ScrollView { picture(true) }.scrollIndicators(.hidden)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Everything to tap

    private func panel(_ definition: ExerciseDefinition, _ loading: Loading) -> some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let left = secondsLeft(at: context.date)
            let asks = edited == nil && (asksFirstEffort || isFinished && asksEffort)
            VStack(spacing: 12) {
                // The question covers both lines, so nothing below it moves.
                VStack(spacing: 8) {
                    SetStrip(fields: fields(definition, loading.unit))
                    note(definition, loading, secondsLeft: left)
                }
                .opacity(asks ? 0 : 1)
                .accessibilityHidden(asks)
                .overlay {
                    if asks {
                        EffortCard { effort in
                            if asksFirstEffort {
                                answer(effort, loading)
                            } else if model.save({ try $0.setEffort(effort, of: exercise.slot) }) {
                                asksEffort = false
                            }
                        }
                    }
                }
                steppers(definition, loading)
                buttons(definition, loading, isResting: left > 0)
            }
            .sensoryFeedback(.warning, trigger: left == 0) { _, isOver in isOver && rest != nil }
        }
    }

    private func fields(_ definition: ExerciseDefinition, _ unit: WeightUnit) -> [SetStrip.Field] {
        let light = warmUps.enumerated().map { index, stage in
            SetStrip.Field(
                id: "warm-\(index + 1)", title: localized("Warm \(index + 1)"),
                value: setLabel(SetRecord(load: stage.load, reps: stage.reps), of: definition, in: unit),
                state: index == warmUpStage ? .current : index < warmUpStage ?? (isWarm ? warmUps.count : 0) ? .done : .open,
                hint: localized("Warm up with this"),
                onTap: exercise.sets.isEmpty ? { (warmUpStage, isWarm) = (index, false) } : nil)
        }
        let planned = exercise.slot.sets
        let work = edited == nil ? currentLoad : beforeEdit.load
        let real = (0..<max(planned, exercise.sets.count + (isEncore ? 1 : 0))).map { index in
            let title = index < planned ? localized("Set \(index + 1)") : localized("Encore")
            if exercise.sets.indices.contains(index) {
                let set = exercise.sets[index]
                let isEdited = edited?.id == set.id
                let record = isEdited ? SetRecord(load: currentLoad, reps: reps) : set.record
                return SetStrip.Field(
                    id: "set-\(index + 1)", title: title, value: setLabel(record, of: definition, in: unit),
                    state: isEdited ? .current : .done, hint: localized("Change set \(index + 1)"), onTap: { edit(set) })
            }
            let isNext = index == exercise.sets.count && edited == nil && warmUpStage == nil
            let record = SetRecord(load: work, reps: isNext ? reps : target(for: index))
            return SetStrip.Field(
                id: "open-\(index + 1)", title: title, value: setLabel(record, of: definition, in: unit),
                state: isNext ? .current : .open)
        }
        return light + real
    }

    @ViewBuilder
    private func note(_ definition: ExerciseDefinition, _ loading: Loading, secondsLeft: Int) -> some View {
        if let edited {
            TextNote(
                title: localized("Saved: \(setLabel(edited.record, of: definition, in: loading.unit))"),
                detail: localized("Suggestions follow along"), action: localized("Delete")
            ) { delete(edited) }
        } else if secondsLeft > 0 {
            RestNote(seconds: secondsLeft, next: afterRest, onMore: model.extendRest)
        } else if isFinished {
            TextNote(title: localized("\(exercise.sets.count) sets done"), detail: afterRest)
        } else if warmUpStage != nil {
            TextNote(
                title: localized("Take it easy"), detail: localized("No rest after it"), action: localized("I am warm already")
            ) { endWarmUp(isWarm: false) }
        } else if isEncore {
            TextNote(title: localized("Encore"), detail: localized("One more on top"))
        } else if let goal = goal(definition, loading.unit) {
            GoalNote(goal: goal, onReset: plan.map { $0.load != currentLoad } == true ? { plan.map { use($0.load) } } : nil)
        } else if let lastSession, plan?.reason == .lastTime {
            TextNote(title: summary(of: lastSession.sets, definition, loading.unit), detail: localized("Last time"))
        } else {
            TextNote(title: explanation(loading), detail: firstHint)
        }
    }

    private var afterRest: String {
        if !isFinished { return isEncore ? localized("Then the encore") : localized("Then set \(exercise.sets.count + 1)") }
        return next.map { localized("Then \($0.slot.name)") }
            ?? (workout.planDayID == nil ? localized("Then you choose what comes next") : localized("That was the last one"))
    }

    /// Last time and today, for the set that is next.
    private func goal(_ definition: ExerciseDefinition, _ unit: WeightUnit) -> GoalNote.Goal? {
        guard let plan, plan.reason != .firstTime, plan.reason != .lastTime, let sets = lastSession?.sets, let final = sets.last
        else { return nil }
        let index = exercise.sets.count
        let last = sets.indices.contains(index) ? sets[index] : final
        let today = SetRecord(load: plan.load, reps: target(for: index))
        let isOwn = currentLoad != plan.load
        return GoalNote.Goal(
            last: setLabel(last, of: definition, in: unit), today: setLabel(today, of: definition, in: unit),
            gain: isOwn ? localized("Your weight today") : gain(from: last, to: today, unit) + (definition.isTimed ? " s" : ""),
            reason: isOwn
                ? localized("Tap for \(plan.load.formatted(in: unit))")
                : definition.isTimed && plan.reason == .moreReps ? localized("Hold longer") : plan.reason.brief)
    }

    private func gain(from last: SetRecord, to today: SetRecord, _ unit: WeightUnit) -> String {
        if today.load != last.load {
            let step = today.load - last.load
            return (step > .zero ? "+" : "") + step.formatted(in: unit)
        }
        return today.reps == last.reps ? "=" : today.reps > last.reps ? "+\(today.reps - last.reps)" : "−\(last.reps - today.reps)"
    }

    private func steppers(_ definition: ExerciseDefinition, _ loading: Loading) -> some View {
        let warmUp = currentWarmUp
        let load = warmUp?.load ?? currentLoad
        return VStack(spacing: 8) {
            LoadStepper(
                label: (definition.movesBodyWeight && load > .zero ? "+" : "") + load.number(in: loading.unit),
                unit: loading.unit.label,
                onLess: { use(loading.ladder.previous(before: currentLoad) ?? currentLoad) },
                onMore: { use(loading.ladder.next(after: currentLoad) ?? currentLoad) },
                lessLabel: Text("Lighter"), moreLabel: Text("Heavier"))
            LoadStepper(
                label: "\(warmUp?.reps ?? reps)", unit: definition.countUnit,
                onLess: { reps = definition.count(before: reps) }, onMore: { reps = definition.count(after: reps) },
                lessLabel: definition.isTimed ? Text("Shorter") : Text("One rep less"),
                moreLabel: definition.isTimed ? Text("Longer") : Text("One rep more"))
        }
        // A warm-up does not need to be exact, and after the last set there is nothing to choose.
        .disabled(warmUp != nil || isFinished || hold != nil)
        .opacity(isFinished ? 0.4 : 1)
    }

    @ViewBuilder
    private func buttons(_ definition: ExerciseDefinition, _ loading: Loading, isResting: Bool) -> some View {
        if let edited {
            HStack(spacing: 8) {
                Button("Cancel", action: stopEditing).buttonStyle(.outlinedOnDark).frame(width: Metrics.menuWidth)
                Button("Save set \(number(of: edited))") { save(edited) }.buttonStyle(.training)
            }
        } else if let stage = warmUpStage {
            Button("Warmed up, go on") {
                if stage + 1 < warmUps.count { warmUpStage = stage + 1 } else { endWarmUp(isWarm: true) }
            }
            .buttonStyle(.training)
        } else if isFinished {
            HStack(spacing: 8) {
                Button("Encore") {
                    isEncore = true
                    nextSet()
                }
                .buttonStyle(.outlinedOnDark)
                .frame(width: Metrics.menuWidth)
                if let next {
                    Button("Next: \(next.slot.name)") { model.focusID = next.id }.buttonStyle(.training)
                } else if workout.planDayID == nil {
                    Button("Next exercise") { model.focusID = nil }.buttonStyle(.training)
                } else {
                    Button("Finish workout", action: onFinish).buttonStyle(.training)
                }
            }
        } else if isResting || asksFirstEffort {
            Button(isEncore ? "Start the encore" : "Start set \(exercise.sets.count + 1)") {
                if asksFirstEffort { answer(.right, loading) }
                model.endRest()
            }
            .buttonStyle(.training)
        } else if let hold {
            Button("Done") { finish(hold) }.buttonStyle(.training)
        } else if definition.isTimed {
            Button("Go") { model.hold = Hold(slotID: exercise.id, startedAt: .now) }.buttonStyle(.training)
        } else {
            Button(isEncore ? "Encore done" : "Set \(exercise.sets.count + 1) done", action: log).buttonStyle(.training)
        }
    }

    private func secondsLeft(at date: Date) -> Int {
        rest.map { max(0, Int($0.upperBound.timeIntervalSince(date).rounded(.up))) } ?? 0
    }

    // MARK: - Warming up

    private var currentWarmUp: WarmUp.Stage? {
        warmUpStage.flatMap { warmUps.indices.contains($0) ? warmUps[$0] : nil }
    }

    /// Light sets on machines and with dumbbells. A bar gets its plates step by step instead.
    private func planWarmUp(_ definition: ExerciseDefinition) {
        guard let plan, exercise.sets.isEmpty, !definition.isTimed else { return warmUps = [] }
        let loading = Loading(exercise: definition, machine: machine, equipment: gym.equipment)
        switch loading.kind {
        case .bodyWeight:
            warmUps = []
        case .plates(let load):
            warmUps = zip(load.stages(for: plate).dropLast(), WarmUp.reps).map { WarmUp.Stage(load: $0.total, reps: $1) }
        case .stack, .dumbbells:
            // The first weight on a new machine is a light one anyway.
            guard plan.reason != .firstTime, model.needsWarmUp(exercise) else { return warmUps = [] }
            warmUps = WarmUp.stages(for: currentLoad, on: loading.plates)
        }
    }

    /// Another load needs other plates, also for the light sets.
    private func barChanged(_ definition: ExerciseDefinition) {
        guard definition.usesBar || machine?.usesPlates == true, exercise.sets.isEmpty, warmUpStage == nil else { return }
        isWarm = false
        planWarmUp(definition)
    }

    private func endWarmUp(isWarm: Bool) {
        (warmUpStage, self.isWarm) = (nil, isWarm)
        model.warmedUp.insert(exercise.id)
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
        guard exercise.sets.isEmpty, openSession == nil else { return false }
        return stackSuggestion != nil || plan?.reason == .firstTime && EquipmentCheck.isNeeded(for: definition, on: machine, in: gym)
    }

    private var isFinished: Bool { exercise.isDone && !isEncore }

    /// The clock of a held exercise, if it runs.
    private var hold: Hold? { model.hold.flatMap { $0.slotID == exercise.id && edited == nil ? $0 : nil } }

    /// For the first time, when there is nothing to compare with.
    private func explanation(_ loading: Loading) -> String {
        guard let plan else { return "" }
        if let firstEffort, exercise.sets.count == 1, currentLoad == firstEffort.nextLoad(after: exercise.sets[0].load, on: loading.ladder) {
            switch firstEffort {
            case .easy: return localized("Set 2, a bit heavier")
            case .right: return localized("Set 2, the same again")
            case .hard: return localized("Set 2, a bit lighter")
            }
        }
        return plan.reason.explanation
    }

    private var firstHint: String {
        if exercise.sets.isEmpty, exercise.slot.sets > 1, currentLoad != .zero { return localized("Encore asks after the first set") }
        return exercise.slot.target
    }

    private func lastLoad(in loading: Loading) -> Weight? {
        guard let load = lastSession?.sets.map(\.load).max() else { return nil }
        return loading.plates.closest(notAbove: load)
    }

    private func summary(of sets: [SetRecord], _ definition: ExerciseDefinition, _ unit: WeightUnit) -> String {
        guard let load = sets.map(\.load).max() else { return "" }
        return setLabel(load, counts: sets.filter { $0.load == load }.map(\.reps), of: definition, in: unit)
    }

    private func prepare(_ definition: ExerciseDefinition) {
        guard plan == nil else { return }
        let session = model.nextSession(
            of: definition, on: machine, in: gym, sets: exercise.slot.sets,
            reps: exercise.slot.minReps...exercise.slot.maxReps)
        plan = session
        stackSuggestion = machine.flatMap(model.stackSuggestion)
        lastSession = model.history(of: definition.id, on: machine).first
        // Coming back to a started exercise continues with the load that was used.
        let loading = Loading(exercise: definition, machine: machine, equipment: gym.equipment)
        let afterFirst = exercise.sets.count == 1 ? firstEffort?.nextLoad(after: exercise.sets[0].load, on: loading.ladder) : nil
        use(afterFirst ?? exercise.sets.last?.load ?? session.load)
        nextSet()
        planWarmUp(definition)
        // Whoever starts with a bar or is warm already can still tap a light set.
        let needsWarmUp = session.reason != .firstTime && model.needsWarmUp(exercise)
        warmUpStage = needsWarmUp && !warmUps.isEmpty ? 0 : nil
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

    /// Counts what was really held. Whoever stops while getting ready has not started yet.
    private func finish(_ hold: Hold) {
        let seconds = hold.seconds(at: .now)
        model.hold = nil
        guard seconds > 0 else { return }
        let goal = reps
        reps = seconds
        log()
        if isFinished { reps = goal }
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
    /// One repetition, or five seconds.
    func count(after count: Int) -> Int {
        isTimed ? min(HoldAdvisor.longest, (count / HoldAdvisor.step + 1) * HoldAdvisor.step) : min(99, count + 1)
    }

    func count(before count: Int) -> Int {
        isTimed ? max(HoldAdvisor.step, (count - 1) / HoldAdvisor.step * HoldAdvisor.step) : max(1, count - 1)
    }

    fileprivate var usesBarOrDumbbells: Bool {
        usesBar || equipment == .dumbbell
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
                Text(unit).textStyle(.number).foregroundStyle(Palette.steel)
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
