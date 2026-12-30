import Testing

@testable import TrainingCore

struct PlatePlannerTests {
    private let kg = Weight.kilograms

    @Test func takesFewPlatesOfOneSize() throws {
        let plan = try #require(PlatePlanner().plan(for: kg(100)))
        #expect(plan.perSide == [20, 20].map(kg))
        #expect(plan.stages == [
            .init(total: kg(60), added: [kg(20)]),
            .init(total: kg(100), added: [kg(20)]),
        ])
        #expect(plan.missing == .zero)
    }

    @Test("Warm-ups follow the plates, not the other way round")
    func machineWithOnePlaceForPlates() throws {
        let planner = PlatePlanner(bar: .zero, plates: [20, 15, 10, 5, 2.5, 1.25].map(kg), sides: 1)
        let plan = try #require(planner.plan(for: kg(83.75)))
        #expect(plan.stages == [
            .init(total: kg(40), added: [kg(20), kg(20)]),
            .init(total: kg(60), added: [kg(20)]),
            .init(total: kg(83.75), added: [kg(20), kg(2.5), kg(1.25)]),
        ])
    }

    @Test("Never more plates than when the heaviest go on first", arguments: Array(stride(from: 20.0, through: 220.0, by: 2.5)))
    func neverMorePlatesThanNeeded(target: Double) throws {
        var remaining = (target - 20) / 2
        var count = 0
        for plate in [25, 20, 15, 10, 5, 2.5, 1.25] {
            while plate <= remaining { (remaining, count) = (remaining - plate, count + 1) }
        }
        #expect(try #require(PlatePlanner().plan(for: kg(target))).perSide.count <= count)
    }

    @Test(arguments: Array(stride(from: 20.0, through: 220.0, by: 2.5)))
    func everyLoadAddsUpAndOnlyAddsPlates(target: Double) throws {
        let plan = try #require(PlatePlanner().plan(for: kg(target)))
        #expect(kg(20) + plan.perSide.reduce(.zero, +) * 2 == kg(target))
        #expect(plan.stages.flatMap(\.added) == plan.perSide)
        #expect(plan.stages.last?.total == kg(target))
        #expect(plan.perSide == plan.perSide.sorted(by: >))
    }

    @Test func groupsPlatesOfOneSize() {
        #expect(PlatePlanner.groups(of: [20, 20, 20, 20, 2.5, 1.25].map(kg)) == [
            .init(4, of: kg(20)), .init(1, of: kg(2.5)), .init(1, of: kg(1.25)),
        ])
        #expect(PlatePlanner.groups(of: []).isEmpty)
    }

    @Test("Even a very heavy load stays readable", arguments: [PlatePlanner.standardPlates, [20, 15, 10, 5, 2.5, 1.25].map(Weight.kilograms)])
    func heavyLoadsHaveFewGroups(plates: [Weight]) throws {
        for target in stride(from: 1.25, through: 250, by: 1.25) {
            let plan = try #require(PlatePlanner(bar: .zero, plates: plates, sides: 1).plan(for: kg(target)))
            #expect(PlatePlanner.groups(of: plan.perSide).count <= 4)
        }
    }

    @Test func reportsWhatCannotBeLoaded() throws {
        let plan = try #require(PlatePlanner(plates: [20, 10, 5].map(kg)).plan(for: kg(72.5)))
        #expect(plan.missing == kg(2.5))
    }

    @Test func nothingIsLighterThanTheBar() {
        #expect(PlatePlanner().plan(for: kg(15)) == nil)
        #expect(PlatePlanner().plan(for: kg(20))?.perSide == [])
    }
}
