import Foundation
import TrainingCore

/// A crew as the server describes it. See `docs/crew.md`.
public struct Crew: Codable, Hashable, Identifiable, Sendable {
    public struct Member: Codable, Hashable, Identifiable, Sendable {
        public var id: UUID
        public var name: String
        public var isOwner: Bool
        /// Out of twelve. `nil` if this person does not share it, or has not trained yet.
        public var plates: Int?
        public var platesLastWeek: Int?
        /// The days with training in this week.
        public var days: TrainingDays?
        /// On a break this week. An older server does not know it.
        public var away: Bool?
        /// Only known for yourself.
        public var shares: CrewShares?

        public var isAway: Bool { away == true }

        public init(
            id: UUID = UUID(), name: String, isOwner: Bool = false, plates: Int? = nil, platesLastWeek: Int? = nil,
            days: TrainingDays? = nil, away: Bool? = nil, shares: CrewShares? = nil
        ) {
            self.away = away
            self.id = id
            self.name = name
            self.isOwner = isOwner
            self.plates = plates
            self.platesLastWeek = platesLastWeek
            self.days = days
            self.shares = shares
        }
    }

    public struct Code: Codable, Hashable, Sendable {
        public var text: String
        public var expiresAt: Date

        public init(text: String, expiresAt: Date) {
            self.text = text
            self.expiresAt = expiresAt
        }
    }

    public struct Event: Codable, Hashable, Identifiable, Sendable {
        public var id: UUID
        public var member: UUID
        public var kind: String
        /// An exercise, a kind of medal or a gym, depending on `kind`.
        public var subject: String?
        public var value: Int?
        public var at: Date
        public var cheers: Int
        public var cheered: Bool

        public init(
            id: UUID = UUID(), member: UUID, kind: String, subject: String? = nil, value: Int? = nil, at: Date = .now,
            cheers: Int = 0, cheered: Bool = false
        ) {
            self.id = id
            self.member = member
            self.kind = kind
            self.subject = subject
            self.value = value
            self.at = at
            self.cheers = cheers
            self.cheered = cheered
        }
    }

    public struct Gym: Codable, Hashable, Identifiable, Sendable {
        public var id: UUID
        public var member: UUID
        public var name: String
        public var machineCount: Int

        public init(id: UUID = UUID(), member: UUID, name: String, machineCount: Int) {
            self.id = id
            self.member = member
            self.name = name
            self.machineCount = machineCount
        }
    }

    /// That somebody shares a plan, and how large it is.
    public struct Plan: Codable, Hashable, Sendable {
        public var member: UUID
        public var trainings: Int

        public init(member: UUID, trainings: Int) {
            self.member = member
            self.trainings = trainings
        }
    }

    public var id: UUID
    public var name: String
    public var hasDuel: Bool
    public var hasGoal: Bool
    /// Your own membership.
    public var me: UUID
    /// `nil` if the last one is too old.
    public var code: Code?
    public var members: [Member]
    /// Moved by everybody together in this month.
    public var kilograms: Int
    public var kilogramsLastMonth: Int
    public var events: [Event]
    public var gyms: [Gym]
    /// One per person at most. `nil` if the server is older and does not know plans.
    public var plans: [Plan]?
    /// This crew may send notices. `nil` if the server cannot send any.
    public var notices: Bool?

    public init(
        id: UUID = UUID(), name: String, hasDuel: Bool, hasGoal: Bool, me: UUID, code: Code? = nil, members: [Member],
        kilograms: Int = 0, kilogramsLastMonth: Int = 0, events: [Event] = [], gyms: [Gym] = [],
        plans: [Plan]? = nil, notices: Bool? = nil
    ) {
        self.id = id
        self.name = name
        self.hasDuel = hasDuel
        self.hasGoal = hasGoal
        self.me = me
        self.code = code
        self.members = members
        self.kilograms = kilograms
        self.kilogramsLastMonth = kilogramsLastMonth
        self.events = events
        self.gyms = gyms
        self.plans = plans
        self.notices = notices
    }

    public func plan(of member: UUID) -> Plan? { plans?.first { $0.member == member } }

    public var myself: Member? { members.first { $0.id == me } }

    /// The most plates first, and whoever is on a break last. People with the same number stay in the order they joined.
    public func ranking(lastWeek: Bool = false) -> [Member] {
        func plates(_ member: Member) -> Int {
            if lastWeek { return member.platesLastWeek ?? 0 }
            return member.isAway ? -1 : member.plates ?? 0
        }
        return members.enumerated()
            .sorted { (-plates($0.element), $0.offset) < (-plates($1.element), $1.offset) }
            .map(\.element)
    }
}

/// What one crew may see of you.
public struct CrewShares: Codable, Hashable, Sendable {
    public var plates: Bool
    /// Moved kilograms, which others only see as a sum of everybody.
    public var weight: Bool
    /// Reached goals and milestones.
    public var medals: Bool
    public var days: Bool

    public init(plates: Bool, weight: Bool, medals: Bool, days: Bool) {
        self.plates = plates
        self.weight = weight
        self.medals = medals
        self.days = days
    }

    /// Only what the crew needs for what it does.
    public static func fitting(hasDuel: Bool, hasGoal: Bool) -> CrewShares {
        CrewShares(plates: hasDuel, weight: hasGoal, medals: hasDuel || hasGoal, days: !hasDuel && !hasGoal)
    }
}

