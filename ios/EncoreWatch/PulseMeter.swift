import HealthKit
import Observation
import TrainingCore

/// Measures the pulse during training. The running session also keeps the app on the screen and lets it tap the wrist.
///
/// The iPhone saves the workout in Apple Health, so nothing is saved here. Otherwise it would be there twice.
@Observable
final class PulseMeter: NSObject {
    private(set) var pulse: Int?
    /// Only known if it is in Apple Health and may be read. Without it there are no zones.
    private(set) var age: Int?

    @ObservationIgnored private let store = HKHealthStore()
    @ObservationIgnored private var session: HKWorkoutSession?
    @ObservationIgnored private var builder: HKLiveWorkoutBuilder?
    @ObservationIgnored private var isStarting = false

    func start() {
        guard session == nil, !isStarting, HKHealthStore.isHealthDataAvailable(), !isTest else { return }
        isStarting = true
        Task {
            defer { isStarting = false }
            // Without permission training goes on, only without a pulse.
            let read: Set<HKObjectType> = [HKQuantityType(.heartRate), HKCharacteristicType(.dateOfBirth)]
            try? await store.requestAuthorization(toShare: [HKObjectType.workoutType()], read: read)
            if let birthday = try? store.dateOfBirthComponents().date {
                age = Calendar.current.dateComponents([.year], from: birthday, to: .now).year
            }
            let configuration = HKWorkoutConfiguration()
            configuration.activityType = .traditionalStrengthTraining
            configuration.locationType = .indoor
            guard let session = try? HKWorkoutSession(healthStore: store, configuration: configuration) else { return }
            let builder = session.associatedWorkoutBuilder()
            builder.dataSource = HKLiveWorkoutDataSource(healthStore: store, workoutConfiguration: configuration)
            builder.delegate = self
            (self.session, self.builder) = (session, builder)
            session.startActivity(with: .now)
            try? await builder.beginCollection(at: .now)
        }
    }

    func stop() {
        session?.end()
        builder?.discardWorkout()
        (session, builder, pulse) = (nil, nil, nil)
    }

    private var isTest: Bool { ProcessInfo.processInfo.arguments.contains("-tour") }

    #if DEBUG
        func pretend(_ pulse: Int?, age: Int) {
            (self.pulse, self.age) = (pulse, age)
        }
    #endif
}

extension PulseMeter: HKLiveWorkoutBuilderDelegate {
    nonisolated func workoutBuilder(_ builder: HKLiveWorkoutBuilder, didCollectDataOf types: Set<HKSampleType>) {
        let type = HKQuantityType(.heartRate)
        guard types.contains(type), let newest = builder.statistics(for: type)?.mostRecentQuantity() else { return }
        let pulse = Int(newest.doubleValue(for: .count().unitDivided(by: .minute())).rounded())
        Task { @MainActor in self.pulse = pulse }
    }

    nonisolated func workoutBuilderDidCollectEvent(_ builder: HKLiveWorkoutBuilder) {}
}
