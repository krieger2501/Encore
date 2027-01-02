import Foundation
import Testing
import TrainingCore

@testable import CrewKit

private let server = ProcessInfo.processInfo.environment["CREW_TEST_SERVER"].flatMap(URL.init)

/// Checks that app and server mean the same thing. Runs in the workflow of the server, with `CREW_TEST_SERVER` set.
@Suite(.enabled(if: server != nil)) struct LiveServerTests {
    private func person() async throws -> CrewClient {
        let address = try #require(server)
        let token = try await CrewClient(address: address, token: { nil }).signUp()
        return CrewClient(address: address, token: { token })
    }

    @Test func twoPeopleShareACrew() async throws {
        let (alex, kim) = (try await person(), try await person())
        let (monday, month) = ("2026-12-28", "2026-12-01")
        let all = CrewShares.fitting(hasDuel: true, hasGoal: true)
        let id = try await alex.create(name: "Test", hasDuel: true, hasGoal: true, myName: "Alex", shares: all)
        let code = try #require(try await alex.crews(monday: monday, month: month).first?.code?.text)

        #expect(try await kim.invitation(code: code) == Invitation(name: "Test", hasDuel: true, hasGoal: true, members: ["Alex"]))
        #expect(try await kim.join(code: code, myName: "Kim", shares: all) == id)
        try await kim.send(
            CrewProgress(
                weeks: [.init(monday: monday, plates: 7, days: [.day(0), .day(6)]), .init(monday: "2026-12-21", plates: 12, days: [])],
                months: [.init(first: month, kilograms: 12_345), .init(first: "2026-11-01", kilograms: 0)]))
        for medal in [Medal(kind: .workouts, value: 100), Medal(kind: .weeksInARow, value: 10), Medal(kind: .tonnes, value: 50)] {
            try await kim.send(try #require(CrewNews.medal(medal)))
        }
        try await kim.send(CrewNews.goal(id: UUID(), exerciseID: "leg-press"))

        let gymID = UUID()
        var equipment = GymEquipment()
        equipment.use(dumbbells: [.kilograms(4), .kilograms(7.5)])
        equipment.set(.ezBar, isHere: false)
        let gym = SharedGym(
            name: "North", equipment: equipment,
            machines: [
                .init(
                    exerciseID: "leg-press", name: "Leg press", lightest: .kilograms(20), heaviest: .kilograms(200),
                    step: .kilograms(10), addOn: .kilograms(2.5))
            ])
        try await kim.share(gym, id: gymID, in: id)
        #expect(try await alex.gym(gymID, in: id) == gym)

        let plan = CrewPlan(days: [
            .init(
                name: "Legs", isRest: false, weekdays: 1,
                slots: [.init(exerciseID: "leg-press", sets: 3, minReps: 8, maxReps: 12, pairsWithNext: false)]),
            .init(name: "", isRest: true, weekdays: 0, slots: []),
        ])
        try await kim.share(plan, in: id)
        let shared = try #require(try await alex.crews(monday: monday, month: month).first?.plans?.first)
        #expect(shared.trainings == 1)
        #expect(try await alex.plan(of: shared.member, in: id) == plan)
        try await kim.unsharePlan(in: id)
        #expect(try await alex.crews(monday: monday, month: month).first?.plans == [])

        var crew = try #require(try await alex.crews(monday: monday, month: month).first)
        #expect(crew.ranking().map(\.name) == ["Kim", "Alex"] && crew.kilograms == 12_345)
        #expect(crew.members.last?.platesLastWeek == 12 && crew.members.last?.shares == nil && crew.myself?.shares == all)
        #expect(Set(crew.events.map(\.kind)) == ["joined", "medal", "goal", "gym"] && crew.events.count == 6)

        // The test server has no key from Apple.
        #expect(crew.notices == nil)
        await #expect(throws: CrewError.refused("noNotices")) { try await alex.allowNotices(from: id, device: "ab") }
        try await alex.stopNotices(from: id)

        let goal = try #require(crew.events.first { $0.kind == "goal" })
        try await alex.setCheer(true, for: goal.id, in: id)
        crew = try #require(try await kim.crews(monday: monday, month: month).first)
        #expect(crew.events.first { $0.id == goal.id }?.cheers == 1)

        var less = all
        less.plates = false
        try await kim.changeMe(in: id, name: "Kim K", shares: less)
        try await alex.change(id, name: "Test 2", hasDuel: true, hasGoal: false)
        try await alex.renewCode(of: id)
        try await kim.unshare(gymID, in: id)
        crew = try #require(try await alex.crews(monday: monday, month: month).first)
        #expect(crew.name == "Test 2" && !crew.hasGoal && crew.code?.text != code && crew.gyms.isEmpty)
        #expect(crew.members.last?.name == "Kim K" && crew.members.last?.plates == nil)

        await #expect(throws: CrewError.refused("noCode")) { try await kim.invitation(code: code) }
        try await alex.remove(crew.me, from: id)
        #expect(try await kim.crews(monday: monday, month: month).first?.myself?.isOwner == true)
        try await kim.deleteAccount()
        await #expect(throws: CrewError.noAccount) { try await kim.crews(monday: monday, month: month) }
        try await alex.deleteAccount()
    }
}
