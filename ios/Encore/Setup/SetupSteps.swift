import SwiftUI
import TrainingCore

/// The promise of the app: one plate more than last time.
struct WelcomeStep: View {
    @Environment(AppModel.self) private var model
    @State private var level = 2

    var body: some View {
        @Bindable var settings = model.settings

        VStack(alignment: .leading, spacing: 16) {
            BigStack(level: level)
                .frame(maxHeight: .infinity, alignment: .top)
                .onTapGesture { animate { level = level == 7 ? 1 : level + 1 } }
                .task {
                    try? await Task.sleep(for: .seconds(0.7))
                    withAnimation(.spring(duration: 0.6, bounce: 0.4)) { level = 3 }
                }
            Text("One more.")
                .textStyle(.display)
                .lineLimit(2)
                .minimumScaleFactor(0.6)
                .accessibilityAddTraits(.isHeader)
            Text("Encore remembers every machine in every gym and tells you what comes next.")
                .textStyle(.body)
                .foregroundStyle(Palette.quiet)
            SegmentBar(
                options: AppLanguage.allCases.map { ($0, $0.name) }, selection: $settings.language
            )
            .padding(.top, 4)
        }
    }
}

/// A full-size weight stack with the pin at one of its plates.
private struct BigStack: View {
    let level: Int

    var body: some View {
        VStack(spacing: 6) {
            ForEach(0..<8, id: \.self) { index in
                Text("\((index + 1) * 5)")
                    .textStyle(.number)
                    .frame(maxWidth: .infinity, minHeight: 20, maxHeight: 42)
                    .background(
                        index <= level ? Palette.plate : Palette.card, in: .rect(cornerRadius: Metrics.Radius.plate))
                    .foregroundStyle(index <= level ? Palette.onPlate : Palette.quiet)
                    .overlay(alignment: .trailing) {
                        if index == level {
                            HStack(spacing: -2) {
                                Rectangle().fill(Palette.pin).frame(width: 60, height: 12)
                                Circle().fill(Palette.pin).frame(width: 28, height: 28)
                            }
                            .offset(x: 62)
                            .transition(.move(edge: .trailing).combined(with: .opacity))
                        }
                    }
            }
        }
        .padding(.trailing, Metrics.pinRoom)
        .accessibilityHidden(true)
    }
}

/// The quiet second way in. Who brings a plan and a history along does not choose a plan first.
struct ImportLink: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 6) { texts }
                VStack(spacing: 2) { texts }
            }
            .frame(maxWidth: .infinity, minHeight: Metrics.Height.touch)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("bring-history")
    }

    @ViewBuilder private var texts: some View {
        Text("Tracked somewhere else before?").textStyle(.body).foregroundStyle(Palette.quiet)
        Text("Bring your history").textStyle(.headline).underline().foregroundStyle(Palette.ink)
    }
}

struct PlanStep: View {
    @Binding var draft: SetupDraft
    let canKeepPlan: Bool
    /// Days of the saved plan, for the picture when it stays.
    let savedDays: [(name: String, exerciseIDs: [String])]
    /// Only our suggestions, for somebody who has a plan already.
    var onlySuggestions = false

