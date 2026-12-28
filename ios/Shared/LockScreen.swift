import AppIntents
import Foundation

/// Buttons on the Lock Screen. iOS runs them inside the app, which sets `perform` when it starts.
enum LockScreen {
    nonisolated enum Action: Sendable {
        case finishSet(slotID: UUID, number: Int, load: Int, reps: Int)
        case extendRest
        case endRest

        var name: String {
            switch self {
            case .finishSet(_, let number, _, _): "finish set \(number)"
            case .extendRest: "extend rest"
            case .endRest: "end rest"
            }
        }
    }

    static var perform: (@MainActor (Action) async -> Void)?
}

struct FinishSetIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Finish set"
    static let isDiscoverable = false

    @Parameter(title: "Exercise") var slotID: String
    @Parameter(title: "Set") var number: Int
    @Parameter(title: "Weight") var load: Int
    @Parameter(title: "Reps") var reps: Int

    init() {}

    init(_ set: WorkoutAttributes.NextSet) {
        slotID = set.slotID.uuidString
        (number, load, reps) = (set.number, set.load, set.reps)
    }

    @MainActor func perform() async throws -> some IntentResult {
        if let id = UUID(uuidString: slotID) {
            await LockScreen.perform?(.finishSet(slotID: id, number: number, load: load, reps: reps))
        }
        return .result()
    }
}

struct ExtendRestIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Rest longer"
    static let isDiscoverable = false

    @MainActor func perform() async throws -> some IntentResult {
        await LockScreen.perform?(.extendRest)
        return .result()
    }
}

struct EndRestIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "End rest"
    static let isDiscoverable = false

    @MainActor func perform() async throws -> some IntentResult {
        await LockScreen.perform?(.endRest)
        return .result()
    }
}
