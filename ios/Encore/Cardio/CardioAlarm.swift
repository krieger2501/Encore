import ActivityKit
import Foundation
import TrainingCore
import UserNotifications

/// Tells the user when the next part begins, also with the iPhone locked, and shows the time on the Lock Screen.
enum CardioAlarm {
    private static let prefix = "cardio-"
    /// iOS keeps at most 64 notifications of one app.
    private static let most = 40
    private static let isEnabled = !ProcessInfo.processInfo.arguments.contains("-inMemory")

    static func schedule(_ running: RunningCardio) {
        guard isEnabled else { return }
        let now = Date.now.timeIntervalSinceReferenceDate
        let changes = running.clock.isPaused ? [] : running.clock.changes(at: now)
        let requests = changes.prefix(most).enumerated().map { index, change in
            let content = UNMutableNotificationContent()
            content.title = change.phase.map(text) ?? localized("Cardio done")
            if let speed = change.phase?.speed { content.body = "\(speedNumber(speed)) km/h" }
            content.sound = .default
            content.interruptionLevel = .timeSensitive
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(1, change.seconds), repeats: false)
            return UNNotificationRequest(identifier: "\(prefix)\(index)", content: content, trigger: trigger)
        }
        let left = changes.last?.seconds
        Task {
            let center = UNUserNotificationCenter.current()
            center.removePendingNotificationRequests(withIdentifiers: (0..<most).map { "\(prefix)\($0)" })
            if (try? await center.requestAuthorization(options: [.alert, .sound])) == true {
                for request in requests { try? await center.add(request) }
            }
            if let left { await show(running, left: left) } else { await endActivities() }
        }
    }

    static func cancel() {
        guard isEnabled else { return }
        UNUserNotificationCenter.current().removePendingNotificationRequests(
            withIdentifiers: (0..<most).map { "\(prefix)\($0)" })
        Task { await endActivities() }
    }

    private static func text(_ phase: CardioPhase) -> String {
        switch phase.kind {
        case .fast: localized("Now fast, \(durationLabel(phase.seconds))")
        case .easy: localized("Now easy, \(durationLabel(phase.seconds))")
        case .coolDown: localized("Cool-down, \(durationLabel(phase.seconds))")
        case .warmUp, .steady: localized("Go on, \(durationLabel(phase.seconds))")
        }
    }

    private static func show(_ running: RunningCardio, left: Double) async {
        let total = Double(running.clock.totalSeconds)
        let end = Date.now.addingTimeInterval(left)
        let state = RestAttributes.ContentState(
            start: end.addingTimeInterval(-total), end: end, next: running.kind.name, detail: running.clock.load.summary)
        let content = ActivityContent(state: state, staleDate: end)
        if let shown = Activity<RestAttributes>.activities.first {
            await shown.update(content)
        } else if ActivityAuthorizationInfo().areActivitiesEnabled {
            let attributes = RestAttributes(
                title: localized("Cardio"), overTitle: localized("Cardio done"), symbol: "figure.run")
            _ = try? Activity.request(attributes: attributes, content: content)
        }
    }

    private static func endActivities() async {
        for activity in Activity<RestAttributes>.activities {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
    }
}
