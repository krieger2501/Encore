import ActivityKit
import Foundation
import UserNotifications

/// Shows the workout on the Lock Screen and tells the user when the rest is over.
enum WorkoutAlarm {
    private static let id = "rest"
    /// UI tests only show the Lock Screen when they look at it.
    private static let showsActivity = !isTesting || ProcessInfo.processInfo.arguments.contains("-lockScreen")
    private static let isTesting = ProcessInfo.processInfo.arguments.contains("-inMemory")
    private static var scheduled: UNNotificationRequest?

    static func show(_ state: WorkoutAttributes.ContentState) async {
        if !isTesting { await announce(state) }
        guard showsActivity else { return }
        // Without permission nothing happens, the clock in the app is enough.
        let content = ActivityContent(state: state, staleDate: state.rest?.upperBound)
        if let running = Activity<WorkoutAttributes>.activities.first {
            await running.update(content)
        } else if ActivityAuthorizationInfo().areActivitiesEnabled {
            _ = try? Activity.request(attributes: WorkoutAttributes(endRest: localized("End rest")), content: content)
        }
    }

    static func end() async {
        cancelAnnouncement()
        for activity in Activity<WorkoutAttributes>.activities {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
    }

    private static func announce(_ state: WorkoutAttributes.ContentState) async {
        guard let end = state.rest?.upperBound, end > .now else { return cancelAnnouncement() }
        let content = UNMutableNotificationContent()
        content.title = localized("Rest is over")
        content.body = [state.name, state.value].filter { !$0.isEmpty }.joined(separator: ", ")
        content.sound = .default
        content.interruptionLevel = .active
        content.threadIdentifier = "\(Int(end.timeIntervalSinceReferenceDate))"
        // Picking another weight changes a lot on the screen, but rarely the announcement.
        guard scheduled?.content.threadIdentifier != content.threadIdentifier || scheduled?.content.body != content.body else { return }
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(1, end.timeIntervalSinceNow), repeats: false)
        let request = UNNotificationRequest(identifier: id, content: content, trigger: trigger)
        scheduled = request
        let center = UNUserNotificationCenter.current()
        guard (try? await center.requestAuthorization(options: [.alert, .sound])) == true else { return }
        try? await center.add(request)
    }

    private static func cancelAnnouncement() {
        guard scheduled != nil || !isTesting else { return }
        scheduled = nil
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [id])
    }
}
