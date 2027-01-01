import SwiftUI
import TrainingCore
import TrainingStore

/// One more plan: our suggestion for a number of workouts a week, the file of a friend, or an own one. What is there stays.
struct ReadyPlanSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var draft = SetupDraft()
    @State private var isOpeningFile = false
    @State private var received: ReceivedPlan?
    @State private var isNoPlan = false
    @State private var isStartingOwn = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                CloseButton(kind: .cancel) { dismiss() }
                PlanStep(draft: $draft, canKeepPlan: false, savedDays: [], onlySuggestions: true)
                VStack(spacing: 8) {
                    if model.hasPlan, !isSame { KeepsPlanNote(detail: Text("You decide afterwards when to switch.")) }
                    SetupLink(title: "Open a plan from a friend", detail: "A file that somebody sent you") { isOpeningFile = true }
                    if let plan = model.setup.plan, model.hasPlan {
                        SetupLink(title: "My own plan", detail: "Empty, or a copy of \(plan.displayName)") { isStartingOwn = true }
                            .accessibilityIdentifier("own-plan")
                            .confirmationDialog("What do you start with?", isPresented: $isStartingOwn, titleVisibility: .visible) {
                                Button("Empty plan") { addOwn { try $0.addPlan(named: localized("My plan"), firstDay: localized("Day \(1)")) } }
                                Button("Copy of \(plan.displayName)") { addOwn { try $0.copy(plan.id, named: plan.displayName) } }
                            }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(Metrics.screenMargin)
        }
        .scrollIndicators(.hidden)
        .safeAreaInset(edge: .bottom) {
            Button(isSame ? "Keep my plan" : model.hasPlan ? "Add this plan" : "Use this plan", action: use)
                .buttonStyle(.primary)
                .padding(.horizontal, Metrics.screenMargin)
                .padding(.vertical, 12)
                .background(Palette.ground)
        }
        .foregroundStyle(Palette.ink)
        .background(Palette.ground)
        .onAppear(perform: startWithOwnRhythm)
        .fileImporter(isPresented: $isOpeningFile, allowedContentTypes: [.encorePlan, .json]) { result in
            guard case .success(let url) = result else { return }
            received = model.readPlan(at: url)
            isNoPlan = received == nil
        }
        .sheet(item: $received) { ReceivedPlanView(plan: $0.plan, onUse: { dismiss() }) }
        .alert(Text(AppModel.notAPlan), isPresented: $isNoPlan) { Button("OK", role: .cancel) {} }
    }

    /// The suggestion is what is saved already, without any change.
    private var isSame: Bool {
        let saved = model.setup.days.map { $0.slots.map { PlanTemplate.Slot($0) } }
        return saved == draft.suggestion.days.map(\.slots)
    }

    /// Who trains three times a week starts there, and one tap leads to four.
    private func startWithOwnRhythm() {
        guard model.hasPlan else { return }
        let range = PlanTemplate.timesPerWeek
        draft.train(min(max(model.plannedPerWeek, range.lowerBound), range.upperBound))
    }

    private func use() {
        if !isSame, let template = draft.localizedTemplate {
            // Whoever trains on fixed days still does.
            guard model.add(template, hasFixedDays: model.setup.hasFixedDays) else { return }
        }
        dismiss()
    }

    private func addOwn(_ add: (TrainingStore) throws -> TrainingPlan.ID) {
        if model.take(add) { dismiss() }
    }
}

extension PlanTemplate.Slot {
    fileprivate init(_ slot: PlanSlot) {
        self.init(slot.exerciseID, sets: slot.sets, reps: slot.reps)
        pairsWithNext = slot.pairsWithNext
    }
}

/// What happens to the saved plan when another one is added.
struct KeepsPlanNote: View {
    let detail: Text

    var body: some View {
        TwoLineLabel(title: Text("Your plan stays saved"), detail: detail)
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Palette.track, in: .rect(cornerRadius: Metrics.Radius.card))
    }
}
