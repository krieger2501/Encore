import SwiftUI
import TrainingCore
import TrainingStore

/// Goal, plan and gym, then training starts. Weights and machines can wait until somebody stands in front of them.
/// Nothing is saved until the end.
struct SetupGuide: View {
    enum Mode {
        case firstLaunch
        /// Opened again from the settings.
        case again
        /// Only gym and equipment.
        case newGym
    }

    private enum Step {
        case welcome, aim, plan, gym
        /// Only for those who want to have a look right away.
        case weights, machines
    }

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let mode: Mode

    @State private var stepIndex = 0
    /// A look at the equipment on the side of the way.
    @State private var detail: Step?
    @State private var draft = SetupDraft()
    /// The second gym is saved, one question is left.
    @State private var isOfferingDetection = false

    private var steps: [Step] {
        switch mode {
        case .firstLaunch: [.welcome, .aim, .plan, .gym]
        case .again: [.plan, .gym]
        case .newGym: plannedMachines.isEmpty ? [.gym] : [.gym, .machines]
        }
    }

    private var step: Step { detail ?? steps[min(stepIndex, steps.count - 1)] }
    private var isLast: Bool { stepIndex == steps.count - 1 }

    var body: some View {
        if isOfferingDetection { DetectionOffer { dismiss() } } else { guide }
    }

    private var guide: some View {
        VStack(spacing: 0) {
            if step == .welcome {
                WelcomeStep().padding(.horizontal, Metrics.screenMargin).padding(.vertical, 12)
            } else {
                topBar
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        switch step {
                        case .welcome: EmptyView()
                        case .aim: AimStep(phase: $draft.phase)
                        case .plan: PlanStep(draft: $draft, canKeepPlan: !model.setup.days.isEmpty, savedDays: savedDays)
                        case .gym:
                            GymStep(draft: $draft)
                            sideways
                        case .weights: WeightsStep(draft: $draft)
                        case .machines: PlanMachinesStep(draft: $draft, planned: plannedMachines)
                        }
                    }
                    .foregroundStyle(Palette.ink)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(Metrics.screenMargin)
                }
                .id(step)
                .scrollDismissesKeyboard(.interactively)
            }
            Button(action: next) { Text(buttonTitle) }
                .buttonStyle(.primary)
                .disabled(!canContinue)
                .padding(.horizontal, Metrics.screenMargin)
                .padding(.vertical, 12)
        }
        .background(Palette.ground)
        .foregroundStyle(Palette.ink)
        .onAppear(perform: prepare)
    }

    /// What does not have to happen now.
    private var sideways: some View {
        VStack(spacing: 8) {
            SetupLink(title: "Look at machines and weights", detail: "Or while training, when you stand in front of them") {
                detail = .weights
            }
            if mode == .firstLaunch {
                SetupLink(title: "Tracked somewhere else before?", detail: "Bring your history along") { finish(importing: true) }
                    .disabled(!canContinue)
            }
        }
    }

    private var topBar: some View {
        HStack(spacing: 8) {
            if stepIndex > 0 || detail != nil {
                Button(action: back) {
                    Image(systemName: "chevron.left").textStyle(.section).frame(
                        width: Metrics.Height.touch, height: Metrics.Height.touch).contentShape(.rect)
                }
                .accessibilityLabel(Text("Back"))
            } else if mode != .firstLaunch {
                Button("Cancel") { dismiss() }.textStyle(.headline).frame(minHeight: Metrics.Height.touch)
            }
            if detail != nil {
                Text(draft.trimmedGymName).textStyle(.headline).lineLimit(1)
                Spacer(minLength: 0)
            } else if steps.count > 1 {
                StepBar(count: steps.count, current: stepIndex)
            } else {
                Spacer(minLength: 0)
            }
        }
        .foregroundStyle(Palette.ink)
        .frame(minHeight: Metrics.Height.touch)
        .padding(.horizontal, Metrics.screenMargin)
    }

    private var buttonTitle: LocalizedStringKey {
        switch step {
        case .welcome: "Let's go"
        case .gym:
            switch mode {
            // Without any exercise there is no workout yet.
            case .firstLaunch: draft.plan == .own ? "Build your plan" : "To the first workout"
            case .again: "Done"
            case .newGym: isLast ? "Save gym" : "Continue"
            }
        case .machines: plannedMachines.allSatisfy(draft.has) ? "Everything is here" : "Train like this"
        case .aim, .plan, .weights: "Continue"
        }
    }

    private var canContinue: Bool {
        step != .gym || !draft.trimmedGymName.isEmpty
    }

    private var plannedMachines: [PlannedMachine] {
        switch draft.plan {
        case .template(let template): PlannedMachine.all(for: template.days.flatMap(\.slots).map(\.exerciseID))
        case .own: []
        case .keep: model.plannedMachines
        }
    }

    private var savedDays: [(name: String, exerciseIDs: [String])] {
        model.setup.days.filter { !$0.slots.isEmpty }.map { ($0.day.displayName, $0.slots.map(\.exerciseID)) }
    }

    private func prepare() {
        guard draft.gymName.isEmpty else { return }
        if mode == .firstLaunch { draft.gymName = localized("My gym") }
        if mode != .firstLaunch, !model.setup.days.isEmpty { draft.plan = .keep }
    }

    private func next() {
        switch detail {
        case .weights:
            draft.hasSeenWeights = true
            // A new gym asks for the machines anyway.
            detail = mode == .newGym || plannedMachines.isEmpty ? nil : .machines
        case .some:
            draft.hasSeenMachines = true
            detail = nil
        case nil:
            if step == .machines { draft.hasSeenMachines = true }
            if isLast { finish(importing: false) } else { stepIndex += 1 }
        }
    }

    private func back() {
        switch detail {
        case .machines: detail = .weights
        case .some: detail = nil
        case nil: stepIndex -= 1
        }
    }

    private func finish(importing: Bool) {
        let gym = Gym(
            name: draft.trimmedGymName, equipment: draft.equipment, checkedAt: draft.hasSeenWeights ? .now : nil)
        let needsFirstDay = draft.plan == .own
        let isAnotherGym = mode == .newGym && !model.setup.gyms.isEmpty
        let machines = draft.machines(in: gym) + draft.missingMachines(of: plannedMachines, in: gym)
        let isSaved = model.save { store in
            try store.setUp(plan: draft.localizedTemplate, gym: gym, machines: machines)
            if needsFirstDay { try store.add(PlanDay(name: localized("Day \(1)"))) }
        }
        guard isSaved else { return }
        if let phase = draft.phase { model.startAim(phase) }
        model.currentGymID = gym.id
        model.dayChoice = nil
        model.isImporting = importing
        if isAnotherGym, model.canOfferDetection { isOfferingDetection = true } else { dismiss() }
    }
}

