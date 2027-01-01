import Foundation
import GRDB
import TrainingCore

/// A place to train. Archived gyms are hidden, their machines keep their history.
public struct Gym: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var name: String
    /// Dumbbells, plates and bars.
    public var equipment: GymEquipment
    public var createdAt: Date
    public var archivedAt: Date?
    /// When somebody said that the free weights are right. Until then they are a guess.
    public var checkedAt: Date?

    public init(
        id: UUID = UUID(), name: String, equipment: GymEquipment = .init(), createdAt: Date = .now, checkedAt: Date? = nil
    ) {
        self.checkedAt = checkedAt
        self.id = id
        self.name = name
        self.equipment = equipment
        self.createdAt = createdAt
    }
}

/// One particular machine or cable station. The training history will hang on it.
public struct Machine: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var gymID: UUID
    /// Refers to `ExerciseCatalog`.
    public var exerciseID: String
    public var name: String
    public var lightest: Weight
    public var heaviest: Weight
    public var step: Weight
    /// A small extra weight that fits between two plates.
    public var addOn: Weight?
    /// Personal setup, for example the seat position.
    public var setup: String
    public var createdAt: Date
    public var archivedAt: Date?
    /// When somebody said that the weights are right. Until then they are a guess.
    public var checkedAt: Date?
    /// Every plate of the stack, if they do not go up in equal steps. The range above still holds the first and the last.
    public var loads: [Weight]?
    /// What is printed on the machine.
    public var unit = WeightUnit.kilograms
    /// Loaded with plates of the gym instead of a pin.
    public var usesPlates = false
    /// Places for plates, 1 or 2.
    public var sides = 2
    /// What the machine weighs without plates, if it should count.
    public var emptyWeight = Weight.zero

    public init(
        id: UUID = UUID(), gymID: UUID, exerciseID: String, name: String,
        lightest: Weight, heaviest: Weight, step: Weight, addOn: Weight? = nil,
        setup: String = "", createdAt: Date = .now, checkedAt: Date? = nil, usesPlates: Bool = false
    ) {
        self.usesPlates = usesPlates
        self.checkedAt = checkedAt
        self.id = id
        self.gymID = gymID
        self.exerciseID = exerciseID
        self.name = name
        self.lightest = lightest
        self.heaviest = heaviest
        self.step = step
        self.addOn = addOn
        self.setup = setup
        self.createdAt = createdAt
    }

    public var hasValidLoads: Bool {
        lightest >= .zero && heaviest >= lightest && step > .zero
            && (heaviest - lightest).grams / step.grams <= 200
            && addOn.map { $0 > .zero } ?? true
            && (1...2).contains(sides) && emptyWeight >= .zero
            && loads.map { !$0.isEmpty && $0.count <= 200 && zip($0, $0.dropFirst()).allSatisfy { $0 < $1 } } ?? true
    }

    /// The plates of the stack, without the add-on.
    public var stack: LoadLadder {
        (loads.map { LoadLadder($0) } ?? LoadLadder(from: lightest, through: heaviest, step: step)).exact(in: unit)
    }

    /// Every load that is possible with a pin.
    public var ladder: LoadLadder {
        guard let addOn else { return stack }
        return LoadLadder(stack.loads + stack.loads.map { unit.exact($0 + addOn) })
    }

    /// Takes over a list of plates. Equal steps are saved as steps, everything else as it is.
    public mutating func use(stack plates: [Weight]) {
        guard let first = plates.first, let last = plates.last else { return }
        let steps = zip(plates, plates.dropFirst()).map { $1 - $0 }
        (lightest, heaviest) = (first, last)
        if let step = steps.min() { self.step = step }
        loads = Set(steps).count > 1 ? plates : nil
    }

    /// Copies everything about the weights, for other exercises at the same station.
    public mutating func useWeights(of other: Machine) {
        (lightest, heaviest, step, addOn, loads) = (other.lightest, other.heaviest, other.step, other.addOn, other.loads)
        (unit, usesPlates, sides, emptyWeight) = (other.unit, other.usesPlates, other.sides, other.emptyWeight)
        checkedAt = other.checkedAt
    }
}

