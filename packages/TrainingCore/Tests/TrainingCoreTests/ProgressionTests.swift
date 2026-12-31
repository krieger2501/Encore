import Testing

@testable import TrainingCore

struct ProgressionTests {
    private let kg = Weight.kilograms

    private func sets(_ load: Double, _ reps: Int...) -> [SetRecord] {
        reps.map { SetRecord(load: kg(load), reps: $0) }
    }

    private func advisor(_ loads: Double..., range: ClosedRange<Int> = 5...8, base: Double = 0) -> ProgressionAdvisor {
        ProgressionAdvisor(range: range, plannedSets: 2, ladder: LoadLadder(loads.map(kg)), baseLoad: kg(base))
    }

    @Test func movesUpWhenTheNextLoadIsWithinReach() {
        #expect(advisor(30, 32, 34).suggestion(for: [sets(32, 8, 8)]) == .increaseLoad(to: kg(34)))
    }

    @Test func addsOneRepToTheFirstSet() {
        let expected = ProgressionAdvisor.Suggestion.addReps(load: kg(32), targets: [8, 6], goal: 8)
        #expect(advisor(30, 32, 34).suggestion(for: [sets(32, 7, 6)]) == expected)
    }

    @Test func theFirstSetAloneUnlocksTheNextLoad() {
        #expect(advisor(30, 32, 34).suggestion(for: [sets(32, 8, 6)]) == .increaseLoad(to: kg(34)))
        #expect(advisor(30, 32, 34).suggestion(for: [sets(32, 6, 8)]) != .increaseLoad(to: kg(34)))
    }

    @Test func aWeakSecondSetIsNoStepBack() {
        #expect(advisor(35, 40, 45).suggestion(for: [sets(40, 5, 4), sets(40, 5, 4)])
            == .addReps(load: kg(40), targets: [6, 4], goal: 10))
    }

    @Test func extraSetsHoldNothingBack() {
        let advisor = advisor(35, 40, 45)
        #expect(advisor.suggestion(for: [sets(40, 10, 9, 4)]) == .increaseLoad(to: kg(45)))
        #expect(advisor.suggestion(for: [sets(40, 8, 7, 4)]) == .addReps(load: kg(40), targets: [9, 7], goal: 10))
        // Neither a heavier nor a lighter one changes what the planned sets say.
        #expect(advisor.suggestion(for: [sets(40, 8, 7) + sets(45, 2)]) == .addReps(load: kg(40), targets: [9, 7], goal: 10))
        #expect(advisor.suggestion(for: [sets(45, 4, 3) + sets(35, 9), sets(45, 4, 4)]) == .stepBack(to: kg(40)))
    }

    @Test func staysLongerBeforeABigJump() {
        let expected = ProgressionAdvisor.Suggestion.addReps(load: kg(40), targets: [9, 8], goal: 10)
        #expect(advisor(35, 40, 45).suggestion(for: [sets(40, 8, 8)]) == expected)
        #expect(advisor(35, 40, 45).suggestion(for: [sets(40, 10, 8)]) == .increaseLoad(to: kg(45)))
    }

    @Test func stepsBackAfterTwoSessionsBelowTheRange() {
        let advisor = advisor(35, 40, 45)
        #expect(advisor.suggestion(for: [sets(45, 4, 3), sets(45, 4, 4)]) == .stepBack(to: kg(40)))
        #expect(advisor.suggestion(for: [sets(45, 4, 3), sets(40, 8, 8)]) != .stepBack(to: kg(40)))
    }

    @Test func asksForCalibrationOnANewMachine() {
        #expect(advisor(35, 40).suggestion(for: []) == .calibrate)
    }

    @Test func wantsTheTopLoadForAllSetsFirst() {
        #expect(advisor(35, 40, 45).suggestion(for: [sets(40, 8) + sets(35, 8)]) == .completeSets(load: kg(40)))
    }

    @Test func keepsAddingRepsOnTheLastPlate() {
        let expected = ProgressionAdvisor.Suggestion.addReps(load: kg(40), targets: [13, 12], goal: nil)
        #expect(advisor(35, 40).suggestion(for: [sets(40, 12, 12)]) == expected)
    }

    /// 2.5 kg on top of 80 kg body weight is a small step, although it is a big one compared with 0 kg.
    @Test func countsBodyWeightInPullUps() {
        #expect(advisor(0, 2.5, 5, base: 80).suggestion(for: [sets(0, 8, 8)]) == .increaseLoad(to: kg(2.5)))
        #expect(advisor(0, 2.5, 5).suggestion(for: [sets(0, 8, 8)]) == .increaseLoad(to: kg(2.5)))
    }

    @Test func laddersIncludeAddOnWeights() {
        let ladder = LoadLadder(from: kg(5), through: kg(15), step: kg(5), addOn: kg(2.5))
        #expect(ladder.loads == [5, 7.5, 10, 12.5, 15, 17.5].map(kg))
        #expect(ladder.next(after: kg(6)) == kg(7.5))
        #expect(ladder.previous(before: kg(5)) == nil)
    }
}

