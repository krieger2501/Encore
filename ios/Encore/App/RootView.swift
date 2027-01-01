import SwiftUI

struct RootView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        @Bindable var model = model

        Group {
            if model.needsSetup {
                SetupGuide(mode: .firstLaunch)
            } else {
                TabView(selection: $model.tab) {
                    Tab("Today", systemImage: "figure.strengthtraining.traditional", value: AppModel.Tab.today) { TodayView() }
                    Tab("Plan", systemImage: "calendar", value: AppModel.Tab.plan) { PlanView() }
                    Tab("History", systemImage: "chart.line.uptrend.xyaxis", value: AppModel.Tab.history) { HistoryView() }
                        .badge(model.hasAimHint ? HintDot.onTab : nil)
                        .accessibilityValue(Text("Encore has an idea for your goal"), isEnabled: model.hasAimHint)
                    if model.settings.showsCrew, model.crew.isAvailable {
                        Tab("Crew", systemImage: "person.2", value: AppModel.Tab.crew) { CrewView() }
                    }
                }
                .fullScreenCover(isPresented: $model.isTraining) { WorkoutView() }
            }
        }
        .sheet(item: $model.receivedPlan) { ReceivedPlanView(plan: $0.plan) }
        .onOpenURL { model.open($0) }
        .onChange(of: model.settings.showsCrew) { _, isShown in
            if !isShown { model.crew.silence() }
        }
        .onChange(of: NoticeInbox.shared.openedCrew, initial: true) { _, crew in
            guard let crew else { return }
            NoticeInbox.shared.openedCrew = nil
            model.openCrew(crew)
        }
        .tint(Palette.ink)
        // The knob is white, so a white switch would hide it in the dark.
        .toggleStyle(SwitchToggleStyle(tint: Palette.switchOn))
        .alert("That was not saved", isPresented: $model.failure.isPresent) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(model.failure ?? "")
        }
        .environment(\.locale, model.settings.language.locale)
        // Rebuilds every screen, so no text keeps the old language.
        .id(model.settings.language)
        .task { await model.observe() }
        .task(id: scenePhase) {
            guard scenePhase == .active else { return }
            // The day may have changed since the last look.
            model.changePlanIfDue()
            model.refreshLockScreen()
            await model.detectGym()
        }
        .task(id: "\(scenePhase) \(crewState)") {
            // Several changes in a row become one call.
            guard scenePhase == .active, model.settings.showsCrew, (try? await Task.sleep(for: .seconds(1))) != nil else { return }
            await model.crew.sync()
        }
        .sharesColorScheme()
    }

    /// Nothing a crew could see changes while a workout is open.
    private var crewState: String {
        model.setup.activeWorkout == nil ? "\(model.revision)" : "training"
    }
}

extension Optional {
    /// Lets an optional value drive an alert or a sheet. Setting `false` clears the value.
    nonisolated fileprivate var isPresent: Bool {
        get { self != nil }
        set { if !newValue { self = nil } }
    }
}
