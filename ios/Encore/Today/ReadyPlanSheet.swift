import SwiftUI
import TrainingStore

/// A ready-made plan for somebody who wanted to build their own and changed their mind.
struct ReadyPlanSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var draft = SetupDraft()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                CloseButton(kind: .cancel) { dismiss() }
                PlanStep(draft: $draft, canKeepPlan: false, savedDays: [])
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(Metrics.screenMargin)
        }
        .scrollIndicators(.hidden)
        .safeAreaInset(edge: .bottom) {
            Button(draft.plan == .own ? "Keep my plan" : "Use this plan", action: use)
                .buttonStyle(.primary)
                .padding(.horizontal, Metrics.screenMargin)
                .padding(.vertical, 12)
                .background(Palette.ground)
        }
        .foregroundStyle(Palette.ink)
        .background(Palette.ground)
    }

    private func use() {
        if let template = draft.localizedTemplate {
            guard model.save({ try $0.usePlan(template) }) else { return }
            model.planReplaced()
        }
        dismiss()
    }
}
