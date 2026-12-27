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
                TabView {
                    Tab("Today", systemImage: "figure.strengthtraining.traditional") { TodayView() }
                    Tab("Plan", systemImage: "calendar") { PlanView() }
                    Tab("History", systemImage: "chart.line.uptrend.xyaxis") { HistoryView() }
                }
                .fullScreenCover(isPresented: $model.isTraining) { WorkoutView() }
                .fullScreenCover(isPresented: $model.isImporting) { ImportGuide() }
                .preferredColorScheme(.light)
            }
        }
        .tint(Palette.ink)
        .alert("That was not saved", isPresented: $model.failure.isPresent) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(model.failure ?? "")
        }
        .environment(\.locale, model.language.locale)
        // Rebuilds every screen, so no text keeps the old language.
        .id(model.language)
        .task { await model.observe() }
        .task(id: scenePhase) {
            guard scenePhase == .active else { return }
            await model.detectGym()
        }
    }
}

extension Optional {
    /// Lets an optional value drive an alert or a sheet. Setting `false` clears the value.
    nonisolated fileprivate var isPresent: Bool {
        get { self != nil }
        set { if !newValue { self = nil } }
    }
}
