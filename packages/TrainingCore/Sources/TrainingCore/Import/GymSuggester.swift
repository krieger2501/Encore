/// Suggests which workouts belong to the same gym, using nothing but the loads.
///
/// Exports do not name the gym, but the equipment leaves traces: one dumbbell rack goes up in 2 kg
/// steps, another in 2.5 kg steps, a third is labelled in pounds. Workouts without such a trace are
/// matched by the machine loads they share with the others.
///
/// This is a suggestion only. Two gyms with the same dumbbell steps end up in one group,
/// so the user always confirms, splits or renames the groups.
public struct GymSuggester: Sendable {
    public enum Clue: String, Hashable, CaseIterable, Sendable {
        case twoKilogramSteps
        case twoAndAHalfKilogramSteps
        case pounds
    }

    public enum Confidence: Hashable, Sendable {
        case directClue
        case sharedMachineLoads
    }

    public struct Assignment: Hashable, Sendable {
        public var clue: Clue
        public var confidence: Confidence

        public init(clue: Clue, confidence: Confidence) {
            self.clue = clue
            self.confidence = confidence
        }
    }

    /// How names of the source app are recognised as dumbbell, machine or cable exercises.
    public struct Vocabulary: Sendable {
        public var dumbbell: Set<String>
        public var stationary: Set<String>

        public init(dumbbell: Set<String>, stationary: Set<String>) {
            self.dumbbell = dumbbell
            self.stationary = stationary
        }

        /// The words of all apps that can be imported. They do not get in each other's way.
        public static let known = Vocabulary(
            dumbbell: ["Kurzhanteln", "Dumbbell"],
            stationary: ["Maschine", "Kabelzug", "Machine", "Cable", "Plate Loaded"])
    }

    /// Machines get replaced, so only workouts close in time are compared.
    public static let comparisonWindowInDays = 180
    public static let requiredAgreement = 0.8
    public static let requiredEvidence = 1.5

    public var vocabulary: Vocabulary

    public init(vocabulary: Vocabulary = .known) {
        self.vocabulary = vocabulary
    }

    /// Returns one entry per workout, or `nil` where the loads do not tell.
    public func assignments(for workouts: [ImportedWorkout]) -> [Assignment?] {
        let direct = workouts.map(directClue)
        let days = workouts.map(\.start.dayNumber)
        let machineLoads = workouts.map(stationaryLoads)

        var occurrences: [MachineLoad: [Int]] = [:]
        for (index, loads) in machineLoads.enumerated() where direct[index] != nil {
            for load in loads { occurrences[load, default: []].append(index) }
        }

        return workouts.indices.map { index in
            if let clue = direct[index] { return Assignment(clue: clue, confidence: .directClue) }

            var votes: [Clue: Double] = [:]
            for load in machineLoads[index] {
                let clues = (occurrences[load] ?? [])
                    .filter { abs(days[$0] - days[index]) <= Self.comparisonWindowInDays }
                    .compactMap { direct[$0] }
                for clue in clues { votes[clue, default: 0] += 1 / Double(clues.count) }
            }
            let total = votes.values.reduce(0, +)
            guard let best = votes.max(by: { $0.value < $1.value }),
                best.value >= Self.requiredEvidence, best.value / total >= Self.requiredAgreement
            else { return nil }
            return Assignment(clue: best.key, confidence: .sharedMachineLoads)
        }
    }

    // MARK: - Clues

    private struct MachineLoad: Hashable {
        var exercise: ExerciseKey
        var load: Weight
    }

    private func stationaryLoads(in workout: ImportedWorkout) -> Set<MachineLoad> {
        Set(workout.exercises.filter { vocabulary.stationary.contains($0.key.equipment) }.flatMap { exercise in
            exercise.sets.compactMap(\.record).map { MachineLoad(exercise: exercise.key, load: $0.load) }
        })
    }

    private func directClue(in workout: ImportedWorkout) -> Clue? {
        let allLoads = workout.exercises.flatMap(\.sets).compactMap(\.record?.load).filter { $0 != .zero }
        guard !allLoads.isEmpty else { return nil }
        if allLoads.filter(isConvertedFromPounds).count * 2 >= allLoads.count { return .pounds }

        let dumbbells = workout.exercises
            .filter { vocabulary.dumbbell.contains($0.key.equipment) }
            .flatMap(\.sets).compactMap(\.record?.load)
        let hasTwos = dumbbells.contains { $0.grams % 2000 == 0 && $0.grams % 5000 != 0 }
        let hasTwoAndAHalves = dumbbells.contains { $0.grams % 2500 == 0 && $0.grams % 5000 != 0 }
        switch (hasTwos, hasTwoAndAHalves) {
        case (true, false): return .twoKilogramSteps
        case (false, true): return .twoAndAHalfKilogramSteps
        default: return nil
        }
    }

    /// 25 lb is exported as 11.3 kg. Kilogram stacks move in steps of 0.25 kg at the finest.
    private func isConvertedFromPounds(_ load: Weight) -> Bool {
        load.grams % 250 != 0
    }
}

extension LocalTimestamp {
    /// Days since 1970-01-01 in the Gregorian calendar.
    public var dayNumber: Int {
        let shiftedYear = month <= 2 ? year - 1 : year
        let era = shiftedYear / 400
        let yearOfEra = shiftedYear - era * 400
        let dayOfYear = (153 * (month + (month > 2 ? -3 : 9)) + 2) / 5 + day - 1
        return era * 146_097 + yearOfEra * 365 + yearOfEra / 4 - yearOfEra / 100 + dayOfYear - 719_468
    }
}
