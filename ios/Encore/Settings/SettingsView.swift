import SwiftUI
import TrainingStore

struct SettingsView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var isManagingGyms = false
    @State private var isSettingUp = false
    @State private var isImporting = false
    @State private var latestImport: ImportSummary?
    @State private var isConfirmingUndo = false

    private static let restOptions = [60, 90, 120, 150, 180, 240]

    var body: some View {
        @Bindable var model = model

        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    group("Language") {
                        SegmentBar(options: AppLanguage.allCases.map { ($0, $0.name) }, selection: $model.language)
                    }
                    group("Rest between sets") {
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 8) {
                            ForEach(Self.restOptions, id: \.self) { seconds in
                                Button { model.restSeconds = seconds } label: {
                                    Text(clockLabel(seconds))
                                        .frame(maxWidth: .infinity)
                                        .chip(isOn: model.restSeconds == seconds)
                                }
                                .buttonStyle(.plain)
                                .accessibilityAddTraits(model.restSeconds == seconds ? .isSelected : [])
                            }
                        }
                    }
                    VStack(spacing: 0) {
                        SettingsRow(title: "Gyms and machines", icon: "dumbbell") { isManagingGyms = true }
                        Divider()
                        SettingsRow(title: "Open the setup guide", icon: "wand.and.sparkles") { isSettingUp = true }
                        Divider()
                        SettingsRow(title: "Import history", icon: "square.and.arrow.down") { isImporting = true }
                        if latestImport != nil {
                            Divider()
                            SettingsRow(title: "Remove the last import", icon: "arrow.uturn.backward") { isConfirmingUndo = true }
                        }
                    }
                    .padding(.horizontal, 16)
                    .card()
                    group("How much Encore do you want?") {
                        SegmentBar(
                            options: Level.allCases.map { (Optional($0), $0.name) },
                            selection: Binding { Level(of: model) } set: { $0?.apply(to: model) })
                        VStack(spacing: 0) {
                            module("Next weight", "A suggestion with the reason", $model.showsSuggestions)
                            Divider()
                            module("Cardio", "After the workout and on rest days", $model.showsCardio)
                            Divider()
                            module("Sets per muscle", "How much each muscle got this week", $model.showsMuscles)
                            Divider()
                            module("Body weight", "Average and goal", $model.showsBody)
                            Divider()
                            module("Waist", "Every two weeks, part of the body view", $model.showsWaist)
                            if model.crew.isAvailable {
                                Divider()
                                module("Crew", "Duel, goals and machines with your people", $model.showsCrew)
                            }
                        }
                        .padding(.horizontal, 16)
                        .card()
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
                    group("Backup") {
                        BackupRows().padding(.horizontal, 16).card()
                        Hint(text: Text("One file with all your workouts, gyms and settings of your machines."))
                    }
                }
                .padding(Metrics.screenMargin)
            }
            .background(Palette.ground)
            .navigationTitle("Settings")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Done") { dismiss() } }
            }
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

    private func group(_ title: LocalizedStringKey, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).textStyle(.section).accessibilityAddTraits(.isHeader)
            content()
        }
    }
}

/// A quick choice for all modules at once. Each one can still be changed on its own.
private enum Level: CaseIterable, Hashable {
    case logbook, standard, everything

    @MainActor
    init?(of model: AppModel) {
        let modules = [model.showsSuggestions, model.showsCardio, model.showsMuscles, model.showsBody]
        guard let level = Self.allCases.first(where: { $0.modules == modules }) else { return nil }
        self = level
    }

    private var modules: [Bool] {
        switch self {
        case .logbook: [false, false, false, false]
        case .standard: [true, true, false, false]
        case .everything: [true, true, true, true]
        }
    }

    var name: String {
        switch self {
        case .logbook: localized("Logbook")
        case .standard: localized("Standard")
        case .everything: localized("Everything")
        }
    }

    @MainActor
    func apply(to model: AppModel) {
        (model.showsSuggestions, model.showsCardio) = (modules[0], modules[1])
        (model.showsMuscles, model.showsBody) = (modules[2], modules[3])
    }
}

/// "2:30"
func clockLabel(_ seconds: Int) -> String {
    let rest = seconds % 60
    return "\(seconds / 60):\(rest < 10 ? "0" : "")\(rest)"
}