    var body: some View {
        StepHeader(title: "How often do you want to train?")
        SegmentBar(
            options: PlanTemplate.timesPerWeek.map { ($0, localized("\($0) times")) },
            selection: Binding { draft.timesPerWeek } set: { times in animate { draft.train(times) } }
        )
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("Times a week"))
        BodyMaps(days: days).frame(height: 172)
        VStack(spacing: 8) {
            if canKeepPlan {
                choice(localized("Keep my plan"), localized("Only the gym is new"), .keep)
            }
            suggestion(draft.suggestion)
            if !onlySuggestions {
                choice(localized("My own plan"), localized("You add days and exercises yourself"), .own)
            }
        }
        if !onlySuggestions {
            Hint(text: Text("This is how we would train: few sets, but every one counts. You can change days and exercises at any time."))
        }
    }

    private func choice(_ title: String, _ detail: String, _ plan: SetupDraft.Plan) -> some View {
        ChoiceCard(title: title, detail: detail, isOn: draft.plan == plan) {
            animate { draft.plan = plan }
        } extra: {
        }
    }

    /// One plan and not a list of them. Somebody new cannot know which one is better.
    private func suggestion(_ template: PlanTemplate) -> some View {
        let plan = SetupDraft.Plan.template(template)
        return ChoiceCard(
            title: localized(String.LocalizationValue(template.name)), detail: detail(of: template), isOn: draft.plan == plan
        ) {
            animate { draft.plan = plan }
        } extra: {
            HStack(spacing: 4) {
                ForEach(template.days.indices, id: \.self) { index in
                    DayPlate(look: template.days[index].slots.isEmpty ? .rest : .training)
                }
            }
            .accessibilityHidden(true)
        }
        .overlay(alignment: .topTrailing) {
            Badge(text: Text("Our suggestion")).padding(16).accessibilityHidden(true)
        }
    }

    private var days: [(name: String, exerciseIDs: [String])] {
        switch draft.plan {
        case .template(let template):
            template.days.filter { !$0.slots.isEmpty }.map {
                (localized(String.LocalizationValue($0.name)), $0.slots.map(\.exerciseID))
            }
        case .keep: savedDays
        case .own: []
        }
    }

    private func detail(of template: PlanTemplate) -> String {
        switch template.id {
        case PlanTemplate.fullBodyTwice.id: localized("Everything, twice a week")
        case PlanTemplate.fullBody.id: localized("Everything, every other day")
        case PlanTemplate.fiveDays.id: localized("Push, pull, legs, then upper and lower body")
        case PlanTemplate.pushPullLegs.id: localized("Each day twice, with other exercises")
        default: localized("Upper body, then arms and legs")
        }
    }
}

struct GymStep: View {
    @Binding var draft: SetupDraft

    var body: some View {
        StepHeader(title: "Where do you train?")
        GymRoom(preset: draft.preset).frame(height: 132).frame(maxWidth: .infinity)
        VStack(spacing: 8) {
            ForEach(GymPreset.all) { preset in
                let (title, detail) = words(for: preset)
                ChoiceCard(title: title, detail: detail, isOn: draft.preset == preset) {
                    animate { draft.use(preset) }
                } extra: {
                }
            }
        }
        VStack(alignment: .leading, spacing: 8) {
            Text("What is it called?").textStyle(.headline)
            TextField(text: $draft.gymName, prompt: Text(draft.usualGymName ?? localized("Name of the gym")).foregroundStyle(Palette.quiet)) { Text("Name of the gym") }
                .textStyle(.headline)
                .submitLabel(.done)
                .padding(.horizontal, 16)
                .frame(minHeight: Metrics.Height.row)
                .card()
        }
    }

    private func words(for preset: GymPreset) -> (title: String, detail: String) {
        switch preset.id {
        case GymPreset.large.id: (localized("Large gym"), localized("Fitness center with many machines"))
        case GymPreset.home.id: (localized("At home"), localized("Only your dumbbells and bars"))
        default: (localized("Small gym"), localized("Hotel or small weight room"))
        }
    }
}

struct WeightsStep: View {
    @Binding var draft: SetupDraft
    let needs: PlanNeeds

    var body: some View {
        StepHeader(title: draft.isHome ? "Which dumbbells do you have?" : "Which dumbbells are there?")
        FreeWeights(equipment: $draft.equipment, needs: needs, isHome: draft.isHome)
    }
}

/// Something that can also wait.
struct SetupLink: View {
    let title: LocalizedStringKey
    let detail: LocalizedStringKey
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                TwoLineLabel(title: Text(title), detail: Text(detail)).multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                Chevron()
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .frame(minHeight: Metrics.Height.row)
            .card()
        }
        .buttonStyle(.plain)
    }
}
