public struct ImportedPlan: Equatable, Sendable {
    public struct Slot: Equatable, Sendable {
        public var key: ExerciseKey
        public var sets: Int
        /// The least repetitions to do. Missing for exercises on time.
        public var reps: Int?
        /// Neighbours that share a number are done in turns.
        public var superset: Int?
    }

    public struct Day: Equatable, Sendable {
        public var name: String
        public var slots: [Slot]
    }

    public var name: String
    public var created: LocalTimestamp
    public var days: [Day]
}

public struct ImportedWeight: Equatable, Sendable {
    public var date: LocalTimestamp
    public var weight: Weight

    public init(date: LocalTimestamp, weight: Weight) {
        self.date = date
        self.weight = weight
    }
}

extension ImportedPlan {
    /// The plan as Encore would save it. The source knows no rest days, so they are added: one after each day for up
    /// to three training days, otherwise one after every second.
    /// - Parameter exerciseID: The exercise in the catalog, or `nil` to leave it out.
    public func template(exerciseID: (ExerciseKey) -> String?) -> PlanTemplate {
        let trainingDays = days.compactMap { day -> PlanTemplate.Day? in
            var slots: [PlanTemplate.Slot] = []
            var superset: Int?
            for slot in day.slots {
                guard let id = exerciseID(slot.key) else { continue }
                if let superset, superset == slot.superset { slots[slots.count - 1].pairsWithNext = true }
                superset = slot.superset
                slots.append(.init(id, sets: slot.sets, reps: Self.range(from: slot.reps ?? 8)))
            }
            return slots.isEmpty ? nil : PlanTemplate.Day(name: day.name, slots: slots)
        }
        let daysInARow = trainingDays.count <= 3 ? 1 : 2
        var rhythm: [PlanTemplate.Day] = []
        for (index, day) in trainingDays.enumerated() {
            rhythm.append(day)
            if (index + 1).isMultiple(of: daysInARow) || index == trainingDays.count - 1 {
                rhythm.append(PlanTemplate.Day(name: "", slots: []))
            }
        }
        return PlanTemplate(id: "imported", name: name, days: rhythm)
    }

    /// 5 becomes 5 to 8, 8 becomes 8 to 12, 10 becomes 10 to 15.
    static func range(from reps: Int) -> ClosedRange<Int> {
        let low = max(1, reps)
        return low...(low + min(5, max(3, low / 2)))
    }
}
