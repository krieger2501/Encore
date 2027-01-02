import Foundation
import Testing
@testable import TrainingCore

@Suite("Units")
struct WeightUnitTests {
    @Test("Pounds come back as they were typed")
    func pounds() {
        for value in stride(from: 2.5, through: 500, by: 2.5) {
            #expect(WeightUnit.pounds.value(of: WeightUnit.pounds.weight(value)) == value)
        }
        #expect(WeightUnit.pounds.weight(100).grams == 45_359)
    }

    @Test("Kilograms keep two digits")
    func kilograms() {
        #expect(WeightUnit.kilograms.value(of: .kilograms(41.25)) == 41.25)
        #expect(WeightUnit.kilograms.value(of: WeightUnit.pounds.weight(100)) == 45.4)
    }
}

@Suite("Plates of a stack")
struct StackPatternTests {
    private func loads(_ pattern: StackPattern) -> [Double]? { pattern.loads?.map(\.kilograms) }

    @Test("Two plates are enough for regular steps")
    func regular() {
        #expect(loads(StackPattern(typed: [0: 5, 1: 12], count: 5)) == [5, 12, 19, 26, 33])
    }

    @Test("Finds the pounds behind rounded kilograms")
    func hiddenPounds() {
        let pattern = StackPattern(typed: [0: 23, 1: 27, 2: 32], count: 16)
        #expect(loads(pattern) == [23, 27, 32, 36, 41, 45, 50, 54, 59, 64, 68, 73, 77, 82, 86, 91])
        #expect(pattern.hiddenPounds == 10)
        #expect(StackPattern(typed: [0: 5, 1: 10, 2: 15], count: 4).hiddenPounds == nil)
    }

    @Test("Another step from one plate on")
    func anotherStep() {
        var pattern = StackPattern(typed: [0: 5, 1: 10, 2: 15], count: 7)
        pattern.type(40, at: 5)
        #expect(loads(pattern) == [5, 10, 15, 20, 25, 40, 55])
    }

    @Test("Only one plate is different")
    func exception() {
        var pattern = StackPattern(typed: [0: 5, 1: 10, 2: 15], count: 6)
        pattern.type(21, at: 3, onlyThis: true)
        #expect(loads(pattern) == [5, 10, 15, 21, 25, 30])
        pattern.setException(false, at: 3)
        #expect(loads(pattern) == [5, 10, 15, 21, 27, 33])
        pattern.type(40, at: 3, onlyThis: true)
        #expect(pattern.loads == nil)
        #expect(pattern.conflict == 4)
    }

    @Test("Correcting one of the first plates starts the pattern again")
    func correction() {
        var pattern = StackPattern(typed: [0: 23, 1: 27, 2: 32], count: 4)
        pattern.type(5, at: 0)
        #expect(pattern.loads == nil)
        pattern.type(10, at: 1)
        #expect(loads(pattern) == [5, 10, 15, 20])
    }

    @Test("Half-typed numbers never lead to nonsense")
    func typing() {
        var pattern = StackPattern(typed: [0: 5], count: 4)
        pattern.type(1, at: 1)
        #expect(pattern.values == [5, 1, nil, nil])
        #expect(pattern.loads == nil)
    }

    @Test(
        "A saved stack comes back the same",
        arguments: [
            [5, 10, 15, 20, 25], [5, 10, 15, 30, 45, 60], [7, 9, 11, 14, 16, 18, 20, 23], [23, 27, 32, 36, 41, 45, 50],
            [5, 10, 15, 21, 25, 30], [2, 3, 4, 5, 6, 8, 10, 12, 16, 20], [5],
        ] as [[Double]])
    func roundTrip(kilograms: [Double]) {
        let pattern = StackPattern(kilograms.map(Weight.kilograms))
        #expect(loads(pattern) == kilograms)
    }

    @Test("Pounds stay pounds")
    func inPounds() {
        let pattern = StackPattern(typed: [0: 10, 1: 20], count: 10, unit: .pounds)
        #expect(pattern.loads?.last == WeightUnit.pounds.weight(100))
        #expect(StackPattern(pattern.loads ?? [], unit: .pounds).values.last == 100)
    }

