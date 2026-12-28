import HealthKit
import SwiftUI
import WatchKit

@main
struct EncoreWatchApp: App {
    @WKApplicationDelegateAdaptor private var delegate: Delegate

    var body: some Scene {
        WindowGroup { RootView().environment(delegate.model) }
    }
}

/// The iPhone opens the app here when training starts there.
final class Delegate: NSObject, WKApplicationDelegate {
    let model = WatchModel()

    func applicationDidFinishLaunching() { model.start() }

    func applicationDidBecomeActive() { model.refresh() }

    func handle(_ workoutConfiguration: HKWorkoutConfiguration) { model.refresh() }
}
