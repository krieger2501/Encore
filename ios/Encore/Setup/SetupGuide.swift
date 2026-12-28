import SwiftUI
import TrainingCore
import TrainingStore

/// Leads through plan, gym and equipment before the first workout. Nothing is saved until the end.
struct SetupGuide: View {
    enum Mode {
        case firstLaunch
        /// Opened again from the settings.
        case again
        /// Only gym and equipment.
        case newGym
    }

    private enum Step {
        case welcome, aim, plan, gym, weights, machines, ready
    }

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let mode: Mode

    @State private var stepIndex = 0
    @State private var draft = SetupDraft()

    private var steps: [Step] {
        switch mode {
        case .firstLaunch: [.welcome, .aim, .plan, .gym, .weights, .machines, .ready]
        case .again: [.plan, .gym, .weights, .machines, .ready]
        case .newGym: [.gym, .weights, .machines]
        }
    }

    private var step: Step { steps[stepIndex] }
    private var isLast: Bool { stepIndex == steps.count - 1 }

    var body: some View {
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
                        case .gym: GymStep(draft: $draft)
                        case .weights: WeightsStep(draft: $draft)
                        case .machines: MachinesStep(draft: $draft, plannedExercises: plannedExercises)
                        case .ready: ReadyStep(
                                draft: draft, onImport: mode == .firstLaunch ? { finish(importing: true) } : nil)
                        }
                    }
                    .foregroundStyle(Palette.ink)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(Metrics.screenMargin)
                }
                .id(stepIndex)
                .scrollDismissesKeyboard(.interactively)
            }
            Button(action: next) { Text(buttonTitle) }
                .buttonStyle(.primary)
                .disabled(!canContinue)
                .padding(.horizontal, Metrics.screenMargin)
                .padding(.vertical, 12)
        }
        .background(step == .welcome ? Palette.ink : Palette.ground)
        .foregroundStyle(step == .welcome ? Palette.card : Palette.ink)
        .statusBarOnDark(step == .welcome)
        .onAppear(perform: prepare)
    }

    private var topBar: some View {
        HStack(spacing: 8) {
            if stepIndex > 0 {
                Button { stepIndex -= 1 } label: {
                    Image(systemName: "chevron.left").textStyle(.section).frame(
                        width: Metrics.Height.touch, height: Metrics.Height.touch)
                }
                .accessibilityLabel(Text("Back"))
            } else if mode != .firstLaunch {
                Button("Cancel") { dismiss() }.textStyle(.headline).frame(minHeight: Metrics.Height.touch)
            }
            StepBar(count: steps.count, current: stepIndex)
        }
        .foregroundStyle(Palette.ink)
        .frame(minHeight: Metrics.Height.touch)
        .padding(.horizontal, Metrics.screenMargin)
    }

    private var buttonTitle: LocalizedStringKey {
        switch step {
        case .welcome: "Let's go"
        case .ready: "To the first workout"
        case .machines where mode == .newGym: "Save gym"
        case .aim, .plan, .gym, .weights, .machines: "Continue"
        }
    }

    private var canContinue: Bool {
        step != .gym || !draft.trimmedGymName.isEmpty
    }

    private var plannedExercises: Set<String> {
        switch draft.plan {
        case .template(let template): Set(template.days.flatMap(\.slots).map(\.exerciseID))
        case .own: []
        case .keep: Set(model.setup.days.flatMap(\.slots).map(\.exerciseID))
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
        if isLast { finish(importing: false) } else { stepIndex += 1 }
    }

    private func finish(importing: Bool) {
        let gym = Gym(name: draft.trimmedGymName, equipment: draft.equipment)
        let needsFirstDay = draft.plan == .own
        let isSaved = model.save { store in
            try store.setUp(plan: draft.localizedTemplate, gym: gym, machines: draft.machines(in: gym))
            if needsFirstDay { try store.add(PlanDay(name: localized("Day \(1)"))) }
        }
        guard isSaved else { return }
        if let phase = draft.phase { model.startAim(phase) }
        model.currentGymID = gym.id
        model.pickedDayID = nil
        model.isImporting = importing
        dismiss()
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
    var plan = Plan.template(.torsoLimbs)
    var gymName = ""
    private(set) var presetID = GymPreset.large.id
    var equipment = GymPreset.large.equipment
    var stationIDs = GymPreset.large.stationIDs

    var trimmedGymName: String {
        gymName.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    mutating func use(_ preset: GymPreset) {
        presetID = preset.id
        equipment = preset.equipment
        stationIDs = preset.stationIDs
    }

    /// The template with day names in the language of the app.
    var localizedTemplate: PlanTemplate? {
        guard case .template(var template) = plan else { return nil }
        for index in template.days.indices where !template.days[index].name.isEmpty {
            template.days[index].name = localized(String.LocalizationValue(template.days[index].name))
        }
        return template
    }

    /// One machine per exercise. Exercises at the same station share its name.
    func machines(in gym: Gym) -> [Machine] {
        Station.all.filter { stationIDs.contains($0.id) }.flatMap { station in
            station.exerciseIDs.map { exerciseID in
                let isShared = station.exerciseIDs.count > 1
                let exerciseName = ExerciseCatalog.definition(id: exerciseID)?.localizedName
                return Machine(
                    gymID: gym.id, exerciseID: exerciseID,
                    name: isShared ? station.localizedName : exerciseName ?? station.localizedName,
                    lightest: station.lightest, heaviest: station.heaviest, step: station.step, addOn: station.addOn)
            }
        }
    }
}
