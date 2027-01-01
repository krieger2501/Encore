import CrewKit
import Foundation
import Observation
import TrainingCore

/// All crews of this person, and everything the app does with them.
@Observable
final class CrewModel {
    /// What the server said last. Also there without a connection.
    private(set) var crews: [Crew]
    private(set) var isOffline = false
    /// A call that somebody waits for is on its way.
    private(set) var isWorking = false
    /// Why the last call did not work, in words for the user.
    var failure: String?
    var pickedID: UUID? {
        didSet { UserDefaults.standard.set(pickedID?.uuidString, forKey: Keys.picked) }
    }

    /// From a link somebody tapped, until the screen for joining took it.
    var invitedCode: String?

    /// Everything that a crew may learn about this person's training, asked right before sending.
    @ObservationIgnored var ownNumbers: () -> (progress: CrewProgress, news: [CrewNews]) = {
        (CrewProgress(weeks: [], months: []), [])
    }

    @ObservationIgnored private let connection: CrewConnection?
    /// Calls that belong together run one after the other.
    @ObservationIgnored private var lastSync: Task<Void, Never>?
    @ObservationIgnored private var lastSent: CrewProgress?
    /// Once per start of the app.
    @ObservationIgnored private var hasRefreshedAddress = false

    private enum Keys {
        static let picked = "pickedCrewID"
        static let name = "crewName"
        static let news = "crewNews"
        static let seenWeeks = "crewSeenWeeks"
        static let answeredWeek = "crewAnsweredWeek"
        static let noticeAnswers = "crewNoticeAnswers"
        static let noticeAddress = "crewNoticeAddress"
        static let duelHint = "crewDuelHint"
    }

    init(connection: CrewConnection?) {
        self.connection = connection
        crews = connection?.readCache() ?? []
        pickedID = UserDefaults.standard.string(forKey: Keys.picked).flatMap(UUID.init)
        duelHint = UserDefaults.standard.string(forKey: Keys.duelHint)
    }

    /// Without a server the app does not mention crews at all.
    var isAvailable: Bool { connection != nil }

    var current: Crew? { crews.first { $0.id == pickedID } ?? crews.first }

    /// The name used last time.
    var lastName: String { UserDefaults.standard.string(forKey: Keys.name) ?? "" }

    // MARK: - In step with the server

    /// Sends what is new and reads what the others did. Never disturbs, it simply tries again next time.
    func sync() async {
        let previous = lastSync
        let task = Task {
            await previous?.value
            await exchange()
        }
        lastSync = task
        await task.value
    }

    private func exchange() async {
        guard let connection, connection.token.read() != nil else { return }
        let (progress, news) = ownNumbers()
        do {
            if progress != lastSent {
                try await connection.service.send(progress)
                lastSent = progress
            }
            if let known = knownNews {
                for item in news where !known.contains(item.key) { try await connection.service.send(item) }
            }
            knownNews = (knownNews ?? []).union(news.map(\.key))
            let monday = Calendar.crew.monday(of: .now)
            let month = Calendar.crew.firstOfMonth(of: .now)
            crews = try await connection.service.crews(monday: Calendar.crew.crewDay(monday), month: Calendar.crew.crewDay(month))
            connection.writeCache(crews)
            answeredWeek = thisWeek
            isOffline = false
            refreshAddress()
        } catch CrewError.noAccount {
            forget()
        } catch {
            isOffline = true
        }
    }

    /// What was reached before the first crew stays between the user and the app.
    private var knownNews: Set<String>? {
        get { UserDefaults.standard.stringArray(forKey: Keys.news).map(Set.init) }
        set { UserDefaults.standard.set(newValue.map(Array.init), forKey: Keys.news) }
    }

    private func forget() {
        connection?.token.write(nil)
        connection?.writeCache([])
        crews = []
        (lastSent, knownNews, noticeAddress) = (nil, nil, nil)
    }

    /// Runs something the user asked for and reports whether it worked.
    @discardableResult
    private func attempt(_ work: (any CrewService) async throws -> Void) async -> Bool {
        guard let connection, !isWorking else { return false }
        (isWorking, failure) = (true, nil)
        defer { isWorking = false }
        do {
            try await work(connection.service)
            return true
        } catch {
            // The next try starts with a new account.
            if case CrewError.noAccount = error { forget() }
            failure = Self.explanation(of: error)
            return false
        }
    }

    private static func explanation(of error: any Error) -> String {
        guard case CrewError.refused(let reason) = error else {
            return localized("No connection to the crew. Try again in a moment.")
        }
        return switch reason {
        case "noCode": localized("This code does not exist, or it is too old.")
        case "crewFull": localized("This crew is full. Twelve people fit in.")
        case "tooManyCrews": localized("You are in ten crews already. Leave one first.")
        case "tooManyTries": localized("Too many attempts. Take a break and try again later.")
        case "noCrew", "noMember", "noGym", "noPlan", "noEvent": localized("That is not there any more.")
        default: localized("That did not work.")
        }
    }

