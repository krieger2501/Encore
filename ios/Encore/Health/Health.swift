import Foundation
import HealthKit
import TrainingCore
import TrainingStore

/// The only place that talks to Apple Health. Everything here is an extra: if something fails, the app goes on without it.
enum Health {
    private static let store = HKHealthStore()
    private static let pulse = HKQuantityType(.heartRate)
    private static let steps = HKQuantityType(.stepCount)
    private static let bodyMass = HKQuantityType(.bodyMass)
    private static let food = HKQuantityType(.dietaryEnergyConsumed)
    private static let waistSize = HKQuantityType(.waistCircumference)
    private static let perMinute = HKUnit.count().unitDivided(by: .minute())

    static var isAvailable: Bool { HKHealthStore.isHealthDataAvailable() }

    /// Asks only for what the switched-on modules need. iOS shows its own sheet and never says what was refused.
    static func requestAccess(cardio: Bool, bodyWeight: Bool, waist: Bool, food wantsFood: Bool) async throws {
        var share: Set<HKSampleType> = [HKObjectType.workoutType()]
        var read: Set<HKObjectType> = [steps]
        if cardio { read.insert(pulse) }
        if bodyWeight {
            share.insert(bodyMass)
            read.insert(bodyMass)
        }
        if waist { share.insert(waistSize) }
        if wantsFood { read.insert(food) }
        try await store.requestAuthorization(toShare: share, read: read)
    }

    // MARK: - Writing

    static func save(_ workout: Workout, end: Date) async {
        await save(id: workout.id, .traditionalStrengthTraining, start: workout.startedAt, end: end, isOutdoor: false)
    }

    /// Replaces an earlier version of the same entry.
    static func save(_ entry: CardioEntry) async {
        await delete(entry.id, isWeight: false)
        let start = entry.endedAt.addingTimeInterval(TimeInterval(-60 * entry.minutes))
        let isOutdoor = entry.kind == .outdoorWalk || entry.kind == .outdoorRun
        await save(id: entry.id, entry.activity, start: start, end: entry.endedAt, isOutdoor: isOutdoor)
    }

    static func save(_ weight: BodyWeight) async {
        let quantity = HKQuantity(unit: .gram(), doubleValue: Double(weight.weight.grams))
        let sample = HKQuantitySample(
            type: bodyMass, quantity: quantity, start: weight.measuredAt, end: weight.measuredAt,
            metadata: [HKMetadataKeyExternalUUID: weight.id.uuidString])
        do { try await store.save(sample) } catch { reportInTests(error) }
    }

    static func save(_ waist: Waist) async {
        let quantity = HKQuantity(unit: .meterUnit(with: .milli), doubleValue: Double(waist.millimeters))
        let sample = HKQuantitySample(
            type: waistSize, quantity: quantity, start: waist.measuredAt, end: waist.measuredAt,
            metadata: [HKMetadataKeyExternalUUID: waist.id.uuidString])
        try? await store.save(sample)
    }

    /// Only ever touches what Encore wrote itself.
    static func delete(_ id: UUID, isWeight: Bool) async {
        let mine = HKQuery.predicateForObjects(
            withMetadataKey: HKMetadataKeyExternalUUID, operatorType: .equalTo, value: id.uuidString)
        _ = try? await store.deleteObjects(of: isWeight ? bodyMass : HKObjectType.workoutType(), predicate: mine)
    }

    private static func save(
        id: UUID, _ activity: HKWorkoutActivityType, start: Date, end: Date, isOutdoor: Bool
    ) async {
        guard end > start else { return }
        let configuration = HKWorkoutConfiguration()
        configuration.activityType = activity
        configuration.locationType = isOutdoor ? .outdoor : .indoor
        let builder = HKWorkoutBuilder(healthStore: store, configuration: configuration, device: .local())
        do {
            try await builder.beginCollection(at: start)
            try await builder.addMetadata([HKMetadataKeyExternalUUID: id.uuidString])
            try await builder.endCollection(at: end)
            _ = try await builder.finishWorkout()
        } catch {
            builder.discardWorkout()
            reportInTests(error)
        }
    }

    /// Users should never notice a failed copy, but tests have to.
    private static func reportInTests(_ error: any Error) {
        #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("-inMemory") { fatalError("Apple Health: \(error)") }
        #endif
    }

    // MARK: - Reading

