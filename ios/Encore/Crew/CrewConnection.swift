import CrewKit
import Foundation
import Security

/// The server, the token for it and the last answer.
struct CrewConnection {
    /// Reads and writes the token.
    struct Token {
        let read: @Sendable () -> String?
        let write: (String?) -> Void
    }

    let service: any CrewService
    let token: Token
    /// Where the server is, for links to it.
    let address: URL
    /// Where notices can go. `nil` if this build cannot receive any.
    var device: NoticeDevice?
    /// Where the last answer is kept. `nil` keeps nothing.
    var cache: URL?

    /// - Returns: `nil` if this build has no server.
    static func forApp() -> CrewConnection? {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-inMemory") { return forTests() }
        #endif
        guard let host = Bundle.main.object(forInfoDictionaryKey: "CrewServer") as? String, !host.isEmpty else { return nil }
        // Only a server on the own Mac works without encryption.
        let scheme = host.hasPrefix("localhost") ? "http" : "https"
        guard let address = URL(string: "\(scheme)://\(host)") else { return nil }
        let token = Token(read: Keychain.read, write: Keychain.write)
        return CrewConnection(
            service: CrewClient(address: address, token: token.read), token: token, address: address,
            device: .forApp(), cache: .applicationSupportDirectory.appending(path: "Encore/crews.json"))
    }

    #if DEBUG
    private static func forTests() -> CrewConnection? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "-crew"), index + 1 < arguments.count,
            let address = URL(string: "https://crew.example.org")
        else { return nil }
        let hasCrews = arguments[index + 1] == "examples"
        let key = "testCrewToken"
        let token = Token { UserDefaults.standard.string(forKey: key) } write: { UserDefaults.standard.set($0, forKey: key) }
        token.write(hasCrews ? "test" : nil)
        // The simulator would ask with an alert, and has no address.
        let device = arguments.contains("-notices") ? NoticeDevice { true } address: { "test" } silence: {} : nil
        return CrewConnection(service: CrewInMemory(hasCrews: hasCrews), token: token, address: address, device: device)
    }
    #endif

    func readCache() -> [Crew] {
        guard let cache, let data = try? Data(contentsOf: cache) else { return [] }
        return (try? JSONDecoder().decode([Crew].self, from: data)) ?? []
    }

    func writeCache(_ crews: [Crew]) {
        guard let cache else { return }
        try? JSONEncoder().encode(crews).write(to: cache, options: .atomic)
    }
}

/// Keeps the token. It moves to a new iPhone through the iCloud keychain.
private nonisolated enum Keychain {
    private static var item: [CFString: Any] {
        [
            kSecClass: kSecClassGenericPassword, kSecAttrService: "encore.crew", kSecAttrAccount: "token",
            kSecAttrSynchronizable: true,
        ]
    }

    @Sendable static func read() -> String? {
        var query = item
        query[kSecReturnData] = true
        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess, let data = result as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    static func write(_ token: String?) {
        SecItemDelete(item as CFDictionary)
        guard let token else { return }
        var new = item
        new[kSecValueData] = Data(token.utf8)
        // Encore also syncs right after a restart, before anybody looked at the screen.
        new[kSecAttrAccessible] = kSecAttrAccessibleAfterFirstUnlock
        SecItemAdd(new as CFDictionary, nil)
    }
}