/// The days of a week, Monday first.
public struct TrainingDays: OptionSet, Codable, Hashable, Sendable {
    public let rawValue: Int

    public init(rawValue: Int) { self.rawValue = rawValue }

    /// - Parameter day: 0 is Monday.
    public static func day(_ day: Int) -> TrainingDays { TrainingDays(rawValue: 1 << day) }

    public func contains(day: Int) -> Bool { contains(.day(day)) }
    public var count: Int { rawValue.nonzeroBitCount }
}

/// What a code leads to, before joining.
public struct Invitation: Codable, Hashable, Sendable {
    public var name: String
    public var hasDuel: Bool
    public var hasGoal: Bool
    public var members: [String]

    public init(name: String, hasDuel: Bool, hasGoal: Bool, members: [String]) {
        self.name = name
        self.hasDuel = hasDuel
        self.hasGoal = hasGoal
        self.members = members
    }
}

/// The numbers that are sent, already added up.
public struct CrewProgress: Codable, Hashable, Sendable {
    public struct Week: Codable, Hashable, Sendable {
        /// "2026-12-28"
        public var monday: String
        public var plates: Int
        public var days: TrainingDays
        /// Left out when it is not true, so an older server understands the rest.
        public var away: Bool?

        public init(monday: String, plates: Int, days: TrainingDays, isAway: Bool = false) {
            away = isAway ? true : nil
            self.monday = monday
            self.plates = plates
            self.days = days
        }
    }

    public struct Month: Codable, Hashable, Sendable {
        /// "2026-12-01"
        public var first: String
        public var kilograms: Int

        public init(first: String, kilograms: Int) {
            self.first = first
            self.kilograms = kilograms
        }
    }

    public var weeks: [Week]
    public var months: [Month]

    public init(weeks: [Week], months: [Month]) {
        self.weeks = weeks
        self.months = months
    }
}

/// News that the app itself reports. The key keeps the same thing from showing up twice.
public struct CrewNews: Codable, Hashable, Sendable {
    public var kind: String
    public var key: String
    public var subject: String
    public var value: Int?

    /// - Returns: `nil` for medals that would give away a weight.
    public static func medal(_ medal: Medal) -> CrewNews? {
        guard [.workouts, .weeksInARow, .tonnes].contains(medal.kind) else { return nil }
        return CrewNews(
            kind: "medal", key: "\(medal.kind.rawValue)-\(medal.value)", subject: medal.kind.rawValue, value: medal.value)
    }

    /// Only the exercise, never the weight.
    public static func goal(id: UUID, exerciseID: String) -> CrewNews {
        CrewNews(kind: "goal", key: "goal-\(id.uuidString.lowercased())", subject: exerciseID, value: nil)
    }
}

/// A gym with its machines, without personal settings.
public struct SharedGym: Codable, Hashable, Sendable {
    public struct Machine: Codable, Hashable, Sendable {
        public var exerciseID: String
        public var name: String
        public var lightest: Weight
        public var heaviest: Weight
        public var step: Weight
        public var addOn: Weight?
        /// Every plate, if they do not go up in equal steps.
        public var loads: [Weight]?
        /// The rest is only there if it is not the usual: kilograms and a stack with a pin.
        public var unit: WeightUnit?
        public var sides: Int?
        public var emptyWeight: Weight?

        /// Loaded with plates instead of a pin.
        public var usesPlates: Bool { sides != nil }

        public init(exerciseID: String, name: String, lightest: Weight, heaviest: Weight, step: Weight, addOn: Weight? = nil) {
            self.exerciseID = exerciseID
            self.name = name
            self.lightest = lightest
            self.heaviest = heaviest
            self.step = step
            self.addOn = addOn
        }
    }

    public var name: String
    public var equipment: GymEquipment
    public var machines: [Machine]

    public init(name: String, equipment: GymEquipment, machines: [Machine]) {
        self.name = name
        self.equipment = equipment
        self.machines = machines
    }
}

/// A training plan as a crew gets it: days, exercises from the catalog, sets and repetitions. It has no field for a weight.
public struct CrewPlan: Codable, Hashable, Sendable {
    public struct Day: Codable, Hashable, Sendable {
        public var name: String
        public var isRest: Bool
        /// One bit per weekday, Monday first. 0 without fixed days.
        public var weekdays: Int
        public var slots: [Slot]

        public init(name: String, isRest: Bool, weekdays: Int, slots: [Slot]) {
            self.name = name
            self.isRest = isRest
            self.weekdays = weekdays
            self.slots = slots
        }
    }

    public struct Slot: Codable, Hashable, Sendable {
        public var exerciseID: String
        public var sets: Int
        public var minReps: Int
        public var maxReps: Int
        public var pairsWithNext: Bool

        public init(exerciseID: String, sets: Int, minReps: Int, maxReps: Int, pairsWithNext: Bool) {
            self.exerciseID = exerciseID
            self.sets = sets
            self.minReps = minReps
            self.maxReps = maxReps
            self.pairsWithNext = pairsWithNext
        }
    }

    public var days: [Day]

    public init(days: [Day]) { self.days = days }
}
