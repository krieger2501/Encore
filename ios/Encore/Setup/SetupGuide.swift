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

    private var steps: [Step] {
        switch mode {
        case .firstLaunch: [.welcome, .aim, .plan, .gym]
        case .again: [.plan, .gym]
        case .newGym: [.gym]
        }
    }

    private var step: Step { detail ?? steps[stepIndex] }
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
                        case .gym:
                            GymStep(draft: $draft)
                            sideways
                        case .weights: WeightsStep(draft: $draft)
                        case .machines: MachinesStep(draft: $draft, plannedExercises: plannedExercises)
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
        .background(step == .welcome ? Palette.ink : Palette.ground)
        .foregroundStyle(step == .welcome ? Palette.card : Palette.ink)
        .statusBarOnDark(step == .welcome)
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
            case .firstLaunch: "To the first workout"
            case .again: "Done"
            case .newGym: "Save gym"
            }
        case .machines: "Done"
        case .aim, .plan, .weights: "Continue"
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
        switch detail {
        case .weights:
            draft.hasSeenWeights = true
            detail = .machines
        case .some: detail = nil
        case nil: if isLast { finish(importing: false) } else { stepIndex += 1 }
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
        let isSaved = model.save { store in
            try store.setUp(plan: draft.localizedTemplate, gym: gym, machines: draft.machines(in: gym))
            if needsFirstDay { try store.add(PlanDay(name: localized("Day \(1)"))) }
        }
        guard isSaved else { return }
        if let phase = draft.phase { model.startAim(phase) }
        model.currentGymID = gym.id
        model.dayChoice = nil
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
    private(set) var timesPerWeek = 4
    var plan = Plan.template(.torsoLimbs)
    var gymName = ""
    private(set) var presetID = GymPreset.large.id
    var equipment = Self.equipment(of: .large)
    var stationIDs = GymPreset.large.stationIDs
    /// Otherwise the app asks at the first dumbbell or bar.
    var hasSeenWeights = false

    var trimmedGymName: String {
        gymName.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    mutating func use(_ preset: GymPreset) {
        presetID = preset.id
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

    /// The plan that goes with this many days a week.
    static func template(for timesPerWeek: Int) -> PlanTemplate {
        switch timesPerWeek {
        case ...3: .fullBody
        case 4: .torsoLimbs
        default: .pushPullLegs
        }
    }

    mutating func train(_ timesPerWeek: Int) {
        self.timesPerWeek = timesPerWeek
        plan = .template(Self.template(for: timesPerWeek))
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
                var machine = Machine(
                    gymID: gym.id, exerciseID: exerciseID,
                    name: isShared ? station.localizedName : exerciseName ?? station.localizedName,
                    lightest: station.lightest, heaviest: station.heaviest, step: station.step, addOn: station.addOn,
                    usesPlates: station.usesPlates)
                if WeightUnit.current == .pounds {
                    // Twice the number, that is what is printed on them.
                    let pounds = [station.lightest, station.heaviest, station.step].map { WeightUnit.pounds.weight($0.kilograms * 2) }
                    (machine.lightest, machine.heaviest, machine.step) = (pounds[0], pounds[1], pounds[2])
                    machine.addOn = station.addOn == nil ? nil : WeightUnit.pounds.weight(5)
                    machine.unit = .pounds
                }
                return machine
            }
        }
    }
}