    // MARK: - Crews

    func create(name: String, myName: String) async -> Bool {
        let shares = CrewShares.fitting(hasDuel: true, hasGoal: true)
        return await enter(as: myName) {
            try await $0.create(name: name, hasDuel: true, hasGoal: true, myName: myName, shares: shares)
        }
    }

    func link(for code: Crew.Code) -> URL? {
        connection.map { InvitationLink.url(server: $0.address, code: code.text) }
    }

    func invitation(code: String) async -> Invitation? {
        var invitation: Invitation?
        await attempt { service in
            try await signUp(service)
            invitation = try await service.invitation(code: code)
        }
        return invitation
    }

    func join(_ invitation: Invitation, code: String, myName: String) async -> Bool {
        let shares = CrewShares.fitting(hasDuel: invitation.hasDuel, hasGoal: invitation.hasGoal)
        return await enter(as: myName) { try await $0.join(code: code, myName: myName, shares: shares) }
    }

    private func enter(as name: String, _ work: @escaping (any CrewService) async throws -> UUID) async -> Bool {
        let isIn = await attempt { service in
            try await signUp(service)
            let id = try await work(service)
            pickedID = id
            markWeekSeen(id)
        }
        guard isIn else { return false }
        UserDefaults.standard.set(name, forKey: Keys.name)
        if knownNews == nil { knownNews = Set(ownNumbers().news.map(\.key)) }
        await resend()
        return true
    }

    private func signUp(_ service: any CrewService) async throws {
        guard let connection, connection.token.read() == nil else { return }
        connection.token.write(try await service.signUp())
    }

    /// A crew that is new, or may see something new, does not have the numbers yet.
    private func resend() async {
        lastSent = nil
        await sync()
    }

    func change(_ crew: Crew, name: String, hasDuel: Bool, hasGoal: Bool) async {
        let isNowJustDays = !hasDuel && !hasGoal && (crew.hasDuel || crew.hasGoal)
        guard await attempt({ service in
            try await service.change(crew.id, name: name, hasDuel: hasDuel, hasGoal: hasGoal)
            // Days are all that is left. Only one's own, the others decide for themselves.
            if isNowJustDays, let me = crew.myself, var shares = me.shares {
                shares.days = true
                try await service.changeMe(in: crew.id, name: me.name, shares: shares)
            }
        }) else { return }
        await resend()
    }

    func renewCode(of crew: Crew) async {
        if await attempt({ try await $0.renewCode(of: crew.id) }) { await sync() }
    }

    func changeMe(in crew: Crew, name: String, shares: CrewShares) async {
        guard await attempt({ try await $0.changeMe(in: crew.id, name: name, shares: shares) }) else { return }
        await resend()
    }

    func remove(_ member: Crew.Member, from crew: Crew) async {
        if await attempt({ try await $0.remove(member.id, from: crew.id) }) { await sync() }
    }

    /// Without any crew there is no reason for an account.
    func leave(_ crew: Crew) async -> Bool {
        let isLast = crews.count == 1
        guard await attempt({ service in
            try await service.remove(crew.me, from: crew.id)
            if isLast { try await service.deleteAccount() }
        }) else { return false }
        if isLast { forget() } else { await sync() }
        return true
    }

    /// Shows at once and takes it back if it did not arrive.
    func cheer(_ event: Crew.Event, in crew: Crew) async {
        guard let connection, let index = crews.firstIndex(where: { $0.id == crew.id }),
            let place = crews[index].events.firstIndex(where: { $0.id == event.id })
        else { return }
        crews[index].events[place].cheered.toggle()
        do {
            try await connection.service.setCheer(!event.cheered, for: event.id, in: crew.id)
        } catch {
            failure = Self.explanation(of: error)
            await sync()
        }
    }

    // MARK: - Notices

    /// Needs a build that can receive notices, and a server that can send them.
    func offersNotices(_ crew: Crew) -> Bool { connection?.device != nil && crew.notices != nil }

    /// Only once per crew, and not before somebody else is there.
    func asksAboutNotices(_ crew: Crew) -> Bool {
        offersNotices(crew) && crew.notices == false && crew.members.count > 1 && !noticeAnswers.contains(crew.id.uuidString)
    }

    func answerNotices(_ isOn: Bool, in crew: Crew) async {
        if isOn, await !setNotices(true, in: crew) { return }
        noticeAnswers.append(crew.id.uuidString)
    }

    @discardableResult
    func setNotices(_ isOn: Bool, in crew: Crew) async -> Bool {
        guard let device = connection?.device else { return false }
        if isOn, await !device.isAllowed() {
            failure = localized("Your iPhone does not let Encore tell you anything. You can change that in its settings.")
            return false
        }
        let isSaved = await attempt { service in
            guard isOn else { return try await service.stopNotices(from: crew.id) }
            guard let address = await device.address() else { throw CrewError.offline }
            try await service.allowNotices(from: crew.id, device: address)
            noticeAddress = address
        }
        if isSaved { await sync() }
        return isSaved
    }

