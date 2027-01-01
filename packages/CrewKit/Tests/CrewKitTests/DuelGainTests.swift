import Foundation
import Testing

@testable import CrewKit

struct DuelGainTests {
    private func crew(_ others: [(String, Int?)], name: String = "Test", shares: Bool = true, hasDuel: Bool = true) -> Crew {
        let shares = CrewShares(plates: shares, weight: false, medals: false, days: false)
        let me = Crew.Member(name: "Alex", plates: 0, shares: shares)
        let members = [me] + others.map { Crew.Member(name: $0.0, plates: $0.1) }
        return Crew(name: name, hasDuel: hasDuel, hasGoal: false, me: me.id, members: members)
    }

    private func standing(_ others: [(String, Int?)], _ before: Int, _ after: Int) -> DuelGain.Standing? {
        DuelGain(in: crew(others), before: before, after: after)?.standing
    }

    @Test func namesTheBestOneThatWasPassed() {
        let others: [(String, Int?)] = [("Kim", 4), ("Robin", 6), ("Sam", 12)]
        #expect(standing(others, 3, 7) == .passed("Robin"))
        // Level before and ahead now counts as well.
        #expect(standing(others, 6, 9) == .passed("Robin"))
    }

    @Test func otherwiseSaysHowFarItIs() {
        #expect(standing([("Kim", 6)], 3, 6) == .level("Kim"))
        #expect(standing([("Kim", 12), ("Robin", 8)], 3, 6) == .behind("Robin", by: 2))
        #expect(standing([("Kim", 2)], 3, 6) == .stillAhead)
    }

    /// Nobody was passed who has not trained, shares nothing or is on a break.
    @Test func comparesOnlyWithPeopleInTheDuel() {
        #expect(standing([("Kim", nil), ("Robin", 0)], 0, 3) == nil)
        var resting = crew([("Kim", 2)])
        resting.members[1].away = true
        #expect(DuelGain(in: resting, before: 0, after: 3)?.standing == nil)
        let old = DuelGain(in: crew([("Kim", 2)]), before: 0, after: 3, knowsOthers: false)
        #expect(old?.plates == 3 && old?.standing == nil)
    }

    @Test func staysSilentWithoutAGain() {
        let others: [(String, Int?)] = [("Kim", 4)]
        #expect(DuelGain(in: crew(others), before: 12, after: 12) == nil)
        #expect(DuelGain(in: crew(others, shares: false), before: 0, after: 3) == nil)
        #expect(DuelGain(in: crew(others, hasDuel: false), before: 0, after: 3) == nil)
        #expect(DuelGain(in: crew([]), before: 0, after: 3) == nil)
    }

    @Test func picksTheCrewWhereTheMostHappened() {
        let gains = [crew([("Kim", 9)], name: "A"), crew([("Robin", 2)], name: "B"), crew([("Sam", 3)], name: "C")]
            .compactMap { DuelGain(in: $0, before: 0, after: 3) }
        #expect(DuelGain.best(of: gains)?.crew == "B")
        #expect(DuelGain.best(of: []) == nil)
    }
}