    @Test("Suggests the stack from weights of the past")
    func suggestion() {
        let pounds = StackPattern.suggestion(from: [32, 41, 50, 59, 64].map(Weight.kilograms))
        #expect((pounds?.loads ?? []).prefix(4).map(\.kilograms) == [5, 9, 14, 18])
        let plates = pounds?.loads ?? []
        #expect([32, 41, 50, 59, 64].map(Weight.kilograms).allSatisfy(plates.contains))
        let sevens = StackPattern.suggestion(from: [26, 33, 40, 54].map(Weight.kilograms))
        #expect((sevens?.loads ?? []).prefix(3).map(\.kilograms) == [5, 12, 19])
        #expect(StackPattern.suggestion(from: [20, 40].map(Weight.kilograms)) == nil)
        #expect(StackPattern.suggestion(from: [11, 23.5, 31, 47].map(Weight.kilograms)) == nil)
    }
}

@Suite("Free weights and plates")
struct GymEquipmentTests {
    @Test("Reads gyms from before the Smith machine")
    func oldGyms() throws {
        let json = """
            {"bar":20000,"ezBar":10000,"plates":[20000,10000],"lightestDumbbell":2000,"heaviestDumbbell":50000,"dumbbellStep":2000}
            """
        let equipment = try JSONDecoder().decode(GymEquipment.self, from: Data(json.utf8))
        #expect(equipment.smithBar == .kilograms(15))
        #expect(equipment.unit == .kilograms)
        #expect(equipment.dumbbells.loads.count == 25)
        #expect(try JSONDecoder().decode(GymEquipment.self, from: JSONEncoder().encode(GymEquipment.pounds)) == .pounds)
    }

    @Test("A rack in small steps first")
    func mixedRack() {
        let rack = GymEquipment(
            lightestDumbbell: .kilograms(1), heaviestDumbbell: .kilograms(16), fineStep: .kilograms(1), fineUntil: .kilograms(10))
        #expect(rack.dumbbells.loads.map(\.kilograms) == [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 12, 14, 16])
        #expect(rack.isValid)
    }

    @Test("Dumbbells without equal steps")
    func singleDumbbells() throws {
        var gym = GymEquipment()
        gym.use(dumbbells: [20, 4, 7.5, 12, 4].map(Weight.kilograms))
        #expect(gym.dumbbells.loads.map(\.kilograms) == [4, 7.5, 12, 20])
        #expect(gym.lightestDumbbell == .kilograms(4) && gym.heaviestDumbbell == .kilograms(20))
        #expect(gym.isValid && gym.has(.dumbbell))
        #expect(try JSONDecoder().decode(GymEquipment.self, from: JSONEncoder().encode(gym)) == gym)

        // None at all. What is saved stays usable.
        gym.use(dumbbells: [])
        #expect(!gym.has(.dumbbell) && gym.isValid && !gym.dumbbells.loads.isEmpty)
        gym.useDumbbellRange()
        #expect(gym.has(.dumbbell) && gym.dumbbells.loads.count > 4)

        gym.use(dumbbells: [.zero])
        #expect(!gym.isValid)
    }

    @Test("Bars can be missing, and old versions of the crew server do not notice as long as none is")
    func missingBars() throws {
        var gym = GymEquipment()
        let before = try JSONEncoder().encode(gym).count
        gym.set(.ezBar, isHere: false)
        gym.set(.ezBar, isHere: false)
        #expect(!gym.has(.ezBar) && gym.has(.barbell) && gym.has(.machine))
        #expect(try JSONDecoder().decode(GymEquipment.self, from: JSONEncoder().encode(gym)) == gym)
        gym.set(.ezBar, isHere: true)
        #expect(gym == GymEquipment())
        #expect(try JSONEncoder().encode(gym).count == before)
    }

    @Test("Plates in pounds fit exactly")
    func poundPlates() throws {
        let gym = GymEquipment.pounds
        #expect(gym.isValid)
        let plan = try #require(PlatePlanner(bar: gym.bar, plates: gym.plates).plan(for: WeightUnit.pounds.weight(135)))
        #expect(WeightUnit.pounds.value(of: plan.perSide.reduce(.zero, +)) == 45)
        #expect(plan.missing == .zero)
        #expect(gym.barbell(gym.bar).loads.contains(WeightUnit.pounds.weight(135)))
    }

