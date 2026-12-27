import Foundation
import Testing

@testable import TrainingCore

struct AlphaProgressionTests {
    private let history: ImportedHistory

    init() throws {
        let url = try #require(
            Bundle.module.url(forResource: "alpha-progression", withExtension: "csv", subdirectory: "Fixtures"))
        let text = try String(contentsOf: url, encoding: .utf8)
        let connector = try #require(HistoryConnectors.matching(text))
        history = try connector.read(text)
    }

    @Test func readsWorkoutsOldestFirstAndDropsEmptyOnes() {
        #expect(history.workouts.map(\.start.description) == ["2026-03-02 00:35", "2026-03-05 18:10"])
        #expect(history.workouts.map(\.durationInMinutes) == [58, 67])
        #expect(history.unreadLines.isEmpty)
    }

    @Test func readsLoadsRepsAndReserve() throws {
        let press = history.workouts[1].exercises[0]
        #expect(press.key == ExerciseKey(name: "Brustpresse", equipment: "Maschine"))
        #expect(press.targetReps == 6)
        #expect(press.sets == [
            .lifted(SetRecord(load: .kilograms(40), reps: 8)),
            .lifted(SetRecord(load: .kilograms(40), reps: 6)),
        ])
        let incline = history.workouts[1].exercises[1]
        #expect(incline.sets.first == .lifted(SetRecord(load: .kilograms(22.5), reps: 8, reserve: 1.5)))
        #expect(incline.superset == 1)
    }

    @Test func keepsAssistanceApartFromLoads() {
        let pullUps = history.workouts[1].exercises[2]
        #expect(pullUps.sets == [
            .bodyWeight(SetRecord(load: .kilograms(5), reps: 6)),
            .bodyWeight(SetRecord(load: .kilograms(-10), reps: 8)),
            .bodyWeight(SetRecord(load: .zero, reps: 8)),
        ])
    }

    @Test func readsDropSetsAndTimedSets() {
        #expect(history.workouts[1].exercises[3].dropSets == 2)
        #expect(history.workouts[0].exercises[0].sets == [.timed(seconds: 90)])
    }

    @Test func refusesOtherFiles() {
        #expect(HistoryConnectors.matching("NAME;EQUIPMENT;MUSKEL\n") == nil)
        #expect(throws: ImportError.unknownFormat) { try AlphaProgressionConnector().read("Date,Exercise\n") }
    }

    @Test func reportsLinesItDoesNotUnderstand() throws {
        let text = """
            "A";"2026-03-05 18:10 Uhr";"58 Min."
            "1. Curls · Kabelzug · 8 Wdh"
            #;KG;WDH
            1;20;8
            something new
            """
        let history = try AlphaProgressionConnector().read(text)
        #expect(history.unreadLines == [.init(number: 5, text: "something new")])
        #expect(history.workouts.count == 1)
    }
}

struct GymSuggesterTests {
    private func workout(_ day: Int, dumbbell: Double? = nil, machine: [Double] = []) -> ImportedWorkout {
        func exercise(_ name: String, _ equipment: String, _ load: Double) -> ImportedExercise {
            ImportedExercise(
                key: .init(name: name, equipment: equipment), targetReps: nil, superset: nil, dropSets: 0,
                sets: [.lifted(SetRecord(load: .kilograms(load), reps: 8))])
        }
        var exercises = dumbbell.map { [exercise("Curl", "Kurzhanteln", $0)] } ?? []
        exercises += machine.enumerated().map { exercise("Machine \($0.offset)", "Maschine", $0.element) }
        return ImportedWorkout(
            title: "", start: .init(year: 2026, month: 3, day: day, hour: 18, minute: 0),
            durationInMinutes: 60, exercises: exercises)
    }

    @Test func readsTheDumbbellRack() {
        let result = GymSuggester().assignments(for: [
            workout(1, dumbbell: 16), workout(2, dumbbell: 17.5), workout(3, dumbbell: 11.3), workout(4, dumbbell: 20),
        ])
        #expect(result.map { $0?.clue } == [.twoKilogramSteps, .twoAndAHalfKilogramSteps, .pounds, nil])
    }

    @Test func fillsGapsFromSharedMachineLoads() {
        let result = GymSuggester().assignments(for: [
            workout(1, dumbbell: 16, machine: [35, 80]),
            workout(2, dumbbell: 17.5, machine: [50, 61]),
            workout(3, machine: [35, 80]),
            workout(4, machine: [35, 61]),
        ])
        #expect(result[2] == .init(clue: .twoKilogramSteps, confidence: .sharedMachineLoads))
        #expect(result[3] == nil)
    }

    @Test func countsDays() {
        #expect(LocalTimestamp(year: 1970, month: 1, day: 1, hour: 0, minute: 0).dayNumber == 0)
        #expect(LocalTimestamp(year: 2024, month: 3, day: 1, hour: 0, minute: 0).dayNumber == 19783)
    }
}

struct ExerciseCatalogTests {
    @Test func everyMappingLeadsToAnExercise() {
        for (key, id) in ExerciseMapper.alphaProgression {
            #expect(ExerciseCatalog.definition(id: id) != nil, "\(key.name) points to \(id)")
        }
    }

    @Test func noMuscleCountsTwice() {
        for exercise in ExerciseCatalog.all {
            #expect(!exercise.direct.isEmpty)
            #expect(exercise.direct.isDisjoint(with: exercise.indirect), "\(exercise.id)")
        }
    }

    @Test func userChoicesWin() {
        let key = ExerciseKey(name: "Beinstrecken Sonderbau", equipment: "Maschine")
        #expect(ExerciseMapper().definition(for: key) == nil)
        #expect(ExerciseMapper(userChoices: [key: "leg-extension"]).definition(for: key)?.name == "Leg Extension")
    }
}

struct PlanTemplateTests {
    @Test func templatesOnlyUseKnownExercises() {
        for slot in PlanTemplate.all.flatMap(\.days).flatMap(\.slots) {
            #expect(ExerciseCatalog.definition(id: slot.exerciseID) != nil, "\(slot.exerciseID)")
        }
    }

    @Test func torsoLimbsIsTwoOnOneOff() {
        #expect(PlanTemplate.torsoLimbs.days.map(\.slots.isEmpty) == [false, false, true, false, false, true])
    }
}

struct AlternativesTests {
    @Test func suggestsTheSameMusclesFirst() throws {
        let press = try #require(ExerciseCatalog.definition(id: "chest-press-machine"))
        let alternatives = ExerciseCatalog.alternatives(to: press)
        #expect(!alternatives.contains(press))
        #expect(alternatives.allSatisfy { $0.direct.contains(.chest) })
        #expect(alternatives.first?.indirect == [.frontDelts, .triceps])
    }

    @Test func prefersAFlyOverAPress() throws {
        let fly = try #require(ExerciseCatalog.definition(id: "pec-deck"))
        #expect(ExerciseCatalog.alternatives(to: fly).first?.id == "low-to-high-cable-fly")
    }

    @Test func everyTemplateExerciseHasTwoAlternatives() throws {
        for slot in PlanTemplate.all.flatMap(\.days).flatMap(\.slots) {
            let exercise = try #require(ExerciseCatalog.definition(id: slot.exerciseID))
            #expect(ExerciseCatalog.alternatives(to: exercise).count >= 2, "\(exercise.id)")
        }
    }
}
