import SwiftUI
import TrainingStore

/// The only question before another plan is trained: after the round, or now.
struct PlanChangeSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let plan: TrainingSetup.Plan
    @State private var start = AppModel.PlanStart.afterRound
    @State private var height: CGFloat = 420

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                CloseButton(kind: .cancel) { dismiss() }
                SectionTitle("When do you want to switch?")
                VStack(spacing: 8) {
                    choice(model.setup.hasFixedDays ? localized("From Monday") : localized("After this round"), afterRound, .afterRound)
                    choice(localized("Now"), now, .now)
                }
                Text("You keep your weights. \(model.setup.plan?.displayName ?? "") stays saved.")
                    .textStyle(.caption)
                    .foregroundStyle(Palette.quiet)
                    .fixedSize(horizontal: false, vertical: true)
                Button("Switch") {
                    model.change(to: plan, start)
                    dismiss()
                }
                .buttonStyle(.primary)
            }
            .padding(.horizontal, Metrics.screenMargin)
            .padding(.vertical, 20)
            .onGeometryChange(for: CGFloat.self, of: \.size.height) { height = $0 }
        }
        .scrollBounceBehavior(.basedOnSize)
        .foregroundStyle(Palette.ink)
        .presentationDetents([.height(height)])
        .presentationBackground(Palette.ground)
        // Nothing is left out if the round has not begun.
        .onAppear { start = model.isRoundFresh ? .now : .afterRound }
    }

    private func choice(_ title: String, _ detail: String, _ value: AppModel.PlanStart) -> some View {
        ChoiceCard(title: title, detail: detail, isOn: start == value) { start = value } extra: {}
            .accessibilityIdentifier(value == .now ? "switch-now" : "switch-later")
    }

    private var afterRound: String { PlanChangeWords.left(in: model) }

    private var now: String {
        let weekday = AppModel.weekday(of: .now)
        guard let first = plan.hasFixedDays ? plan.day(on: weekday) : plan.days.first(where: { !$0.day.isRest }) else {
            return localized("It goes on with the next day of the plan")
        }
        let name = first.day.displayName
        if model.setup.activeWorkout != nil || model.hasTrainedToday { return localized("\(name) comes next") }
        return localized("\(name) is up today already")
    }
}

enum PlanChangeWords {
    /// What is trained before the other plan begins.
    @MainActor static func left(in model: AppModel) -> String {
        let left = model.daysLeft
        let isWeek = model.setup.hasFixedDays
        if left.isEmpty { return isWeek ? localized("Nothing is left this week") : localized("Only the rest day is left") }
        // A long list would say less than its length.
        guard left.count <= 3 else { return localized("\(left.count) trainings are left") }
        let names = left.map(\.day.displayName).formatted(.list(type: .and).locale(AppLanguage.current.locale))
        return localized("\(names) first")
    }
}

/// On top of the active plan, as long as another one waits for its turn.
struct PlannedChange: View {
    @Environment(AppModel.self) private var model
    let next: TrainingSetup.Plan

    var body: some View {
        HStack(spacing: 12) {
            TwoLineLabel(
                title: model.setup.hasFixedDays ? Text("From Monday \(next.displayName)") : Text("Then \(next.displayName)"),
                detail: Text(PlanChangeWords.left(in: model)))
            Spacer(minLength: 0)
            Button { model.save { try $0.planChange(to: nil) } } label: { Text("Don't switch").fixedSize().chip() }
                .buttonStyle(.plain)
                .accessibilityIdentifier("cancel-switch")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(Palette.track, in: .rect(cornerRadius: Metrics.Radius.card))
    }
}
