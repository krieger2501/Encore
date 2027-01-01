import Testing

@testable import TrainingCore

struct FirstTestTests {
    private let kg = Weight.kilograms
    private let stack = LoadLadder(from: .kilograms(5), through: .kilograms(100), step: .kilograms(5))
    private let heavy = FirstTest(range: 5...8)

    private func next(_ test: FirstTest, _ load: Double, _ reps: Int, on ladder: LoadLadder? = nil) -> Weight {
        test.nextLoad(after: SetRecord(load: kg(load), reps: reps), on: ladder ?? stack)
    }

    private func exercise(_ id: String) throws -> ExerciseDefinition {
        try #require(ExerciseCatalog.definition(id: id))
    }

    @Test func keepsALoadThatFits() {
        for reps in 5...8 { #expect(next(heavy, 30, reps) == kg(30)) }
        #expect(heavy.nextReps(at: kg(30), after: SetRecord(load: kg(30), reps: 7)) == 6)
        #expect(heavy.nextReps(at: kg(25), after: SetRecord(load: kg(20), reps: 15)) == 5)
        #expect(FirstTest(range: 8...12).nextReps(at: kg(25), after: SetRecord(load: kg(20), reps: 15)) == 8)
    }

    @Test func goesUpByWhatTheSetShowed() {
        // 60 kg × 12 is as hard as 66 kg × 8.
        #expect(next(heavy, 60, 12) == kg(65))
        // Ten repetitions are not enough for a fifth more.
        #expect(next(heavy, 20, 9) == kg(20))
        #expect(next(heavy, 100, 15) == kg(100))
    }

    /// The set ended at 15, so nobody knows how many more there were. Even with none left the next one is in the range.
    @Test func goesUpFurtherAtTheLimit() {
        #expect(next(heavy, 60, 15) == kg(75))
        #expect(Strength.equalReps(at: kg(75), as: 15, with: kg(60)) >= 5)
        #expect(next(heavy, 20, 15) == kg(25))
        #expect(next(FirstTest(range: 10...15), 20, 15) == kg(25))
        // Half as much again is too far.
        #expect(next(FirstTest(range: 10...15), 10, 15) == kg(10))
    }

    @Test func goesDownAtLeastOneStep() {
        #expect(next(heavy, 30, 4) == kg(25))
        #expect(next(heavy, 80, 1) == kg(65))
        #expect(next(heavy, 5, 2) == kg(5))
    }

    @Test func lessHelpIsHarder() {
        let help = stack.asAssistance
        let test = FirstTest(range: 5...8, baseLoad: kg(75))
        #expect(next(test, -40, 12, on: help) == kg(-35))
        #expect(next(test, -40, 15, on: help) == kg(-30))
        #expect(next(test, -40, 3, on: help) == kg(-45))
    }

    @Test func staysAwayFromTheLimitWhereItIsRisky() throws {
        for id in ["barbell-squat", "hack-squat", "dumbbell-romanian-deadlift", "close-grip-bench-press"] {
            #expect(FirstTest(try exercise(id), range: 5...8).limit == 10)
        }
        for id in ["leg-press", "chest-press-machine", "incline-dumbbell-press"] {
            #expect(FirstTest(try exercise(id), range: 5...8).limit == 15)
        }
        let careful = FirstTest(range: 5...8, isCareful: true)
        let bar = LoadLadder(from: .kilograms(20), through: .kilograms(100), step: .kilograms(2.5))
        #expect(next(careful, 20, 10, on: bar) == kg(22.5))
        #expect(next(careful, 20, 8, on: bar) == kg(20))
    }

    /// Whoever only taps "done" gets no surprise.
    @Test func theUsualRepsChangeLittle() {
        for range in [5...8, 8...12, 10...15] {
            for isCareful in [false, true] {
                let test = FirstTest(range: range, isCareful: isCareful)
                #expect(next(test, 20, test.usualReps) == kg(20))
                #expect(test.usualReps < test.limit)
            }
        }
    }

    @Test func needsALoad() throws {
        #expect(!FirstTest.isPossible(for: try exercise("chest-dip"), with: .zero))
        #expect(!FirstTest.isPossible(for: try exercise("plank"), with: kg(5)))
        #expect(FirstTest.isPossible(for: try exercise("leg-press"), with: kg(70)))
    }

    @Test func leavesTheTestOutOfComparisons() {
        func sets(_ values: (Double, Int)...) -> [SetRecord] { values.map { SetRecord(load: kg($0.0), reps: $0.1) } }
        #expect(FirstTest.settled(sets((70, 15), (90, 7)), range: 5...8) == sets((90, 7), (90, 7)))
        #expect(FirstTest.settled(sets((30, 3), (25, 6), (25, 5)), range: 5...8) == sets((25, 6), (25, 6), (25, 5)))
        // The same load, or a lighter set at the end, is an ordinary session.
        #expect(FirstTest.settled(sets((30, 7), (30, 6)), range: 5...8) == sets((30, 7), (30, 6)))
        #expect(FirstTest.settled(sets((30, 7), (25, 10)), range: 5...8) == sets((30, 7), (25, 10)))
        #expect(FirstTest.settled(sets((30, 15)), range: 5...8) == sets((30, 15)))
    }

    @Test func theSecondSessionBuildsOnWhatWasFound() {
        let planner = SessionPlanner(advisor: ProgressionAdvisor(range: 5...8, plannedSets: 2, ladder: stack))
        func after(_ values: (Double, Int)...) -> SessionPlanner.Session {
            planner.session(after: [.init(sets: values.map { SetRecord(load: kg($0.0), reps: $0.1) })], firstLoad: kg(20))
        }
        #expect(after((70, 15), (85, 6)) == .init(load: kg(85), reps: [7, 6], reason: .moreReps))
        // Far too heavy at first: nobody is sent back there.
        #expect(after((30, 3), (25, 6)) == .init(load: kg(25), reps: [7, 6], reason: .moreReps))
        // Still far too light: more than one plate.
        #expect(after((60, 15), (75, 15)).load == kg(95))
    }
}
