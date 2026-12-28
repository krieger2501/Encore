import OSLog
import WatchConnectivity

nonisolated private let trace = Logger(subsystem: "com.krieger2501.encore", category: "Watch")

/// The connection to the iPhone. A message wakes Encore there, even with the screen off.
final class PhoneLink: NSObject {
    private let onState: @MainActor (WatchState) -> Void

    init(onState: @escaping @MainActor (WatchState) -> Void) {
        self.onState = onState
        super.init()
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    /// `nil` if the iPhone is out of reach.
    func send(_ action: WatchAction) async -> WatchState? {
        // Right after the start the connection needs a moment.
        for _ in 0..<20 where WCSession.default.activationState != .activated || !WCSession.default.isReachable {
            try? await Task.sleep(for: .milliseconds(150))
        }
        let session = WCSession.default
        guard session.activationState == .activated else {
            trace.notice("Not activated, iPhone app installed: \(session.isCompanionAppInstalled)")
            return nil
        }
        if !session.isReachable { trace.notice("Not reachable, iPhone app installed: \(session.isCompanionAppInstalled)") }
        return await withCheckedContinuation { continuation in
            WCSession.default.sendMessage(WatchMessage.encode(action)) { reply in
                continuation.resume(returning: WatchMessage.decode(WatchState.self, from: reply))
            } errorHandler: { error in
                trace.notice("No answer: \(error.localizedDescription, privacy: .public)")
                continuation.resume(returning: nil)
            }
        }
    }

    nonisolated private func receive(_ message: [String: Any]) {
        guard let state = WatchMessage.decode(WatchState.self, from: message) else { return }
        Task { @MainActor in onState(state) }
    }
}

/// WatchConnectivity calls from its own queue.
extension PhoneLink: WCSessionDelegate {
    nonisolated func session(_ session: WCSession, activationDidCompleteWith state: WCSessionActivationState, error: (any Error)?) {
        // The last state that arrived, until the iPhone answers.
        receive(session.receivedApplicationContext)
    }

    nonisolated func session(_ session: WCSession, didReceiveApplicationContext context: [String: Any]) { receive(context) }

    nonisolated func session(_ session: WCSession, didReceiveMessage message: [String: Any]) { receive(message) }
}
