import SwiftUI
import TrainingStore

@main
struct EncoreApp: App {
    @State private var model = Result { try AppModel(store: .forApp()) }

    init() {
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
