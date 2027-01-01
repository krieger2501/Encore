import Foundation

/// A link that opens the app where somebody joins a crew. The server shows a page for it, see `server/src/invitation.ts`.
public enum InvitationLink {
    /// Works with every Apple account. Messengers do not make it tappable, so only the page uses it.
    public static let scheme = "encore"

    public static func url(server: URL, code: String) -> URL {
        server.appending(path: "join").appending(path: code)
    }

    /// - Returns: `nil` if this is no invitation. Whether the code exists is for the server to say.
    public static func code(in url: URL) -> String? {
        let isOwn = url.scheme == scheme && url.host() == "join"
        let parts = (isOwn ? ["join"] : []) + url.pathComponents.filter { $0 != "/" }
        guard isOwn || url.scheme == "https" || url.scheme == "http", parts.count == 2, parts[0] == "join",
            parts[1].wholeMatch(of: /[A-Za-z]{2,12}-[0-9]{6}/) != nil
        else { return nil }
        return parts[1].uppercased()
    }
}