/// Everything chosen in the guide so far.
struct SetupDraft {
    enum Plan: Hashable {
        case template(PlanTemplate)
        case own
        case keep
    }

    /// The goal for the body. Nobody has to have one.
    var phase: Phase?
    private(set) var timesPerWeek = PlanTemplate.usualTimesPerWeek
    var plan = Plan.template(.fitting(timesPerWeek: PlanTemplate.usualTimesPerWeek))
    var gymName = ""
    private(set) var preset = GymPreset.large
    var equipment = Self.equipment(of: .large)
    var stationIDs = GymPreset.large.stationIDs
    /// Otherwise the app asks at the first dumbbell or bar.
    var hasSeenWeights = false
    /// Otherwise a machine that is not in a large gym is only unknown, not missing.
    var hasSeenMachines = false
    /// Own exercises whose machine is not here.
    private var missingOwn: Set<String> = []

    var trimmedGymName: String {
        gymName.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    mutating func use(_ preset: GymPreset) {
        self.preset = preset
        equipment = Self.equipment(of: preset)
        stationIDs = preset.stationIDs
    }

    /// Racks in pounds look the same nearly everywhere.
    static func equipment(of preset: GymPreset) -> GymEquipment {
        guard WeightUnit.current == .pounds else { return preset.equipment }
        var equipment = GymEquipment.pounds
        if preset.id != GymPreset.large.id { equipment.heaviestDumbbell = WeightUnit.pounds.weight(60) }
        return equipment
    }

    /// What Encore suggests for this many workouts a week. Whoever wants another rhythm makes an own plan.
    var suggestion: PlanTemplate { .fitting(timesPerWeek: timesPerWeek) }

    mutating func train(_ timesPerWeek: Int) {
        self.timesPerWeek = timesPerWeek
        plan = .template(suggestion)
    }

    /// The template with day names in the language of the app.
    var localizedTemplate: PlanTemplate? {
        guard case .template(var template) = plan else { return nil }
        for index in template.days.indices where !template.days[index].name.isEmpty {
            template.days[index].name = localized(String.LocalizationValue(template.days[index].name))
        }
        return template
    }

    func has(_ machine: PlannedMachine) -> Bool {
        machine.station.map { stationIDs.contains($0.id) } ?? !missingOwn.contains(machine.id)
    }

    mutating func toggle(_ machine: PlannedMachine) {
        if let station = machine.station {
            stationIDs.formSymmetricDifference([station.id])
        } else {
            missingOwn.formSymmetricDifference([machine.id])
        }
    }

    func machines(in gym: Gym) -> [Machine] {
        Station.all.filter { stationIDs.contains($0.id) }.flatMap { $0.machines(in: gym) }
    }

    /// Machines of the plan that somebody said are missing, or that a small gym does not have. They are saved as removed, so
    /// Encore takes another exercise and does not ask.
    func missingMachines(of planned: [PlannedMachine], in gym: Gym) -> [Machine] {
        guard hasSeenMachines || preset.listsEverything else { return [] }
        return planned.filter { !has($0) }.flatMap { $0.missingMachines(in: gym) }
    }
}
