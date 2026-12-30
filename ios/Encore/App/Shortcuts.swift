import AppIntents

/// Starts the training that is up, from Siri, Spotlight or the Action button.
struct StartWorkoutIntent: AppIntent {
    static let title: LocalizedStringResource = "Start workout"
    static let description = IntentDescription("Starts the training that is up today, or goes back to the one that is running.")
    static let supportedModes: IntentModes = .foreground

    /// Set when the app starts, see `AppModel`.
    @MainActor static var perform: (@MainActor () -> Void)?

    @MainActor func perform() async throws -> some IntentResult {
        Self.perform?()
        return .result()
    }
}

struct EncoreShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: StartWorkoutIntent(),
            phrases: ["Start my workout in \(.applicationName)", "Start training with \(.applicationName)"],
            shortTitle: "Start workout", systemImageName: "dumbbell")
    }
}

extension AppModel {
    /// On a rest day, during time off or without a plan there is nothing to start. Today says why.
    func startWhatIsUp() {
        loadIfNeeded()
        tab = .today
        if setup.activeWorkout != nil {
            isTraining = true
        } else if timeOff == nil, !isDoneForToday, let day = currentDay, !day.slots.isEmpty, let gym = currentGym {
            start(day, in: gym)
        }
    }
}
