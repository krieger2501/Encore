import ActivityKit
import Foundation
import TrainingStore
import UserNotifications

/// Counts the rest down on the Lock Screen and tells the user when it is over.
enum RestAlarm {
    private static let id = "rest"
    private static let isEnabled = !ProcessInfo.processInfo.arguments.contains("-inMemory")

    /// - Parameters:
    ///   - next: The exercise that follows.
    ///   - detail: What to do there, like "Set 2, 45 kg".
    static func schedule(in seconds: Int, next: String, detail: String) {
        guard isEnabled, seconds > 0 else { return }
        notify(in: seconds, "\(next), \(detail)")
        let now = Date.now
        let state = RestAttributes.ContentState(
            start: now, end: now.addingTimeInterval(TimeInterval(seconds)), next: next, detail: detail)
        Task { await show(state) }
    }

    /// For exercises in turns: the partner follows at once, the rest comes after both.
    static func scheduleTurn(_ turn: WorkoutLog.Turn, in seconds: Int) {
        guard turn.isAfterRest else { return cancel() }
        schedule(
            in: seconds, next: turn.exercise.slot.name, detail: localized("Set \(turn.exercise.sets.count + 1)"))
    }

    static func cancel() {
        guard isEnabled else { return }
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [id])
        Task { await endActivities() }
    }

    private static func notify(in seconds: Int, _ text: String) {
        let content = UNMutableNotificationContent()
        content.title = localized("Rest is over")
        content.body = text
        content.sound = .default
        content.interruptionLevel = .active
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: TimeInterval(seconds), repeats: false)
        let request = UNNotificationRequest(identifier: id, content: content, trigger: trigger)
        Task {
            let center = UNUserNotificationCenter.current()
            guard (try? await center.requestAuthorization(options: [.alert, .sound])) == true else { return }
            try? await center.add(request)
        }
    }

    /// Updates the running timer or starts one. Without permission nothing happens, the timer in the app is enough.
    private static func show(_ state: RestAttributes.ContentState) async {
        let content = ActivityContent(state: state, staleDate: state.end)
        if let running = Activity<RestAttributes>.activities.first {
            await running.update(content)
        } else if ActivityAuthorizationInfo().areActivitiesEnabled {
            let attributes = RestAttributes(title: localized("Rest"), overTitle: localized("Rest is over"))
            _ = try? Activity.request(attributes: attributes, content: content)
        }
    }

    private static func endActivities() async {
        for activity in Activity<RestAttributes>.activities {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
    }
}