    /// Average steps of the last seven full days. Today would only pull the average down.
    static func dailySteps() async -> Int? {
        let today = Calendar.current.startOfDay(for: .now)
        guard let start = Calendar.current.date(byAdding: .day, value: -7, to: today) else { return nil }
        let result = await statistics(of: steps, from: start, to: today, .cumulativeSum)
        guard let sum = result?.sumQuantity()?.doubleValue(for: .count()), sum > 0 else { return nil }
        return Int(sum / 7)
    }

    /// What was eaten on the last seven full days, from the app with the most days. `nil` with fewer than three.
    static func eaten() async -> Eaten? {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        guard let start = calendar.date(byAdding: .day, value: -7, to: today) else { return nil }
        let period = HKQuery.predicateForSamples(withStart: start, end: today)
        let query = HKSampleQueryDescriptor(
            predicates: [.quantitySample(type: food, predicate: period)], sortDescriptors: [SortDescriptor(\.startDate)])
        let samples = (try? await query.result(for: store)) ?? []
        // Two apps would count the same meal twice.
        let bySource = Dictionary(grouping: samples) { $0.sourceRevision.source.name }
        let days = bySource.mapValues { samples in
            samples.reduce(into: [Date: Double]()) { days, sample in
                days[calendar.startOfDay(for: sample.startDate), default: 0] += sample.quantity.doubleValue(for: .kilocalorie())
            }
        }
        guard let (source, values) = days.max(by: { ($0.value.count, $1.key) < ($1.value.count, $0.key) }), values.count >= 3 else {
            return nil
        }
        let average = values.values.reduce(0, +) / Double(values.count)
        return Eaten(kilocalories: Int((average / 10).rounded() * 10), source: source)
    }

    static func latestPulse(since date: Date) async -> Int? {
        let query = HKSampleQueryDescriptor(
            predicates: [.quantitySample(type: pulse, predicate: HKQuery.predicateForSamples(withStart: date, end: nil))],
            sortDescriptors: [SortDescriptor(\.startDate, order: .reverse)], limit: 1)
        let newest = try? await query.result(for: store).first
        return newest.map { Int($0.quantity.doubleValue(for: perMinute).rounded()) }
    }

    static func averagePulse(during entry: CardioEntry) async -> Int? {
        let start = entry.endedAt.addingTimeInterval(TimeInterval(-60 * entry.minutes))
        let result = await statistics(of: pulse, from: start, to: entry.endedAt, .discreteAverage)
        return result?.averageQuantity().map { Int($0.doubleValue(for: perMinute).rounded()) }
    }

    /// Values from the scale or other apps, without those from Encore. Oldest first.
    static func weights(since date: Date) async -> [BodyWeight] {
        let others = NSCompoundPredicate(notPredicateWithSubpredicate: HKQuery.predicateForObjects(from: .default()))
        let recent = HKQuery.predicateForSamples(withStart: date, end: nil)
        let query = HKSampleQueryDescriptor(
            predicates: [
                .quantitySample(
                    type: bodyMass, predicate: NSCompoundPredicate(andPredicateWithSubpredicates: [others, recent]))
            ],
            sortDescriptors: [SortDescriptor(\.startDate)])
        let samples = (try? await query.result(for: store)) ?? []
        return samples.map { sample in
            // Scales send many digits. One decimal is what the app shows.
            let grams = (sample.quantity.doubleValue(for: .gram()) / 100).rounded() * 100
            return BodyWeight(id: sample.uuid, weight: Weight(grams: Int(grams)), measuredAt: sample.startDate)
        }
    }

    private static func statistics(
        of type: HKQuantityType, from start: Date, to end: Date, _ options: HKStatisticsOptions
    ) async -> HKStatistics? {
        let period = HKQuery.predicateForSamples(withStart: start, end: end)
        let query = HKStatisticsQueryDescriptor(
            predicate: .quantitySample(type: type, predicate: period), options: options)
        return try? await query.result(for: store)
    }
}

extension CardioEntry {
    fileprivate var activity: HKWorkoutActivityType {
        switch kind {
        case .treadmill: (speed ?? 0) >= 7500 ? .running : .walking
        case .bike: .cycling
        case .crossTrainer: .elliptical
        case .stairs: .stairClimbing
        case .rowing: .rowing
        case .outdoorWalk: .walking
        case .outdoorRun: .running
        }
    }
}
