import OSLog
import SwiftUI
import WatchKit

private let trace = Logger(subsystem: "com.krieger2501.encore", category: "Watch")

/// Shows what the iPhone says and sends back what was tapped.
@Observable
final class WatchModel {
    private(set) var state: WatchState?
    /// A tap is on its way.
    private(set) var isWaiting = false
    private(set) var isOffline = false
    /// When cardio was stopped. The question how it was comes after that.
    var cardioEndedAt: Date?

    let pulse = PulseMeter()
    @ObservationIgnored private var link: PhoneLink?
    @ObservationIgnored private var restAlarm: Task<Void, Never>?

    func start() {
        #if DEBUG
            if let example = Example.fromArguments {
                (state, isOffline, cardioEndedAt) = (example.state, example.isOffline, example.cardioEndedAt)
                AppLanguage.current = .german
                pulse.pretend(example.pulse, age: 30)
                return
            }
        #endif
        link = PhoneLink { [weak self] in self?.receive($0) }
        #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("-tour") { Task { await takeTour() } }
        #endif
    }

    func refresh() {
        Task { await perform(.refresh) }
    }

    /// - Returns: Whether the iPhone did it.
    @discardableResult
    func perform(_ action: WatchAction) async -> Bool {
        guard let link, !isWaiting else { return false }
        isWaiting = true
        defer { isWaiting = false }
        guard let new = await link.send(action) else {
            isOffline = true
            return false
        }
        receive(new)
        return true
    }

    private func receive(_ new: WatchState) {
        isOffline = false
        guard new.sentAt >= state?.sentAt ?? .distantPast else { return }
        AppLanguage.current = new.language
        state = new
        trace.notice("Now showing: \(new.screen.name, privacy: .public)")
        if case .cardio = new.screen {} else { cardioEndedAt = nil }
        setRestAlarm()
        if new.isTraining { pulse.start() } else { pulse.stop() }
    }

    /// A tap on the wrist when the rest is over, also with the arm down.
    private func setRestAlarm() {
        restAlarm?.cancel()
        guard case .set(let next) = state?.screen, let end = next.rest?.upperBound, end > .now else { return }
        restAlarm = Task {
            guard (try? await Task.sleep(for: .seconds(end.timeIntervalSinceNow))) != nil else { return }
            WKInterfaceDevice.current().play(.notification)
        }
    }
}

extension WatchState.Screen {
    /// For the log. No loads and no names.
    var name: String {
        switch self {
        case .setup: "setup"
        case .start: "start"
        case .set(let next): next.rest == nil ? "set \(next.number)" : "rest before set \(next.number)"
        case .allDone: "all done"
        case .needsPhone: "needs iPhone"
        case .cardio: "cardio"
        }
    }
}
