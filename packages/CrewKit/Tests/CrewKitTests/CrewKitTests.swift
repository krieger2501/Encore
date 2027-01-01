import Foundation
import Testing
import TrainingCore

@testable import CrewKit

#if canImport(FoundationNetworking)
    import FoundationNetworking
#endif

/// Remembers the last request and gives a prepared answer.
private final class Wire: @unchecked Sendable {
    var status = 200
    var answer = "{}"
    var isOffline = false
    private(set) var last: URLRequest?

    var client: CrewClient {
        CrewClient(address: URL(string: "https://crew.example.org")!, token: { "secret" }) { [self] request in
            last = request
            if isOffline { throw URLError(.notConnectedToInternet) }
            return (Data(answer.utf8), status)
        }
    }
}

struct CrewClientTests {
    private let wire = Wire()
    private let id = UUID(uuidString: "0B1C6C1E-7A5B-4C55-9D6B-2B7C8F1D3E4A")!

    @Test func readsWhatTheServerSends() async throws {
        wire.answer = """
            {"crews":[{"id":"0b1c6c1e-7a5b-4c55-9d6b-2b7c8f1d3e4a","name":"Test","hasDuel":true,"hasGoal":false,
            "me":"0b1c6c1e-7a5b-4c55-9d6b-2b7c8f1d3e4b","code":{"text":"HANTEL-482719","expiresAt":"2027-01-04T09:30:00.123Z"},
            "members":[{"id":"0b1c6c1e-7a5b-4c55-9d6b-2b7c8f1d3e4b","name":"Alex","isOwner":true,"plates":9,"platesLastWeek":null,
            "days":5,"shares":{"plates":true,"weight":true,"medals":true,"days":true}}],"kilograms":12000,"kilogramsLastMonth":0,
            "events":[{"id":"0b1c6c1e-7a5b-4c55-9d6b-2b7c8f1d3e4c","member":"0b1c6c1e-7a5b-4c55-9d6b-2b7c8f1d3e4b","kind":"medal",
            "subject":"workouts","value":100,"at":"2026-12-28T10:00:00Z","cheers":2,"cheered":false}],
            "gyms":[{"id":"0b1c6c1e-7a5b-4c55-9d6b-2b7c8f1d3e4d","member":"0b1c6c1e-7a5b-4c55-9d6b-2b7c8f1d3e4b","name":"North","machineCount":3}]}]}
            """
        let crews = try await wire.client.crews(monday: "2026-12-28", month: "2026-12-01")
        let crew = try #require(crews.first)
        #expect(crew.id == id && crew.myself?.plates == 9 && crew.myself?.days == [.day(0), .day(2)])
        #expect(crew.events.first?.value == 100 && crew.gyms.first?.machineCount == 3)
        #expect(wire.last?.url?.absoluteString == "https://crew.example.org/v1/crews?monday=2026-12-28&month=2026-12-01")
        #expect(wire.last?.value(forHTTPHeaderField: "Authorization") == "Bearer secret")
    }

    @Test func sendsLowerCaseIdentifiers() async throws {
        try await wire.client.setCheer(true, for: id, in: id)
        #expect(wire.last?.httpMethod == "PUT")
        #expect(wire.last?.url?.path == "/v1/crews/\(id.uuidString.lowercased())/events/\(id.uuidString.lowercased())/cheer")
    }

    @Test func aTypedCodeStaysOnePart() async throws {
        wire.answer = #"{"name":"Test","hasDuel":true,"hasGoal":true,"members":["Alex"]}"#
        #expect(try await wire.client.invitation(code: "hantel 482/../719").members == ["Alex"])
        #expect(wire.last?.url?.path == "/v1/invitations/hantel482719")
    }

    @Test func sharesAGymWithoutPersonalSettings() async throws {
        let machine = SharedGym.Machine(
            exerciseID: "leg-press", name: "Leg press", lightest: .kilograms(20), heaviest: .kilograms(200), step: .kilograms(10))
        try await wire.client.share(SharedGym(name: "North", equipment: GymEquipment(), machines: [machine]), id: id, in: id)
        let body = try #require(wire.last?.httpBody)
        let sent = try #require(try JSONSerialization.jsonObject(with: body) as? [String: Any])
        let machines = try #require(sent["machines"] as? [[String: Any]])
        #expect(Set(machines[0].keys) == ["exerciseID", "name", "lightest", "heaviest", "step"])
        #expect(machines[0]["lightest"] as? Int == 20_000)
    }

    @Test func sharesAPlanWithoutWeights() async throws {
        let slot = CrewPlan.Slot(exerciseID: "leg-press", sets: 3, minReps: 8, maxReps: 12, pairsWithNext: false)
        try await wire.client.share(CrewPlan(days: [.init(name: "Legs", isRest: false, weekdays: 0, slots: [slot])]), in: id)
        let body = try #require(wire.last?.httpBody)
        let sent = try #require(try JSONSerialization.jsonObject(with: body) as? [String: Any])
        let day = try #require((sent["days"] as? [[String: Any]])?.first)
        #expect(Set(sent.keys) == ["days"] && Set(day.keys) == ["name", "isRest", "weekdays", "slots"])
        let first = try #require((day["slots"] as? [[String: Any]])?.first)
        #expect(Set(first.keys) == ["exerciseID", "sets", "minReps", "maxReps", "pairsWithNext"])
        // An answer from before there were plans: the app must not offer them.
        #expect(Crew(name: "Test", hasDuel: true, hasGoal: true, me: id, members: []).plans == nil)
    }

