import SwiftUI
import TrainingCore

/// Everything that can be set, on one screen. Each line says what is chosen, longer lists are one tap away.
struct SettingsView: View {
    private enum Page: Hashable {
        case shown, data
    }

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var path: [Page] = []
    @State private var isShowingGyms = false
    @State private var isSettingUp = false
    @State private var isSettingRest = false

    var body: some View {
        @Bindable var settings = model.settings

        NavigationStack(path: $path) {
            SettingsPage(title: "Settings") {
                SettingsCard {
                    SettingsRow(title: "Gyms and machines", icon: "dumbbell", value: gyms) { isShowingGyms = true }
                    Divider()
                    SettingsRow(title: "Rest between sets", icon: "timer", value: rest) { isSettingRest = true }
                    Divider()
                    SettingsRow(title: "What Encore shows", icon: "switch.2", value: shown) { path.append(.shown) }
                }
                SettingsCard {
                    Menu {
                        Picker("Language", selection: $settings.language) {
                            ForEach(AppLanguage.allCases, id: \.self) { Text($0.name).tag($0) }
                        }
                    } label: {
                        SettingsLabel(title: "Language", icon: "globe", value: settings.language.name, isMenu: true)
                    }
                    .accessibilityIdentifier("language")
                    Divider()
                    Menu {
                        Picker("Weights in", selection: $settings.unit) {
                            ForEach(WeightUnit.allCases, id: \.self) { Text($0.label).tag($0) }
                        }
                    } label: {
                        SettingsLabel(title: "Weights in", icon: "scalemass", value: settings.unit.label, isMenu: true)
                    }
                    .accessibilityIdentifier("unit")
                }
                SettingsCard {
                    if Health.isAvailable {
                        SettingsSwitch(
                            title: "Apple Health", detail: "Saves your workouts there and reads steps, pulse and weight", icon: "heart",
                            isOn: Binding { settings.usesHealth } set: { connect($0) })
                        Divider()
                    }
                    SettingsRow(title: "Your data", icon: "externaldrive") { path.append(.data) }
                    Divider()
                    SettingsRow(title: "Open the setup guide", icon: "wand.and.sparkles") { isSettingUp = true }
                }
                Hint(text: Text("Everything stays on your iPhone, unless you share it with a crew."))
            }
            .toolbar { CloseItem { dismiss() } }
            .navigationDestination(for: Page.self) { page in
                switch page {
                case .shown: ShownSettings()
                case .data: DataSettings()
                }
            }
        }
        .sheet(isPresented: $isSettingRest) { RestSettings() }
        .sheet(isPresented: $isShowingGyms) { GymsView(gyms: model.setup.gyms) }
        .fullScreenCover(isPresented: $isSettingUp) { SetupGuide(mode: .again) }
    }

    /// The name says more than a one.
    private var gyms: String { model.setup.gyms.count == 1 ? model.setup.gyms[0].name : "\(model.setup.gyms.count)" }

    private var rest: String {
        model.settings.restFitsExercise ? localized("Fits") : clockLabel(model.settings.restSeconds)
    }

    private var shown: String {
        let parts = ShownSettings.parts(of: model)
        return localized("\(parts.count(where: \.self)) of \(parts.count)")
    }

    private func connect(_ isOn: Bool) {
        if isOn { Task { await model.connectHealth() } } else { model.settings.usesHealth = false }
    }
}

/// "2:30"
func clockLabel(_ seconds: Int) -> String {
    let rest = seconds % 60
    return "\(seconds / 60):\(rest < 10 ? "0" : "")\(rest)"
}
