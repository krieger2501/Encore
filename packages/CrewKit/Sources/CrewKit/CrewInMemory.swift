import Foundation
import TrainingCore

/// A crew server without a server, for UI tests and previews. It starts with two made-up crews if asked to.
public actor CrewInMemory: CrewService {
    private var list: [Crew]
    private var gyms: [UUID: SharedGym] = [:]
    /// Plans by member.
    private var plans: [UUID: CrewPlan] = [:]

    public init(hasCrews: Bool) {
        list = hasCrews ? Self.examples : []
        for crew in list {
            for gym in crew.gyms { gyms[gym.id] = Self.exampleGym(gym.name) }
            for plan in crew.plans ?? [] { plans[plan.member] = Self.examplePlan }
        }
    }

    public func signUp() -> String { "test" }
    public func deleteAccount() { list = [] }
    public func crews(monday: String, month: String) -> [Crew] { list }

    public func create(name: String, hasDuel: Bool, hasGoal: Bool, myName: String, shares: CrewShares) -> UUID {
        let me = Crew.Member(name: myName, isOwner: true, shares: shares)
        let crew = Crew(name: name, hasDuel: hasDuel, hasGoal: hasGoal, me: me.id, code: Self.code, members: [me], plans: [], notices: false)
        list.append(crew)
        return crew.id
    }

    public func change(_ crew: UUID, name: String, hasDuel: Bool, hasGoal: Bool) throws {
        try edit(crew) { ($0.name, $0.hasDuel, $0.hasGoal) = (name, hasDuel, hasGoal) }
    }

    public func renewCode(of crew: UUID) throws {
        try edit(crew) { $0.code = Crew.Code(text: "SCHEIBE-730164", expiresAt: .now.addingTimeInterval(7 * 86_400)) }
    }

    public func invitation(code: String) throws -> Invitation {
        guard code.uppercased().contains("HANTEL") else { throw CrewError.refused("noCode") }
        return Invitation(name: "Kellerkinder", hasDuel: true, hasGoal: true, members: ["Jonas", "Lea", "Max"])
    }

    public func join(code: String, myName: String, shares: CrewShares) throws -> UUID {
        _ = try invitation(code: code)
        var crew = Self.examples[0]
        for index in crew.members.indices where crew.members[index].id == crew.me {
            crew.members[index].name = myName
            crew.members[index].shares = shares
        }
        list.append(crew)
        return crew.id
    }

    public func changeMe(in crew: UUID, name: String, shares: CrewShares) throws {
        try edit(crew) { crew in
            guard let index = crew.members.firstIndex(where: { $0.id == crew.me }) else { return }
            crew.members[index].name = name
            crew.members[index].shares = shares
            if !shares.plates { crew.members[index].plates = nil }
        }
    }

    public func remove(_ member: UUID, from crew: UUID) throws {
        try edit(crew) { $0.members.removeAll { $0.id == member } }
        list.removeAll { $0.id == crew && $0.me == member }
    }

    public func allowNotices(from crew: UUID, device: String) throws { try edit(crew) { $0.notices = true } }
    public func stopNotices(from crew: UUID) throws { try edit(crew) { $0.notices = false } }

    public func send(_ progress: CrewProgress) {
        for index in list.indices {
            guard let me = list[index].members.firstIndex(where: { $0.id == list[index].me }), let week = progress.weeks.first,
                let shares = list[index].members[me].shares
            else { continue }
            // The made-up crews keep their numbers until there is something real.
            if shares.plates, week.plates > 0 { list[index].members[me].plates = week.plates }
            if shares.plates || shares.days { list[index].members[me].away = week.away }
            if shares.days, !week.days.isEmpty { list[index].members[me].days = week.days }
        }
    }

    public func send(_ news: CrewNews) {}

    public func setCheer(_ isOn: Bool, for event: UUID, in crew: UUID) throws {
        try edit(crew) { crew in
            guard let index = crew.events.firstIndex(where: { $0.id == event }) else { return }
            crew.events[index].cheers += isOn ? 1 : -1
            crew.events[index].cheered = isOn
        }
    }

    public func gym(_ gym: UUID, in crew: UUID) throws -> SharedGym {
        guard let found = gyms[gym] else { throw CrewError.refused("noGym") }
        return found
    }

    public func share(_ gym: SharedGym, id: UUID, in crew: UUID) throws {
        gyms[id] = gym
        try edit(crew) { crew in
            crew.gyms.removeAll { $0.id == id }
            crew.gyms.append(.init(id: id, member: crew.me, name: gym.name, machineCount: gym.machines.count))
        }
    }

    public func unshare(_ gym: UUID, in crew: UUID) throws {
        try edit(crew) { $0.gyms.removeAll { $0.id == gym } }
    }

    public func plan(of member: UUID, in crew: UUID) throws -> CrewPlan {
        guard let plan = plans[member] else { throw CrewError.refused("noPlan") }
        return plan
    }

    public func share(_ plan: CrewPlan, in crew: UUID) throws {
        try edit(crew) { crew in
            plans[crew.me] = plan
            crew.plans = (crew.plans ?? []).filter { $0.member != crew.me }
                + [.init(member: crew.me, trainings: plan.days.count { !$0.slots.isEmpty })]
            crew.events.removeAll { $0.member == crew.me && $0.kind == "plan" }
            crew.events.insert(.init(member: crew.me, kind: "plan"), at: 0)
        }
    }

    public func unsharePlan(in crew: UUID) throws {
        try edit(crew) { crew in
            plans[crew.me] = nil
            crew.plans?.removeAll { $0.member == crew.me }
            crew.events.removeAll { $0.member == crew.me && $0.kind == "plan" }
        }
    }

    private func edit(_ id: UUID, _ change: (inout Crew) -> Void) throws {
        guard let index = list.firstIndex(where: { $0.id == id }) else { throw CrewError.refused("noCrew") }
        change(&list[index])
    }

    // MARK: - Examples

    private static var code: Crew.Code { .init(text: "HANTEL-482719", expiresAt: .now.addingTimeInterval(7 * 86_400)) }

    private static var examples: [Crew] {
        let all = CrewShares(plates: true, weight: true, medals: true, days: false)
        let me = Crew.Member(name: "Alex", plates: 9, platesLastWeek: 11, shares: all)
        let jonas = Crew.Member(name: "Jonas", isOwner: true, plates: 10, platesLastWeek: 10)
        let lea = Crew.Member(name: "Lea", plates: 7, platesLastWeek: 12)
        let max = Crew.Member(name: "Max", plates: 4, platesLastWeek: 6)
        let gym = Crew.Gym(member: max.id, name: "Uni-Gym", machineCount: 4)
        let duel = Crew(
            name: "Kellerkinder", hasDuel: true, hasGoal: true, me: me.id, code: code, members: [jonas, me, lea, max],
            kilograms: 312_000, kilogramsLastMonth: 286_000,
            events: [
                .init(member: lea.id, kind: "medal", subject: "workouts", value: 100, at: .now.addingTimeInterval(-3600)),
                .init(member: max.id, kind: "gym", subject: gym.id.uuidString, at: .now.addingTimeInterval(-90_000)),
                .init(member: max.id, kind: "plan", at: .now.addingTimeInterval(-93_000)),
                .init(
                    member: jonas.id, kind: "goal", subject: "chest-press-machine", at: .now.addingTimeInterval(-95_000), cheers: 2,
                    cheered: true),
            ],
            gyms: [gym], plans: [.init(member: max.id, trainings: 2)], notices: false)
        let days = CrewShares(plates: false, weight: false, medals: false, days: true)
        let alex = Crew.Member(name: "Alex", isOwner: true, days: [.day(0), .day(1), .day(3), .day(4)], shares: days)
        let kim = Crew.Member(name: "Kim", days: [.day(1), .day(4)])
        let robin = Crew.Member(name: "Robin", days: [])
        let family = Crew(
            name: "Familie", hasDuel: false, hasGoal: false, me: alex.id, members: [alex, kim, robin],
            events: [.init(member: robin.id, kind: "joined", at: .now.addingTimeInterval(-100_000))], plans: [],
            notices: false)
        return [duel, family]
    }

    private static let examplePlan: CrewPlan = {
        func day(_ name: String, _ exercises: [String]) -> CrewPlan.Day {
            .init(
                name: name, isRest: false, weekdays: 0,
                slots: exercises.map { .init(exerciseID: $0, sets: 3, minReps: 8, maxReps: 12, pairsWithNext: false) })
        }
        return CrewPlan(days: [
            day("Push", ["chest-press-machine", "pec-deck"]), day("Pull", ["lat-pulldown-wide", "pull-up-wide"]),
            .init(name: "", isRest: true, weekdays: 0, slots: []),
        ])
    }()

    private static func exampleGym(_ name: String) -> SharedGym {
        func machine(_ id: String, _ name: String, _ heaviest: Double) -> SharedGym.Machine {
            .init(exerciseID: id, name: name, lightest: .kilograms(5), heaviest: .kilograms(heaviest), step: .kilograms(5))
        }
        return SharedGym(
            name: name, equipment: GymEquipment(),
            machines: [
                machine("leg-press", "Beinpresse", 200), machine("chest-press-machine", "Brustpresse", 100),
                machine("lat-pulldown-wide", "Latzug", 120), machine("pec-deck", "Butterfly", 110),
            ])
    }
}
