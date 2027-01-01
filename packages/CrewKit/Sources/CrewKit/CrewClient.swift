import Foundation

#if canImport(FoundationNetworking)
    import FoundationNetworking
#endif

/// Talks to the crew server.
public struct CrewClient: CrewService {
    public typealias Transport = @Sendable (URLRequest) async throws -> (Data, Int)

    private let address: URL
    private let token: @Sendable () -> String?
    private let transport: Transport

    /// - Parameters:
    ///   - token: Asked before every call, because it appears with the first crew.
    ///   - transport: Only replaced in tests.
    public init(address: URL, token: @escaping @Sendable () -> String?, transport: Transport? = nil) {
        self.address = address
        self.token = token
        self.transport = transport ?? { request in
            let (data, response) = try await URLSession.shared.data(for: request)
            return (data, (response as? HTTPURLResponse)?.statusCode ?? 0)
        }
    }

    // MARK: - Calls

    public func signUp() async throws -> String {
        struct Account: Decodable { var token: String }
        let account: Account = try await get("POST", "people")
        return account.token
    }

    public func deleteAccount() async throws { try await call("DELETE", "me") }

    public func crews(monday: String, month: String) async throws -> [Crew] {
        struct Answer: Decodable { var crews: [Crew] }
        let answer: Answer = try await get("GET", "crews", query: ["monday": monday, "month": month])
        return answer.crews
    }

    public func create(
        name: String, hasDuel: Bool, hasGoal: Bool, myName: String, shares: CrewShares
    ) async throws -> UUID {
        struct Wish: Encodable { var name: String, hasDuel: Bool, hasGoal: Bool, myName: String, shares: CrewShares }
        let created: Created = try await get(
            "POST", "crews", body: Wish(name: name, hasDuel: hasDuel, hasGoal: hasGoal, myName: myName, shares: shares))
        return created.id
    }

    public func change(_ crew: UUID, name: String, hasDuel: Bool, hasGoal: Bool) async throws {
        struct Wish: Encodable { var name: String, hasDuel: Bool, hasGoal: Bool }
        try await call("PUT", "crews/\(crew)", body: Wish(name: name, hasDuel: hasDuel, hasGoal: hasGoal))
    }

    public func renewCode(of crew: UUID) async throws { try await call("POST", "crews/\(crew)/code") }

    public func invitation(code: String) async throws -> Invitation {
        try await get("GET", "invitations", code)
    }

    public func join(code: String, myName: String, shares: CrewShares) async throws -> UUID {
        struct Wish: Encodable { var code: String, myName: String, shares: CrewShares }
        let created: Created = try await get("POST", "memberships", body: Wish(code: code, myName: myName, shares: shares))
        return created.id
    }

    public func changeMe(in crew: UUID, name: String, shares: CrewShares) async throws {
        struct Wish: Encodable { var name: String, shares: CrewShares }
        try await call("PUT", "crews/\(crew)/me", body: Wish(name: name, shares: shares))
    }

    public func remove(_ member: UUID, from crew: UUID) async throws {
        try await call("DELETE", "crews/\(crew)/members/\(member)")
    }

    public func allowNotices(from crew: UUID, device: String) async throws {
        try await call("PUT", "crews/\(crew)/notices", body: ["device": device])
    }

    public func stopNotices(from crew: UUID) async throws { try await call("DELETE", "crews/\(crew)/notices") }

    public func send(_ progress: CrewProgress) async throws { try await call("PUT", "progress", body: progress) }
    public func send(_ news: CrewNews) async throws { try await call("POST", "events", body: news) }

    public func setCheer(_ isOn: Bool, for event: UUID, in crew: UUID) async throws {
        try await call(isOn ? "PUT" : "DELETE", "crews/\(crew)/events/\(event)/cheer")
    }

    public func gym(_ gym: UUID, in crew: UUID) async throws -> SharedGym { try await get("GET", "crews/\(crew)/gyms/\(gym)") }

    public func share(_ gym: SharedGym, id: UUID, in crew: UUID) async throws {
        try await call("PUT", "crews/\(crew)/gyms/\(id)", body: gym)
    }

    public func unshare(_ gym: UUID, in crew: UUID) async throws { try await call("DELETE", "crews/\(crew)/gyms/\(gym)") }

    public func plan(of member: UUID, in crew: UUID) async throws -> CrewPlan {
        try await get("GET", "crews/\(crew)/plans/\(member)")
    }

    public func share(_ plan: CrewPlan, in crew: UUID) async throws { try await call("PUT", "crews/\(crew)/plan", body: plan) }
    public func unsharePlan(in crew: UUID) async throws { try await call("DELETE", "crews/\(crew)/plan") }

    // MARK: - Transport

    private struct Created: Decodable { var id: UUID }
    private struct Nothing: Encodable {}
    private struct Refusal: Decodable { var reason: String }

    private func call(_ method: String, _ path: String, body: (some Encodable)? = Nothing?.none) async throws {
        _ = try await data(method, path, nil, [:], body)
    }

    private func get<Answer: Decodable>(
        _ method: String, _ path: String, _ last: String? = nil, query: [String: String] = [:],
        body: (some Encodable)? = Nothing?.none
    ) async throws -> Answer {
        let data = try await data(method, path, last, query, body)
        do {
            return try Self.decoder.decode(Answer.self, from: data)
        } catch {
            throw CrewError.unreadable
        }
    }

    /// - Parameter last: A part of the path that somebody typed. It never becomes more than one part.
    private func data(
        _ method: String, _ path: String, _ last: String?, _ query: [String: String], _ body: (some Encodable)?
    ) async throws -> Data {
        var url = address.appending(path: "v1/\(path.lowercased())")
        if let last { url.append(component: last.filter { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-") }) }
        if !query.isEmpty { url.append(queryItems: query.sorted { $0.key < $1.key }.map(URLQueryItem.init)) }
        var request = URLRequest(url: url, timeoutInterval: 15)
        request.httpMethod = method
        if let token = token() { request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization") }
        if let body {
            request.httpBody = try JSONEncoder().encode(body)
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        let data: Data
        let status: Int
        do {
            (data, status) = try await transport(request)
        } catch {
            throw CrewError.offline
        }
        switch status {
        case 200..<300: return data
        case 401: throw CrewError.noAccount
        case 400..<500:
            throw CrewError.refused((try? JSONDecoder().decode(Refusal.self, from: data))?.reason ?? "")
        default: throw CrewError.offline
        }
    }

    /// The server sends fractions of a second, which the plain ISO strategy does not read.
    private static var decoder: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let text = try decoder.singleValueContainer().decode(String.self)
            let precise = Date.ISO8601FormatStyle(includingFractionalSeconds: true)
            if let date = (try? precise.parse(text)) ?? (try? Date.ISO8601FormatStyle().parse(text)) { return date }
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "not a date"))
        }
        return decoder
    }
}