struct StallDetectorTests {
    private func session(_ load: Double, _ reps: Int...) -> [SetRecord] {
        reps.map { SetRecord(load: .kilograms(load), reps: $0) }
    }

    @Test func threeSessionsWithoutProgressAreAStall() {
        let same = session(40, 8, 7)
        #expect(!StallDetector.isStalled([same, same, same], phase: .build))
        #expect(StallDetector.isStalled([same, same, same, same], phase: .build))
    }

    @Test func holdingStrengthIsFineWhileGettingLeaner() {
        let same = session(40, 8, 7)
        let weaker = session(40, 7, 7)
        #expect(!StallDetector.isStalled([same, same, same, same], phase: .leaner))
        #expect(StallDetector.isStalled([weaker, weaker, weaker, same], phase: .leaner))
    }

    @Test func aHeavierLoadIsProgressEvenWithFewerReps() {
        let before = session(40, 10, 10)
        #expect(!StallDetector.isStalled([session(45, 5, 5), before, before, before], phase: .build))
    }

    @Test func startsLighterAfterALongBreak() {
        let ladder = LoadLadder([30, 35, 40].map(Weight.kilograms))
        #expect(!TrainingBreak.isLong(days: 9))
        #expect(TrainingBreak.isLong(days: 10))
        #expect(TrainingBreak.restartLoad(after: .kilograms(40), on: ladder) == .kilograms(35))
        #expect(TrainingBreak.restartLoad(after: .kilograms(30), on: ladder) == .kilograms(30))
    }
}

struct OwnLoadTests {
    @Test func anotherLoadChangesTheReps() {
        #expect(Strength.equalReps(at: .kilograms(28), as: 5, with: .kilograms(32)) == 10)
        #expect(Strength.equalReps(at: .kilograms(36), as: 8, with: .kilograms(32)) == 3)
        #expect(Strength.equalReps(at: .kilograms(32), as: 5, with: .kilograms(32)) == 5)
    }

    @Test func staysWithinWhatTheEstimateCanSay() {
        #expect(Strength.equalReps(at: .kilograms(10), as: 8, with: .kilograms(60)) == 20)
        #expect(Strength.equalReps(at: .kilograms(100), as: 5, with: .kilograms(40)) == 1)
        #expect(Strength.equalReps(at: .zero, as: 8, with: .kilograms(10)) == 8)
        // With the body on the bar a few kilograms hardly matter.
        #expect(Strength.equalReps(at: .kilograms(10), as: 6, with: .kilograms(15), baseLoad: .kilograms(75)) == 8)
    }
}

struct RepLevelTests {
    @Test func everyRangeHasALevel() {
        for level in RepLevel.allCases { #expect(RepLevel(closestTo: level.range) == level) }
        #expect(RepLevel(closestTo: 6...10) == .heavy)
        #expect(RepLevel(closestTo: 6...9) == .heavy)
        #expect(RepLevel(closestTo: 12...15) == .light)
    }

    @Test func templatesOnlyUseLevels() {
        let ranges = Set(PlanTemplate.all.flatMap(\.days).flatMap(\.slots).map(\.reps))
        #expect(ranges.isSubset(of: Set(RepLevel.allCases.map(\.range))))
    }

    @Test func largeExercisesAreHeavy() throws {
        func level(_ id: String) throws -> RepLevel { .usual(for: try #require(ExerciseCatalog.definition(id: id))) }
        #expect(try level("hack-squat") == .heavy)
        #expect(try level("chest-press-machine") == .heavy)
        #expect(try level("preacher-curl-machine") == .medium)
        #expect(try level("cable-lateral-raise") == .light)
        #expect(try level("standing-calf-raise") == .light)
    }
}

struct ExerciseTrendTests {
    @Test func newMachinesJoinAtTheCurrentLevel() {
        let index = ExerciseTrend.index(for: [
            .init(machineID: "north", estimatedStrength: 100),
            .init(machineID: "north", estimatedStrength: 110),
            .init(machineID: "south", estimatedStrength: 50),
            .init(machineID: "south", estimatedStrength: 55),
        ])
        let expected = [1.0, 1.1, 1.1, 1.21]
        #expect(index.count == expected.count)
        for (value, wanted) in zip(index, expected) { #expect(abs(value - wanted) < 1e-9) }
    }
}
