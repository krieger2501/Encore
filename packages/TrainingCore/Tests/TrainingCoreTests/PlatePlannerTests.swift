import Testing

@testable import TrainingCore

struct PlatePlannerTests {
    private let kg = Weight.kilograms

    @Test func buildsOneHundredKilogramsFromTheWarmUp() throws {
        let plan = try #require(PlatePlanner().plan(for: kg(100)))
        #expect(plan.perSide == [20, 10, 10].map(kg))
        #expect(plan.stages == [
            .init(total: kg(60), added: [kg(20)]),
            .init(total: kg(80), added: [kg(10)]),
            .init(total: kg(100), added: [kg(10)]),
        ])
        #expect(plan.missing == .zero)
    }

    @Test(arguments: Array(stride(from: 20.0, through: 220.0, by: 2.5)))
    func everyLoadAddsUpAndOnlyAddsPlates(target: Double) throws {
        let plan = try #require(PlatePlanner().plan(for: kg(target)))
        #expect(kg(20) + plan.perSide.reduce(.zero, +) * 2 == kg(target))
        #expect(plan.stages.flatMap(\.added) == plan.perSide)
        #expect(plan.stages.last?.total == kg(target))
        #expect(plan.perSide == plan.perSide.sorted(by: >))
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
