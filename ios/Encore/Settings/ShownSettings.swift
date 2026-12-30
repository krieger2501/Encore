import SwiftUI

/// The parts of Encore that can be switched off. Nothing is deleted by that.
struct ShownSettings: View {
    @Environment(AppModel.self) private var model

    /// Which parts are on, for the line in the settings.
    static func parts(of model: AppModel) -> [Bool] {
        let settings = model.settings
        let always = [
            settings.showsSuggestions, settings.showsCardio, settings.showsMuscles, settings.showsBody, settings.showsProtein,
            settings.showsWaist,
        ]
        return always + (model.crew.isAvailable ? [settings.showsCrew] : [])
    }

    var body: some View {
        @Bindable var settings = model.settings

        SettingsPage(title: "What Encore shows", detail: "Off means quiet: no card, no question, no notification.") {
            group("While training") {
                SettingsSwitch(title: "Next weight", detail: "A suggestion with the reason", isOn: $settings.showsSuggestions)
                Divider()
                SettingsSwitch(title: "Cardio", detail: "After the workout and on rest days", isOn: $settings.showsCardio)
                Divider()
                SettingsSwitch(title: "Sets per muscle", detail: "How much each muscle got this week", isOn: $settings.showsMuscles)
            }
            group("Your body") {
                SettingsSwitch(title: "Goal and weight", detail: "Leaner, hold or build", isOn: $settings.showsBody)
                Divider()
                SettingsSwitch(title: "Protein", detail: "One tap per portion on the Today tab", isOn: $settings.showsProtein)
                Divider()
                SettingsSwitch(title: "Waist", detail: "Every two weeks, part of the goal", isOn: $settings.showsWaist)
            }
            if model.crew.isAvailable {
                group("With others") {
                    SettingsSwitch(title: "Crew", detail: "Duel, goals and machines with your people", isOn: $settings.showsCrew)
                }
            }
        }
        // A part that was switched on later needs its own permission. iOS only asks for what is new.
        .onChange(of: [settings.showsCardio, settings.showsBody, settings.showsWaist]) {
            if settings.usesHealth { Task { await model.connectHealth() } }
        }
        .onChange(of: settings.showsWaist) { _, isOn in if isOn { settings.showsBody = true } }
    }

    private func group(_ title: LocalizedStringKey, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionTitle(title)
            SettingsCard(content: content)
        }
    }
}