    @Test("A machine with plates counts from its own weight")
    func plateLoaded() throws {
        let ladder = GymEquipment().plateLoaded(empty: .zero, sides: 2)
        #expect(ladder.loads.prefix(3).map(\.kilograms) == [0, 2.5, 5])
        let one = GymEquipment().plateLoaded(empty: .kilograms(10), sides: 1)
        #expect(one.loads.prefix(3).map(\.kilograms) == [10, 11.25, 12.5])
        let plan = try #require(PlatePlanner(bar: .zero, sides: 1).plan(for: .kilograms(30)))
        #expect(plan.perSide.reduce(.zero, +) == .kilograms(30))
        #expect(plan.missing == .zero)
        #expect(PlatePlanner(bar: .zero).plan(for: .zero)?.stages.last?.total == .zero)
    }
}

@Suite("Exercises that are held")
struct HoldTests {
    private let ladder = LoadLadder(from: .zero, through: .kilograms(20), step: .kilograms(2.5))

    private func session(_ seconds: [Int], isRestarting: Bool = false, isSuggesting: Bool = true) -> SessionPlanner.Session {
        HoldAdvisor.session(
            after: [.init(sets: seconds.map { SetRecord(load: .zero, reps: $0) })], sets: 2, ladder: ladder,
            isRestarting: isRestarting, isSuggesting: isSuggesting)
    }

    @Test("Five seconds more than the shortest set")
    func next() {
        #expect(session([48, 45]) == .init(load: .zero, reps: [50, 50], reason: .moreReps))
        #expect(session([47, 52]).reps == [50, 50])
        #expect(session([400, 400]).reps == [300, 300])
    }

    @Test("Starts with half a minute, and shorter after a long break")
    func start() {
        #expect(HoldAdvisor.session(after: [], sets: 3, ladder: ladder).reps == [30, 30, 30])
        #expect(session([60, 60], isRestarting: true) == .init(load: .zero, reps: [50, 50], reason: .afterBreak))
        #expect(session([60, 60], isSuggesting: false) == .init(load: .zero, reps: [60, 60], reason: .lastTime))
    }
}

@Suite("Catalog")
struct CatalogTests {
    @Test("Every exercise has its own id and trains something")
    func complete() {
        #expect(Set(ExerciseCatalog.all.map(\.id)).count == ExerciseCatalog.all.count)
        #expect(ExerciseCatalog.all.count == 140)
        for exercise in ExerciseCatalog.all {
            #expect(!exercise.direct.isEmpty, "\(exercise.id)")
            #expect(exercise.direct.isDisjoint(with: exercise.indirect), "\(exercise.id)")
        }
    }

    @Test("Search knows other names and muscles")
    func search() throws {
        let press = try #require(ExerciseCatalog.definition(id: "overhead-press"))
        #expect(press.matches("military", localizedName: "Schulterdrücken mit Langhantel"))
        #expect(press.matches("langhantel schulter", localizedName: "Schulterdrücken mit Langhantel"))
        #expect(!press.matches("curl", localizedName: "Schulterdrücken mit Langhantel"))
        #expect(press.matches("vordere", localizedName: "", muscles: ["Vordere Schulter"]))
    }

    @Test("Own exercises are known, but never built in")
    func own() {
        let own = ExerciseDefinition(
            ownID: "own-test", name: "Zercher Squat", equipment: .barbell, direct: [.quads], indirect: [.quads, .abs], isTimed: false,
            isOneSided: false, figure: "front-squat")
        ExerciseCatalog.register([own])
        #expect(ExerciseCatalog.definition(id: "own-test")?.figureID == "front-squat")
        #expect(ExerciseCatalog.definition(id: "own-test")?.indirect == [.abs])
        #expect(!ExerciseCatalog.isBuiltIn("own-test"))
        #expect(ExerciseCatalog.isBuiltIn("plank"))
    }

    @Test("Only a share of the body counts where it does not move completely")
    func bodyLoad() throws {
        let pushUp = try #require(ExerciseCatalog.definition(id: "push-up"))
        #expect(pushUp.bodyLoad(of: .kilograms(80)) == .kilograms(52))
        #expect(try #require(ExerciseCatalog.definition(id: "pull-up-wide")).bodyLoad(of: .kilograms(80)) == .kilograms(80))
        #expect(try #require(ExerciseCatalog.definition(id: "leg-press")).bodyLoad(of: .kilograms(80)) == .zero)
    }
}
