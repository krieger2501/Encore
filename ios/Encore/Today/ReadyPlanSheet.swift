import SwiftUI
import TrainingCore
import TrainingStore

/// Another plan in place of the saved one: our suggestion for a number of workouts a week, or the file of a friend.
struct ReadyPlanSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var draft = SetupDraft()
    @State private var isOpeningFile = false
    @State private var received: ReceivedPlan?
    @State private var isNoPlan = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                CloseButton(kind: .cancel) { dismiss() }
                PlanStep(draft: $draft, canKeepPlan: false, savedDays: [], onlySuggestions: true)
                VStack(spacing: 8) {
                    if hasPlan, !isSame {
                        ReplacesPlanNote(detail: Text("What you changed in it is gone then. Your history, gyms and machines stay."))
                    }
                    SetupLink(title: "Open a plan from a friend", detail: "A file that somebody sent you") { isOpeningFile = true }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(Metrics.screenMargin)
        }
        .scrollIndicators(.hidden)
        .safeAreaInset(edge: .bottom) {
            Button(isSame ? "Keep my plan" : "Use this plan", action: use)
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

    private var hasPlan: Bool { model.setup.days.contains { !$0.slots.isEmpty } }

    /// The suggestion is what is saved already, without any change.
    private var isSame: Bool {
        let saved = model.setup.days.map { $0.slots.map { PlanTemplate.Slot($0) } }
        return saved == draft.suggestion.days.map(\.slots)
    }

    /// Who trains three times a week starts there, and one tap leads to four.
    private func startWithOwnRhythm() {
        guard hasPlan else { return }
        let range = PlanTemplate.timesPerWeek
        draft.train(min(max(model.plannedPerWeek, range.lowerBound), range.upperBound))
    }

    private func use() {
        if !isSame, let template = draft.localizedTemplate {
            let hasFixedDays = model.setup.hasFixedDays
            guard model.use(template) else { return }
            model.planReplaced()
            // Whoever trains on fixed days still does.
            if hasFixedDays { model.useFixedDays(true) }
        }
        dismiss()
    }
}

extension PlanTemplate.Slot {
    fileprivate init(_ slot: PlanSlot) {
        self.init(slot.exerciseID, sets: slot.sets, reps: slot.reps)
        pairsWithNext = slot.pairsWithNext
    }
}

/// What happens to the saved plan, before another one takes its place.
struct ReplacesPlanNote: View {
    let detail: Text

    var body: some View {
        TwoLineLabel(title: Text("Replaces your plan"), detail: detail)
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Palette.track, in: .rect(cornerRadius: Metrics.Radius.card))
    }
}