    @Test func allowsNotices() async throws {
        try await wire.client.allowNotices(from: id, device: "abc")
        let request = try #require(wire.last)
        #expect(request.httpMethod == "PUT" && request.url?.path == "/v1/crews/\(id.uuidString.lowercased())/notices")
        #expect(try JSONDecoder().decode([String: String].self, from: #require(request.httpBody)) == ["device": "abc"])
    }

    @Test func tellsApartWhatWentWrong() async throws {
        func error(_ status: Int, _ answer: String = "{}") async -> CrewError? {
            (wire.status, wire.answer) = (status, answer)
            do { _ = try await wire.client.crews(monday: "", month: "") } catch { return error as? CrewError }
            return nil
        }
        #expect(await error(401) == .noAccount)
        #expect(await error(409, #"{"reason":"crewFull"}"#) == .refused("crewFull"))
        #expect(await error(502) == .offline)
        #expect(await error(200, "<html>") == .unreadable)
        wire.isOffline = true
        #expect(await error(200) == .offline)
    }
}

struct CrewTests {
    @Test func neverGivesAwayAWeight() {
        #expect(CrewNews.medal(Medal(kind: .squat, value: 100)) == nil)
        #expect(CrewNews.medal(Medal(kind: .workouts, value: 100))?.key == "workouts-100")
        #expect(CrewNews.goal(id: UUID(), exerciseID: "leg-press").value == nil)
    }

    @Test func ranksByPlates() {
        let members = [("A", 3), ("B", 9), ("C", 9), ("D", nil)].map { Crew.Member(name: $0.0, plates: $0.1) }
        let crew = Crew(name: "Test", hasDuel: true, hasGoal: true, me: members[0].id, members: members)
        #expect(crew.ranking().map(\.name) == ["B", "C", "A", "D"])
    }

    @Test func sharesOnlyWhatACrewNeeds() {
        #expect(CrewShares.fitting(hasDuel: false, hasGoal: false) == CrewShares(plates: false, weight: false, medals: false, days: true))
        #expect(CrewShares.fitting(hasDuel: true, hasGoal: false).weight == false)
    }

    @Test func theOneInMemoryBehavesLikeAServer() async throws {
        let service = CrewInMemory(hasCrews: false)
        let shares = CrewShares.fitting(hasDuel: true, hasGoal: true)
        let id = await service.create(name: "New", hasDuel: true, hasGoal: true, myName: "Alex", shares: shares)
        await service.send(CrewProgress(weeks: [.init(monday: "2026-12-28", plates: 5, days: .day(0))], months: []))
        let crew = try #require(await service.crews(monday: "", month: "").first)
        #expect(crew.id == id && crew.myself?.plates == 5)
        try await service.remove(crew.me, from: id)
        #expect(await service.crews(monday: "", month: "").isEmpty)
    }
}

struct InvitationLinkTests {
    @Test func comesBackAsTheSameCode() throws {
        let link = InvitationLink.url(server: try #require(URL(string: "https://crew.example.org")), code: "HANTEL-482719")
        #expect(link.absoluteString == "https://crew.example.org/join/HANTEL-482719")
        #expect(InvitationLink.code(in: link) == "HANTEL-482719")
    }

    @Test(arguments: ["encore://join/hantel-482719", "encore://join/HANTEL-482719"]) func opensFromThePage(text: String) throws {
        #expect(InvitationLink.code(in: try #require(URL(string: text))) == "HANTEL-482719")
    }

    @Test(arguments: [
        "file:///join/HANTEL-482719", "encore://plan/HANTEL-482719", "https://crew.example.org/HANTEL-482719",
        "encore://join/HANTEL-48271", "encore://join/HANTEL-482719/more", "encore://join",
    ]) func ignoresEverythingElse(text: String) throws {
        #expect(InvitationLink.code(in: try #require(URL(string: text))) == nil)
    }
}

struct CrewCalendarTests {
    /// Close to midnight and at the turn of the year, in places far apart.
    @Test(arguments: ["Europe/Berlin", "Pacific/Auckland", "America/Los_Angeles"]) func countsFromMonday(zone: String) throws {
        let calendar = Calendar.crew(in: try #require(TimeZone(identifier: zone)))
        func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int) throws -> Date {
            try #require(calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: 30)))
        }
        for (day, hour) in [(28, 0), (30, 12), (31, 23)] {
            #expect(calendar.crewDay(calendar.monday(of: try date(2026, 12, day, hour))) == "2026-12-28")
        }
        #expect(calendar.crewDay(calendar.monday(of: try date(2027, 1, 3, 23))) == "2026-12-28")
        #expect(calendar.crewDay(calendar.monday(of: try date(2027, 1, 4, 0))) == "2027-01-04")
        #expect(calendar.crewDay(calendar.firstOfMonth(of: try date(2026, 12, 31, 23))) == "2026-12-01")
    }
}
