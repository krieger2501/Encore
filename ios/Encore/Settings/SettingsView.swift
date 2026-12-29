import SwiftUI
import TrainingCore
import TrainingStore

struct SettingsView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var isManagingGyms = false
    @State private var isSettingUp = false
    @State private var isImporting = false
    @State private var isSettingRest = false
    @State private var latestImport: ImportSummary?
    @State private var isConfirmingUndo = false

    var body: some View {
        @Bindable var model = model

        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    VStack(spacing: 0) {
                        SettingsRow(title: "Gyms and machines", icon: "dumbbell") { isManagingGyms = true }
                        Divider()
                        SettingsRow(title: "Rest between sets", icon: "timer") { isSettingRest = true }
                    }
                    .padding(.horizontal, 16)
                    .card()
                    modules("While training") {
                        module("Next weight", "A suggestion with the reason", $model.showsSuggestions)
                        Divider()
                        module("Cardio", "After the workout and on rest days", $model.showsCardio)
                        Divider()
                        module("Sets per muscle", "How much each muscle got this week", $model.showsMuscles)
                    }
                    modules("Your body") {
                        module("Goal and weight", "Leaner, hold or build", $model.showsBody)
                        Divider()
                        module("Protein", "One tap per portion on the Today tab", $model.showsProtein)
                        Divider()
                        module("Waist", "Every two weeks, part of the goal", $model.showsWaist)
                    }
                    if model.crew.isAvailable {
                        modules("With others") {
                            module("Crew", "Duel, goals and machines with your people", $model.showsCrew)
                        }
                    }
                    if Health.isAvailable {
                        group("Apple Health") {
                            Toggle(isOn: Binding { model.usesHealth } set: { connect($0) }) {
                                TwoLineLabel(
                                    title: Text("Connect"),
                                    detail: Text("Saves your workouts there and reads steps, pulse and weight"))
                            }
                            .padding(.horizontal, 16)
                            .frame(minHeight: Metrics.Height.row)
                            .card()
                        }
                    }
                    group("Your data") {
                        VStack(spacing: 0) {
                            SettingsRow(title: "Import history", icon: "square.and.arrow.down") { isImporting = true }
                            if latestImport != nil {
                                Divider()
                                SettingsRow(title: "Remove the last import", icon: "arrow.uturn.backward") { isConfirmingUndo = true }
                            }
                            Divider()
                            BackupRows()
                        }
                        .padding(.horizontal, 16)
                        .card()
                        Hint(text: Text("The backup is one file with all your workouts, gyms and settings of your machines."))
                    }
                    group("Weights in") {
                        SegmentBar(options: WeightUnit.allCases.map { ($0, $0.label) }, selection: $model.unit)
                        Hint(text: Text("If a machine says something else, set it there."))
                    }
                    group("Language") {
                        SegmentBar(options: AppLanguage.allCases.map { ($0, $0.name) }, selection: $model.language)
                    }
                    SettingsRow(title: "Open the setup guide", icon: "wand.and.sparkles") { isSettingUp = true }
                        .padding(.horizontal, 16)
                        .card()
                }
                .padding(Metrics.screenMargin)
            }
            .background(Palette.ground)
            .navigationTitle("Settings")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Done") { dismiss() } }
            }
            .sheet(isPresented: $isSettingRest) { RestSettings() }
            .sheet(isPresented: $isManagingGyms) { GymsView() }
            .fullScreenCover(isPresented: $isSettingUp) { SetupGuide(mode: .again) }
            .fullScreenCover(isPresented: $isImporting) { ImportGuide() }
            .confirmationDialog("Remove the last import?", isPresented: $isConfirmingUndo, titleVisibility: .visible) {
                Button("Remove \(latestImport?.workouts ?? 0) workouts", role: .destructive) {
                    guard let latestImport else { return }
                    model.save { try $0.undoImport(latestImport.importID) }
                }
            } message: {
                Text("Workouts you did in Encore stay.")
            }
            // A module that was switched on later needs its own permission. iOS only asks for what is new.
            .onChange(of: [model.showsCardio, model.showsBody, model.showsWaist]) {
                if model.usesHealth { Task { await model.connectHealth() } }
            }
            .onChange(of: model.showsWaist) { _, isOn in if isOn { model.showsBody = true } }
            .task(id: model.revision) { latestImport = model.read { try $0.latestImport() } ?? nil }
        }
    }

    private func connect(_ isOn: Bool) {
        if isOn { Task { await model.connectHealth() } } else { model.usesHealth = false }
    }

    private func module(
        _ title: LocalizedStringKey, _ detail: LocalizedStringKey, _ isOn: Binding<Bool>
    ) -> some View {
        Toggle(isOn: isOn) { TwoLineLabel(title: Text(title), detail: Text(detail)) }
            .frame(minHeight: Metrics.Height.row)
    }

    private func modules(_ title: LocalizedStringKey, @ViewBuilder content: () -> some View) -> some View {
        group(title) {
            VStack(spacing: 0) { content() }.padding(.horizontal, 16).card()
        }
    }

    private func group(_ title: LocalizedStringKey, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).textStyle(.section).accessibilityAddTraits(.isHeader)
            content()
        }
    }
}

/// "2:30"
func clockLabel(_ seconds: Int) -> String {
    let rest = seconds % 60
    return "\(seconds / 60):\(rest < 10 ? "0" : "")\(rest)"
}