/// One of the plans. Only one is active, the others wait as they are.
public struct TrainingPlan: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    /// Empty as long as nobody gave it one. Its days say enough then, see `TrainingSetup.Plan`.
    public var name: String
    public var createdAt: Date
    public var isActive = false
    /// Its first day is up from here on. `nil` if it was the first plan of all.
    public var startedAt: Date?
    /// When another plan took its place last.
    public var leftAt: Date?
    /// Somebody asked for it then, to begin after the round or the week of the active one.
    public var plannedAt: Date?

    public init(id: UUID = UUID(), name: String, createdAt: Date = .now) {
        self.id = id
        self.name = name
        self.createdAt = createdAt
    }
}

/// One day of the training rhythm.
public struct PlanDay: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var position: Int
    public var name: String
    public var isRest: Bool
    /// One bit per weekday, Monday is 1. Zero as long as the days simply follow each other.
    public var weekdays = 0
    /// Filled in when it is saved. Without one it belongs to the active plan.
    public var planID: UUID?

    /// - Parameter weekday: 0 is Monday.
    public func isOn(weekday: Int) -> Bool { weekdays & (1 << weekday) != 0 }

    public init(id: UUID = UUID(), planID: UUID? = nil, position: Int = 0, name: String, isRest: Bool = false) {
        self.id = id
        self.planID = planID
        self.position = position
        self.name = name
        self.isRest = isRest
    }
}

/// One exercise of a plan day.
public struct PlanSlot: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var planDayID: UUID
    public var position: Int
    public var exerciseID: String
    public var sets: Int
    public var minReps: Int
    public var maxReps: Int
    /// Done in turns with the exercise behind it, with a rest only after both.
    public var pairsWithNext: Bool

    public init(
        id: UUID = UUID(), planDayID: UUID, position: Int = 0, exerciseID: String,
        sets: Int = 2, reps: ClosedRange<Int> = 8...12, pairsWithNext: Bool = false
    ) {
        self.id = id
        self.planDayID = planDayID
        self.position = position
        self.exerciseID = exerciseID
        self.sets = sets
        self.minReps = reps.lowerBound
        self.maxReps = reps.upperBound
        self.pairsWithNext = pairsWithNext
    }
}

/// One visit to the gym. It keeps its own copy of the plan, so later changes do not rewrite the past.
public struct Workout: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var gymID: UUID
    /// The day it came from. That day may be gone by now.
    public var planDayID: UUID?
    public var name: String
    public var startedAt: Date
    /// `nil` while training.
    public var finishedAt: Date?
    /// Set for workouts from another app. All of one import share it, so it can be undone.
    public var importID: UUID?
    /// It was done instead of the day that was up, and that day still comes.
    public var keepsDue = false
}

/// One exercise of a workout.
public struct WorkoutSlot: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var workoutID: UUID
    public var position: Int
    public var exerciseID: String
    /// `nil` for free weights and for exercises without a machine yet.
    public var machineID: UUID?
    public var sets: Int
    public var minReps: Int
    public var maxReps: Int
    /// Done in turns with the exercise behind it, with a rest only after both.
    public var pairsWithNext = false
    /// How the last set felt, if the app asked.
    public var effort: Effort?
}

/// One finished set. It remembers exercise and machine itself, because a slot can be swapped.
public struct SetEntry: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var workoutSlotID: UUID
    public var exerciseID: String
    public var machineID: UUID?
    /// Negative for assistance, relative to body weight for body weight exercises.
    public var load: Weight
    public var reps: Int
    public var completedAt: Date

    public var record: SetRecord { SetRecord(load: load, reps: reps) }
}

/// One finished cardio session.
public struct CardioEntry: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var kind: CardioKind
    public var minutes: Int
    /// Meters per hour.
    public var speed: Int?
    /// Tenths of a percent.
    public var incline: Int?
    public var feeling: CardioFeeling
    public var endedAt: Date
    /// Average beats per minute, if Apple Health knows it.
    public var pulse: Int?
    /// `nil` for a steady session.
    public var intervals: Intervals?

    /// - Parameter minutes: Only if it was over earlier or later than planned.
    public init(
        id: UUID = UUID(), kind: CardioKind, load: CardioLoad, feeling: CardioFeeling, minutes: Int? = nil,
        endedAt: Date = .now
    ) {
        self.id = id
        self.kind = kind
        self.minutes = minutes ?? load.minutes
        self.speed = load.speed
        self.incline = load.incline
        self.intervals = load.intervals
        self.feeling = feeling
        self.endedAt = endedAt
    }

    /// Meters, if the speed is known.
    public var distance: Int? { load.distance(after: minutes * 60) }

    /// What was planned. With intervals it can be longer than what was done.
    public var load: CardioLoad { CardioLoad(minutes: minutes, speed: speed, incline: incline, intervals: intervals) }
}

