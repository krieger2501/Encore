import SwiftUI

/// The parts of Encore that can be switched off. Nothing is deleted by that. What belongs to the goal is switched there.
struct ShownSettings: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var settings = model.settings

        SettingsPage(title: "What Encore shows", detail: "Off means quiet: no card, no question, no notification.") {
            SettingsCard {
                SettingsSwitch(title: "Next weight", detail: "A suggestion with the reason", isOn: $settings.showsSuggestions)
                Divider()
                SettingsSwitch(title: "Cardio", detail: "After the workout and on rest days", isOn: $settings.showsCardio)
                Divider()
                SettingsSwitch(title: "Sets per muscle", detail: "How much each muscle got this week", isOn: $settings.showsMuscles)
                Divider()
                SettingsSwitch(title: "Goal and weight", detail: "Leaner, hold or build", isOn: $settings.showsBody)
                if model.crew.isAvailable {
                    Divider()
                    SettingsSwitch(title: "Crew", detail: "Duel, goals and machines with your people", isOn: $settings.showsCrew)
                }
            }
        }
        // A part that was switched on later needs its own permission. iOS only asks for what is new.
        .onChange(of: [settings.showsCardio, settings.showsBody]) {
            if settings.usesHealth { Task { await model.connectHealth() } }
        }
    }
}
