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
        let answer = Answer()
        session.sendMessage(WatchMessage.encode(action)) { reply in
            let state = WatchMessage.decode(WatchState.self, from: reply)
            Task { @MainActor in answer.give(state) }
        } errorHandler: { error in
            trace.notice("No answer: \(error.localizedDescription, privacy: .public)")
            Task { @MainActor in answer.give(nil) }
        }
        // Sometimes neither an answer nor an error comes. Nobody should wait for that with a bar in their hands.
        Task {
            try? await Task.sleep(for: .seconds(10))
            answer.give(nil)
        }
        return await answer.value()
    }

    nonisolated private func receive(_ message: [String: Any]) {
        guard let state = WatchMessage.decode(WatchState.self, from: message) else { return }
        Task { @MainActor in onState(state) }
    }
}

/// The first answer counts, whatever comes after it.
private final class Answer {
    private var result: WatchState??
    private var continuation: CheckedContinuation<WatchState?, Never>?

    func give(_ state: WatchState?) {
        guard result == nil else { return }
        result = .some(state)
        continuation?.resume(returning: state)
    }

    func value() async -> WatchState? {
        if let result { return result }
        return await withCheckedContinuation { continuation = $0 }
    }
}

/// WatchConnectivity calls from its own queue.
extension PhoneLink: WCSessionDelegate {
    nonisolated func session(_ session: WCSession, activationDidCompleteWith state: WCSessionActivationState, error: (any Error)?) {
        // The last state that arrived, until the iPhone answers.
        receive(session.receivedApplicationContext)
    }

    nonisolated func sessionReachabilityDidChange(_ session: WCSession) {
        trace.notice("iPhone reachable: \(session.isReachable)")
    }

    nonisolated func session(_ session: WCSession, didReceiveApplicationContext context: [String: Any]) { receive(context) }

    nonisolated func session(_ session: WCSession, didReceiveMessage message: [String: Any]) { receive(message) }
}
