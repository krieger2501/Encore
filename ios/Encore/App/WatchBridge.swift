import HealthKit
import OSLog
import WatchConnectivity

nonisolated private let trace = Logger(subsystem: "com.krieger2501.encore", category: "Watch")

/// Talks to the Watch. Without one nothing here does anything.
///
/// A tap on the Watch wakes the app in the background, so the iPhone can stay in the pocket.
@MainActor
final class WatchBridge: NSObject {
    /// Carries out a tap and says how things are afterwards.
    private let perform: @MainActor (WatchAction) async -> WatchState
    private var sent: WatchState?

    init(perform: @escaping @MainActor (WatchAction) async -> WatchState) {
        self.perform = perform
        super.init()
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    private var session: WCSession? {
        guard WCSession.isSupported(), WCSession.default.activationState == .activated, WCSession.default.isWatchAppInstalled else {
            return nil
        }
        return .default
    }

    /// The Watch gets the newest state even if it is asleep. When it is awake, it gets it right away.
    func show(_ state: WatchState) {
        guard let session, !state.hasSameContent(as: sent) else { return }
        sent = state
        let message = WatchMessage.encode(state)
        try? session.updateApplicationContext(message)
        if session.isReachable { session.sendMessage(message, replyHandler: nil) { _ in } }
    }

    /// Opens Encore on the Watch when training starts here, so the pulse is measured from the beginning.
    func openOnWatch(isCardio: Bool) {
        guard session != nil else { return }
        let configuration = HKWorkoutConfiguration()
        configuration.activityType = isCardio ? .mixedCardio : .traditionalStrengthTraining
        configuration.locationType = .indoor
        Task { try? await HKHealthStore().startWatchApp(toHandle: configuration) }
    }

    fileprivate func answer(_ action: WatchAction) async -> WatchState {
        let state = await perform(action)
        sent = state
        try? session?.updateApplicationContext(WatchMessage.encode(state))
        return state
    }
}

/// WatchConnectivity calls from its own queue.
extension WatchBridge: WCSessionDelegate {
    nonisolated func session(_ session: WCSession, activationDidCompleteWith state: WCSessionActivationState, error: (any Error)?) {
        refresh()
    }

    nonisolated func sessionWatchStateDidChange(_ session: WCSession) {
        trace.notice("Watch app installed: \(session.isWatchAppInstalled)")
        refresh()
    }

    nonisolated func sessionReachabilityDidChange(_ session: WCSession) {
        trace.notice("Watch reachable: \(session.isReachable)")
    }

    nonisolated func sessionDidBecomeInactive(_ session: WCSession) {}

    /// Another Watch was chosen.
    nonisolated func sessionDidDeactivate(_ session: WCSession) { WCSession.default.activate() }

    nonisolated func session(
        _ session: WCSession, didReceiveMessage message: [String: Any], replyHandler: @escaping ([String: Any]) -> Void
    ) {
        let action = WatchMessage.decode(WatchAction.self, from: message) ?? .refresh
        // The system hands the closure over and never touches it again.
        nonisolated(unsafe) let reply = replyHandler
        Task { @MainActor in reply(WatchMessage.encode(await answer(action))) }
    }

    nonisolated private func refresh() {
        Task { @MainActor in _ = await answer(.refresh) }
    }
}
