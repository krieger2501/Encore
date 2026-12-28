import WatchConnectivity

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
        guard WCSession.default.activationState == .activated else { return nil }
        return await withCheckedContinuation { continuation in
            WCSession.default.sendMessage(WatchMessage.encode(action)) { reply in
                continuation.resume(returning: WatchMessage.decode(WatchState.self, from: reply))
            } errorHandler: { _ in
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
