import Testing

@testable import TrainingCore

struct FirstLoadTests {
    private let kg = Weight.kilograms

    private func exercise(_ id: String) throws -> ExerciseDefinition { try #require(ExerciseCatalog.definition(id: id)) }

    /// The first load on the machine that gyms usually have for it.
    private func onStack(_ id: String) throws -> Weight {
        let station = try #require(Station.all.first { $0.exerciseIDs.contains(id) })
        return FirstLoad.onStack(try exercise(id), LoadLadder(from: station.lightest, through: station.heaviest, step: station.step))
    }

    private func dumbbell(_ id: String, _ equipment: GymEquipment = .init()) throws -> Weight {
        FirstLoad.dumbbell(try exercise(id), equipment.dumbbells, unit: equipment.unit)
    }

    @Test func largeExercisesStartAtAQuarter() throws {
        #expect(try onStack("leg-press") == kg(70))
        #expect(try onStack("chest-press-machine") == kg(30))
        #expect(try onStack("cable-row-narrow") == kg(30))
    }

    @Test func oneMuscleStartsLighter() throws {
        #expect(try onStack("leg-extension") == kg(20))
        #expect(try onStack("triceps-pushdown") == kg(15))
        #expect(try onStack("shoulder-press-machine") == kg(15))
    }

    @Test func smallMusclesStartVeryLight() throws {
        #expect(try onStack("cable-lateral-raise") == kg(2.5))
        #expect(try onStack("reverse-pec-deck") == kg(10))
        #expect(try onStack("lateral-raise-machine") == kg(10))
    }

    @Test func oneSideTakesHalf() throws {
        #expect(try onStack("one-arm-cable-row") == kg(15))
        #expect(try onStack("behind-back-cable-curl") == kg(7.5))
    }

    @Test func dumbbellsFollowTheSize() throws {
        #expect(try dumbbell("dumbbell-bench-press") == kg(10))
        #expect(try dumbbell("dumbbell-curl") == kg(6))
        #expect(try dumbbell("dumbbell-lateral-raise") == kg(4))
        // The small gym goes up by 2.5 kg.
        #expect(try dumbbell("dumbbell-lateral-raise", GymPreset.small.equipment) == kg(2.5))
        #expect(try dumbbell("dumbbell-lateral-raise", .pounds) == WeightUnit.pounds.weight(5))
    }

    @Test func platesAreNeverNone() throws {
        let gym = GymEquipment()
        let (squat, thrust) = (try exercise("pendulum-squat"), try exercise("hip-thrust-machine"))
        func first(_ exercise: ExerciseDefinition, empty: Weight = .zero, _ gym: GymEquipment) -> Weight {
            FirstLoad.onPlates(exercise, empty: empty, sides: 2, gym.plateLoaded(empty: empty, sides: 2), unit: gym.unit)
        }
        #expect(first(squat, gym) == kg(20))
        #expect(first(squat, empty: kg(30), gym) == kg(50))
        #expect(first(thrust, gym) == kg(10))
        // 6 kg per side do not exist here. The smallest pair does.
        #expect(first(thrust, GymEquipment(plates: [kg(20), kg(10)])) == kg(20))
    }

    @Test func helpStartsInTheMiddle() throws {
        #expect(try onStack("assisted-pull-up-wide") == kg(-40))
        // 42.5 kg do not exist, so it is a little more help.
        let stack = LoadLadder(from: kg(5), through: kg(85), step: kg(5))
        #expect(FirstLoad.onStack(try exercise("assisted-pull-up-wide"), stack) == kg(-45))
    }

    /// Whatever the machine is: a weight that exists, and never more than the quarter that all of them had before.
    @Test func everyFirstLoadExists() throws {
        for station in Station.all where !station.usesPlates {
            let stack = LoadLadder(from: station.lightest, through: station.heaviest, step: station.step)
            for exercise in try station.exerciseIDs.map(exercise) where !exercise.isAssisted {
                let load = FirstLoad.onStack(exercise, stack)
                #expect(stack.loads.contains(load), "\(exercise.id)")
                #expect(load <= max(station.lightest, Weight(grams: station.heaviest.grams / 4)), "\(exercise.id)")
            }
        }
        for exercise in ExerciseCatalog.all where exercise.equipment == .dumbbell {
            let rack = GymEquipment().dumbbells
            let load = FirstLoad.dumbbell(exercise, rack, unit: .kilograms)
            #expect(rack.loads.contains(load) && load <= kg(10), "\(exercise.id)")
        }
    }
}