/// Where a gym is. Only used on the iPhone to pick the right gym.
public struct GymPlace: Codable, Hashable, Sendable {
    public var gymID: UUID
    public var latitude: Double
    public var longitude: Double

    public init(gymID: UUID, latitude: Double, longitude: Double) {
        self.gymID = gymID
        self.latitude = latitude
        self.longitude = longitude
    }

    /// Meters on the ground, good enough for a few kilometers.
    public func distance(latitude: Double, longitude: Double) -> Double {
        let metersPerDegree = 111_320.0
        let north = (latitude - self.latitude) * metersPerDegree
        let east = (longitude - self.longitude) * metersPerDegree * cos(self.latitude * .pi / 180)
        return (north * north + east * east).squareRoot()
    }
}

extension GymPlace: FetchableRecord, PersistableRecord {}

/// One waist measurement.
public struct Waist: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var millimeters: Int
    public var measuredAt: Date

    public init(id: UUID = UUID(), millimeters: Int, measuredAt: Date = .now) {
        self.id = id
        self.millimeters = millimeters
        self.measuredAt = measuredAt
    }
}

extension Waist: FetchableRecord, PersistableRecord {}

/// A stretch of time with one goal for the body. Not to be confused with a `Goal`, which is a load to reach.
public struct Aim: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var phase: Phase
    public var startedAt: Date
    /// When it is time to look back.
    public var weeks: Int
    public var cardioPerWeek: Int
    public var endedAt: Date?

    public init(id: UUID = UUID(), phase: Phase, startedAt: Date = .now, weeks: Int = Phase.usualWeeks) {
        self.id = id
        self.phase = phase
        self.startedAt = startedAt
        self.weeks = weeks
        cardioPerWeek = phase.cardioPerWeek
    }
}

extension Phase: @retroactive DatabaseValueConvertible {}
extension Aim: FetchableRecord, PersistableRecord {}

/// A stretch of time without training on purpose. Goals, duels and streaks wait for it.
public struct TimeOff: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var startedAt: Date
    /// The first day back, if it is known.
    public var until: Date?
    /// Set if somebody came back by hand.
    public var endedAt: Date?

    public init(id: UUID = UUID(), startedAt: Date = .now, until: Date? = nil) {
        self.id = id
        self.startedAt = startedAt
        self.until = until
    }

    /// When it was or will be over. `nil` as long as nobody knows.
    public var end: Date? { [until, endedAt].compactMap(\.self).min() }

    public func contains(_ date: Date) -> Bool { startedAt <= date && date < end ?? .distantFuture }

    /// Calendar days in a stretch of time, for example since a goal was set.
    public func days(from start: Date, to end: Date, calendar: Calendar = .current) -> Int {
        let first = calendar.startOfDay(for: max(start, startedAt))
        let last = calendar.startOfDay(for: min(end, self.end ?? .distantFuture))
        return max(0, calendar.dateComponents([.day], from: first, to: last).day ?? 0)
    }
}

extension TimeOff: FetchableRecord, PersistableRecord {}

/// Portions of protein on one day.
public struct ProteinDay: Codable, Hashable, Sendable {
    /// "2026-12-28", so a trip through time zones moves nothing.
    public var day: String
    public var portions: Int

    public static func key(for date: Date, calendar: Calendar = .current) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        func digits(_ value: Int?, _ count: Int) -> String {
            let text = "\(value ?? 0)"
            return String(repeating: "0", count: max(0, count - text.count)) + text
        }
        return "\(digits(parts.year, 4))-\(digits(parts.month, 2))-\(digits(parts.day, 2))"
    }
}

extension ProteinDay: FetchableRecord, PersistableRecord {}

/// One look at the scale.
public struct BodyWeight: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var weight: Weight
    public var measuredAt: Date
    /// Set for values from another app, so an import can be undone.
    public var importID: UUID?

    public init(id: UUID = UUID(), weight: Weight, measuredAt: Date = .now, importID: UUID? = nil) {
        self.id = id
        self.weight = weight
        self.measuredAt = measuredAt
        self.importID = importID
    }
}

