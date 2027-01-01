import Foundation

/// Everything the app can ask for. The real one talks to the server, another one lives in memory for tests.
public protocol CrewService: Sendable {
    /// Creates an account and returns its token.
    func signUp() async throws -> String
    /// Deletes the account and everything that belongs to it.
    func deleteAccount() async throws

    /// - Parameters:
    ///   - monday: The first day of this week, like "2026-12-28".
    ///   - month: The first day of this month.
    func crews(monday: String, month: String) async throws -> [Crew]
    func create(name: String, hasDuel: Bool, hasGoal: Bool, myName: String, shares: CrewShares) async throws -> UUID
    func change(_ crew: UUID, name: String, hasDuel: Bool, hasGoal: Bool) async throws
    func renewCode(of crew: UUID) async throws
    func invitation(code: String) async throws -> Invitation
    func join(code: String, myName: String, shares: CrewShares) async throws -> UUID
    func changeMe(in crew: UUID, name: String, shares: CrewShares) async throws
    /// Leaving is removing yourself.
    func remove(_ member: UUID, from crew: UUID) async throws

    /// From then on this crew may send notices to this iPhone. Calling it again only refreshes the address.
    func allowNotices(from crew: UUID, device: String) async throws
    func stopNotices(from crew: UUID) async throws

    func send(_ progress: CrewProgress) async throws
    func send(_ news: CrewNews) async throws
    func setCheer(_ isOn: Bool, for event: UUID, in crew: UUID) async throws

    func gym(_ gym: UUID, in crew: UUID) async throws -> SharedGym
    func share(_ gym: SharedGym, id: UUID, in crew: UUID) async throws
    func unshare(_ gym: UUID, in crew: UUID) async throws

    func plan(of member: UUID, in crew: UUID) async throws -> CrewPlan
    /// Takes the place of the one shared before.
    func share(_ plan: CrewPlan, in crew: UUID) async throws
    func unsharePlan(in crew: UUID) async throws
}

public enum CrewError: Error, Equatable, Sendable {
    /// No connection, or the server does not answer.
    case offline
    /// The account does not exist any more.
    case noAccount
    /// The server said no, with its reason.
    case refused(String)
    /// An answer nobody understands. Most likely the app is too old.
    case unreadable
}