    /// Crew is switched off in the app, so nothing may come from it. Switched on again, every crew finds this iPhone as before.
    func silence() {
        connection?.device?.silence()
        (noticeAddress, hasRefreshedAddress) = (nil, false)
    }

    /// iOS changes the address now and then, and a new iPhone has another one. Nobody waits for this.
    private func refreshAddress() {
        guard !hasRefreshedAddress, let connection, let device = connection.device else { return }
        let wanting = crews.filter { $0.notices == true }
        guard !wanting.isEmpty else { return }
        hasRefreshedAddress = true
        Task {
            guard let address = await device.address(), address != noticeAddress else { return }
            do {
                for crew in wanting { try await connection.service.allowNotices(from: crew.id, device: address) }
                noticeAddress = address
            } catch {
                hasRefreshedAddress = false
            }
        }
    }

    /// The crews where the question got an answer.
    private var noticeAnswers: [String] = UserDefaults.standard.stringArray(forKey: Keys.noticeAnswers) ?? [] {
        didSet { UserDefaults.standard.set(noticeAnswers, forKey: Keys.noticeAnswers) }
    }

    /// The address the server knows.
    private var noticeAddress: String? {
        get { UserDefaults.standard.string(forKey: Keys.noticeAddress) }
        set { UserDefaults.standard.set(newValue, forKey: Keys.noticeAddress) }
    }

    // MARK: - Gyms

    func gym(_ gym: Crew.Gym, in crew: Crew) async -> SharedGym? {
        var found: SharedGym?
        await attempt { found = try await $0.gym(gym.id, in: crew.id) }
        return found
    }

    func share(_ gym: SharedGym, id: UUID, with crew: Crew) async {
        if await attempt({ try await $0.share(gym, id: id, in: crew.id) }) { await sync() }
    }

    func unshare(_ id: UUID, from crew: Crew) async {
        if await attempt({ try await $0.unshare(id, in: crew.id) }) { await sync() }
    }

    // MARK: - What the plates are for

    /// The week in which somebody saw a duel for the first time, or "read" once they know more.
    private var duelHint: String? {
        didSet { UserDefaults.standard.set(duelHint, forKey: Keys.duelHint) }
    }

    /// One sentence below the columns, in the first week and until the rules were opened.
    var showsDuelHint: Bool { duelHint == nil || duelHint == thisWeek }

    func markDuelSeen() {
        if duelHint == nil { duelHint = thisWeek }
    }

    func markDuelRulesRead() { duelHint = "read" }

    // MARK: - Plans

    func plan(of member: Crew.Member, in crew: Crew) async -> CrewPlan? {
        var found: CrewPlan?
        await attempt { found = try await $0.plan(of: member.id, in: crew.id) }
        return found
    }

    func share(_ plan: CrewPlan, with crew: Crew) async -> Bool {
        guard await attempt({ try await $0.share(plan, in: crew.id) }) else { return false }
        await sync()
        return true
    }

    func unsharePlan(from crew: Crew) async -> Bool {
        guard await attempt({ try await $0.unsharePlan(in: crew.id) }) else { return false }
        await sync()
        return true
    }

    // MARK: - After a workout

    /// What a workout brought in the duel, in the crew where the most happened.
    func gain(before: Int, after: Int) -> DuelGain? {
        let knowsOthers = answeredWeek == thisWeek
        let gains = crews.compactMap { DuelGain(in: $0, before: before, after: after, knowsOthers: knowsOthers) }
        return DuelGain.best(of: gains)
    }

    var hasSeveralDuels: Bool { crews.count(where: \.hasDuel) > 1 }

    /// The week of the last answer. Plates from an older one say nothing about this week.
    private var answeredWeek: String? {
        get { UserDefaults.standard.string(forKey: Keys.answeredWeek) }
        set { UserDefaults.standard.set(newValue, forKey: Keys.answeredWeek) }
    }

    // MARK: - The result of last week

    /// The first look at a crew in a new week starts with the old one.
    func hasNewResult(_ crew: Crew) -> Bool {
        crew.hasDuel && crew.members.count > 1 && crew.members.contains { $0.platesLastWeek ?? 0 > 0 }
            && seenWeeks[crew.id.uuidString] != thisWeek
    }

    func markWeekSeen(_ crew: UUID) {
        seenWeeks[crew.uuidString] = thisWeek
    }

    private var thisWeek: String { Calendar.crew.crewDay(Calendar.crew.monday(of: .now)) }

    private var seenWeeks: [String: String] {
        get { UserDefaults.standard.dictionary(forKey: Keys.seenWeeks) as? [String: String] ?? [:] }
        set { UserDefaults.standard.set(newValue, forKey: Keys.seenWeeks) }
    }
}