extension BodyWeight: FetchableRecord, PersistableRecord {}
extension CardioEntry: FetchableRecord, PersistableRecord {}
extension Workout: FetchableRecord, PersistableRecord {}
extension WorkoutSlot: FetchableRecord, PersistableRecord {}
extension SetEntry: FetchableRecord, PersistableRecord {}
extension Gym: FetchableRecord, PersistableRecord {}
extension Machine: FetchableRecord, PersistableRecord {}
extension TrainingPlan: FetchableRecord, PersistableRecord {
    public static let databaseTableName = "plan"
}
extension PlanDay: FetchableRecord, PersistableRecord {}
extension PlanSlot: FetchableRecord, PersistableRecord {}

/// Weights are stored as whole grams.
extension Weight: @retroactive DatabaseValueConvertible {
    public var databaseValue: DatabaseValue { grams.databaseValue }

    public static func fromDatabaseValue(_ value: DatabaseValue) -> Weight? {
        Int.fromDatabaseValue(value).map(Weight.init(grams:))
    }
}

extension Effort: @retroactive DatabaseValueConvertible {}

/// A load the user wants to reach in one exercise.
public struct Goal: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var exerciseID: String
    /// `nil` for free weights. Loads of different machines cannot be compared.
    public var machineID: UUID?
    public var load: Weight
    public var reps: Int
    /// Estimated strength when the goal was set, so the way can be shown.
    public var startStrength: Double
    public var createdAt: Date
    public var reachedAt: Date?

    public init(
        id: UUID = UUID(), exerciseID: String, machineID: UUID?, load: Weight, reps: Int, startStrength: Double,
        createdAt: Date = .now
    ) {
        self.id = id
        self.exerciseID = exerciseID
        self.machineID = machineID
        self.load = load
        self.reps = reps
        self.startStrength = startStrength
        self.createdAt = createdAt
    }

    public func isReached(by set: SetRecord) -> Bool {
        set.load >= load && set.reps >= reps
    }
}

extension Goal: FetchableRecord, PersistableRecord {}

/// An exercise that Encore did not know.
public struct OwnExercise: Codable, Hashable, Identifiable, Sendable {
    public var id: String
    public var name: String
    public var equipment: Equipment
    public var direct: [Muscle]
    public var indirect: [Muscle]
    public var isTimed: Bool
    public var isOneSided: Bool
    /// A built-in exercise whose figure comes close.
    public var figure: String
    public var createdAt: Date
    /// Hidden from the search. The history keeps it.
    public var archivedAt: Date?

    public init(
        id: String = "own-" + UUID().uuidString.lowercased(), name: String, equipment: Equipment, direct: [Muscle],
        indirect: [Muscle], isTimed: Bool = false, isOneSided: Bool = false, figure: String, createdAt: Date = .now
    ) {
        self.id = id
        self.name = name
        self.equipment = equipment
        self.direct = direct
        self.indirect = indirect
        self.isTimed = isTimed
        self.isOneSided = isOneSided
        self.figure = figure
        self.createdAt = createdAt
    }

    public var definition: ExerciseDefinition {
        ExerciseDefinition(
            ownID: id, name: name, equipment: equipment, direct: Set(direct), indirect: Set(indirect), isTimed: isTimed,
            isOneSided: isOneSided, figure: figure)
    }
}

extension OwnExercise: FetchableRecord, PersistableRecord {}
extension Equipment: @retroactive DatabaseValueConvertible {}
extension WeightUnit: @retroactive DatabaseValueConvertible {}

/// Something to remember about an exercise. The setup of a machine is not part of it, that belongs to the machine.
public struct ExerciseNote: Codable, Hashable, Identifiable, Sendable {
    public var exerciseID: String
    public var text: String
    /// Gone after it was shown in one more workout.
    public var isOnce: Bool
    public var writtenAt: Date
    public var id: String { exerciseID }

    public init(exerciseID: String, text: String, isOnce: Bool, writtenAt: Date = .now) {
        self.exerciseID = exerciseID
        self.text = text
        self.isOnce = isOnce
        self.writtenAt = writtenAt
    }
}

extension ExerciseNote: FetchableRecord, PersistableRecord {}
