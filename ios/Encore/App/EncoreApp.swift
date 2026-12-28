import SwiftUI
import TrainingStore

@main
struct EncoreApp: App {
    @State private var model = Result {
        let model = try AppModel(store: .forApp())
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-ready") { model.setUpForTests() }
        #endif
        return model
    }

    init() {
        // UI tests do not wait for sheets to slide in.
        if ProcessInfo.processInfo.arguments.contains("-inMemory") { UIView.setAnimationsEnabled(false) }
        applyNavigationTitleStyle()
    }

    var body: some Scene {
        WindowGroup {
            switch model {
            case .success(let model):
                RootView().environment(model)
            case .failure:
                ContentUnavailableView(
                    "Your data could not be opened",
                    systemImage: "externaldrive.badge.exclamationmark",
                    description: Text("Nothing was deleted. Restart Encore and try again.")
                )
            }
        }
    }
}

extension TrainingStore {
    fileprivate static func forApp() throws -> TrainingStore {
        // UI tests start with an empty app every time.
        if ProcessInfo.processInfo.arguments.contains("-inMemory") {
            if let id = Bundle.main.bundleIdentifier { UserDefaults.standard.removePersistentDomain(forName: id) }
            return try .inMemory()
        }
        return try .open(at: .applicationSupportDirectory.appending(path: "Encore/encore.sqlite"))
    }
}

#if DEBUG
extension AppModel {
    /// What the setup guide saves if the user only taps "Continue". Saves UI tests half a minute each.
    fileprivate func setUpForTests() {
        let draft = SetupDraft()
        let gym = Gym(name: localized("My gym"), equipment: draft.equipment)
        save { try $0.setUp(plan: draft.localizedTemplate, gym: gym, machines: draft.machines(in: gym)) }
        currentGymID = gym.id
    }
}
#endif
