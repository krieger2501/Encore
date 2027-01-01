import CrewKit
import SwiftUI
import UserNotifications

/// This iPhone as a place for notices from a crew. Apple only gives addresses to apps of a paid developer account.
struct NoticeDevice {
    /// Asks the user once. Later it only answers.
    let isAllowed: () async -> Bool
    /// The address, or `nil` without a connection to Apple.
    let address: () async -> String?
    /// Nothing arrives any more until the address is asked for again.
    let silence: () -> Void

    /// - Returns: `nil` if this build cannot receive notices.
    static func forApp() -> NoticeDevice? {
        guard Bundle.main.object(forInfoDictionaryKey: "PaidAccount") as? String == "YES" else { return nil }
        return NoticeDevice {
            // No sound, and no number on the icon.
            (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert])) == true
        } address: {
            await NoticeInbox.shared.address()
        } silence: {
            UIApplication.shared.unregisterForRemoteNotifications()
        }
    }
}

/// What iOS tells about notices. It only speaks to the delegate of the app.
@Observable
final class NoticeInbox {
    static let shared = NoticeInbox()

    /// From a tapped notice, until the crew is on the screen.
    var openedCrew: UUID?

    @ObservationIgnored private var waiting: [CheckedContinuation<String?, Never>] = []

    func address() async -> String? {
        // Without a connection iOS never answers.
        let timeout = Task {
            guard (try? await Task.sleep(for: .seconds(10))) != nil else { return }
            received(nil)
        }
        defer { timeout.cancel() }
        return await withCheckedContinuation { continuation in
            waiting.append(continuation)
            UIApplication.shared.registerForRemoteNotifications()
        }
    }

    fileprivate func received(_ address: String?) {
        let answered = waiting
        waiting = []
        for continuation in answered { continuation.resume(returning: address) }
    }
}

final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(
        _ application: UIApplication, didFinishLaunchingWithOptions options: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        return true
    }

    func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken token: Data) {
        NoticeInbox.shared.received(token.map { String(format: "%02x", $0) }.joined())
    }

    func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: any Error) {
        NoticeInbox.shared.received(nil)
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
        withCompletionHandler done: @escaping () -> Void
    ) {
        // The end of a rest has no crew and only opens the app.
        let crew = (response.notification.request.content.userInfo["crew"] as? String).flatMap(UUID.init)
        if let crew { Task { @MainActor in NoticeInbox.shared.openedCrew = crew } }
        done()
    }
}

/// Asked once per crew. Later it is a switch in the settings of the crew.
struct NoticeQuestion: View {
    @Environment(AppModel.self) private var model
    let crew: Crew

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            TwoLineLabel(
                title: Text("Should Encore tell you?"),
                detail: crew.hasDuel
                    ? Text("When somebody cheers for you, and on Sundays when you are only a few plates behind.")
                    : Text("When somebody cheers for you."))
            HStack(spacing: 8) {
                answer("No, thanks", isOn: false)
                answer("Yes, please", isOn: true)
            }
            .disabled(model.crew.isWorking)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .card()
    }

    private func answer(_ title: LocalizedStringKey, isOn: Bool) -> some View {
        Button {
            Task { await model.crew.answerNotices(isOn, in: crew) }
        } label: {
            Text(title).smallAction(isOn: isOn, fills: true)
        }
        .buttonStyle(.plain)
    }
}
