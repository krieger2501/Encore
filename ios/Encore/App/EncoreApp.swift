import CrewKit
import SwiftUI
import TrainingCore
import TrainingStore

@main
struct EncoreApp: App {
    @UIApplicationDelegateAdaptor private var delegate: AppDelegate
    @State private var model = Result {
        let model = try AppModel(store: .forApp())
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-ready") { model.setUpForTests() }
        #endif
        return model
    }

    init() {
        HintDot.prepareTabBar()
        // UI tests do not wait for sheets to slide in.
        if ProcessInfo.processInfo.arguments.contains("-inMemory") { UIView.setAnimationsEnabled(false) }
    }

    var body: some Scene {
        WindowGroup {
            switch model {
            case .success(let model):
                #if DEBUG
                if ProcessInfo.processInfo.arguments.contains("-widgets") {
                    WidgetGallery().environment(model)
                } else {
                    RootView().environment(model)
                }
                #else
                RootView().environment(model)
                #endif
            case .failure:
                ContentUnavailableView(
                    "Your data could not be opened",
                    systemImage: "externaldrive.badge.exclamationmark",
                    description: Text("Nothing was deleted. Restart Encore and try again.")
                )
            }
        }
    }
}

extension TrainingStore {
    fileprivate static func forApp() throws -> TrainingStore {
        // UI tests start with an empty app every time.
        if ProcessInfo.processInfo.arguments.contains("-inMemory") {
            if let id = Bundle.main.bundleIdentifier { UserDefaults.standard.removePersistentDomain(forName: id) }
            return try .inMemory()
        }
        return try .open(at: .applicationSupportDirectory.appending(path: "Encore/encore.sqlite"))
    }
}

#if DEBUG
extension AppModel {
    /// What the setup guide saves for four times a week in a large gym. Saves UI tests half a minute each.
    fileprivate func setUpForTests() {
        var draft = SetupDraft()
        draft.train(4)
        var gym = Gym(name: localized("My gym"), equipment: draft.equipment)
        let arguments = ProcessInfo.processInfo.arguments
        // Every exercise would start with a question otherwise.
        let checkedAt = arguments.contains("-unchecked") ? nil : Date.now
        gym.checkedAt = checkedAt
        let machines = draft.machines(in: gym).map { machine in
            var machine = machine
            machine.checkedAt = checkedAt
            return machine
        }
        save { try $0.setUp(plan: draft.localizedTemplate, gym: gym, machines: machines) }
        currentGymID = gym.id
        if arguments.contains("-streak") { setUpStreakForTests(in: gym) }
        if let index = arguments.firstIndex(of: "-openPlan"), index + 1 < arguments.count {
            openPlan(at: URL(filePath: arguments[index + 1]))
        }
        if let index = arguments.firstIndex(of: "-aim"), index + 1 < arguments.count, let days = Int(arguments[index + 1]) {
            setUpAimForTests(days: days, isLosing: !arguments.contains("-aimStill"), in: gym)
        }
    }

    /// A made-up person with seven full weeks and one that a joker saved. The next workout makes this week full.
    private func setUpStreakForTests(in gym: Gym) {
        let calendar = Calendar.crew
        let monday = calendar.monday(of: .now)
        save { store in
            // The plan asked for less last week, and the smaller number counts. So the test works on every weekday.
            try store.save(PlanTarget(startedAt: monday.addingTimeInterval(-86_400), perWeek: 1))
            let days = try store.setup().days.map(\.day).filter { !$0.isRest }
            for week in (1...8).reversed() where week != 4 {
                for (day, weekday) in zip(days, [1, 2, 4, 5]) {
                    guard let date = calendar.date(byAdding: .day, value: weekday - 7 * week, to: monday)?.addingTimeInterval(43_200) else { continue }
                    try store.startWorkout(on: day, in: gym, at: date)
                    guard let log = try store.setup().activeWorkout, let exercise = log.exercises.first else { return }
                    try store.logSet(SetRecord(load: .kilograms(20), reps: 9), in: exercise.slot, at: date)
                    try store.finish(log.workout, at: date)
                }
            }
        }
    }

    /// A made-up person who has been trying to get leaner for some days.
    private func setUpAimForTests(days: Int, isLosing: Bool, in gym: Gym) {
        let perDay = isLosing ? 0.06 : 0
        func date(_ daysAgo: Int) -> Date { Date.now.addingTimeInterval(TimeInterval(-86_400 * daysAgo)) }
        save { store in
            for daysAgo in stride(from: days + 6, through: 0, by: -2) {
                let noise = daysAgo.isMultiple(of: 4) ? 0.3 : -0.3
                try store.save(BodyWeight(weight: .kilograms(81.4 + perDay * Double(daysAgo) + noise), measuredAt: date(daysAgo)))
            }
            try store.save(Waist(millimeters: 890, measuredAt: date(days + 1)))
            try store.save(Waist(millimeters: 865, measuredAt: date(1)))
            let start = date(days)
            try store.start(Aim(phase: .leaner, startedAt: start), at: start)
            let hasMany = ProcessInfo.processInfo.arguments.contains("-manyExercises")
            let trainingDays = try store.setup().days.map(\.day).filter { !$0.isRest }
            guard let day = trainingDays.first, let other = trainingDays.dropFirst().first else { return }
            // Long enough for the question how to start again. It needs an exercise with a history, so the first day is up.
            let isAway = ProcessInfo.processInfo.arguments.contains("-away")
            let latest = isAway ? 12 : 3
            for daysAgo in [days + 3, latest] {
                let isLast = daysAgo == latest
                let trained = isAway && isLast ? trainingDays[trainingDays.count - 1] : hasMany && !isLast ? other : day
                try store.startWorkout(on: trained, in: gym, at: date(daysAgo))
                guard let log = try store.setup().activeWorkout else { return }
                for exercise in log.exercises.prefix(hasMany ? 8 : 5) {
                    let load: Weight = exercise.slot.exercise?.movesBodyWeight == true ? .zero : .kilograms(20)
                    for reps in [10, 9] { try store.logSet(SetRecord(load: load, reps: reps), in: exercise.slot, at: date(daysAgo)) }
                }
                try store.finish(log.workout, at: date(daysAgo))
            }
        }
        (settings.showsProtein, settings.showsEnergy) = (true, true)
    }
}
#endif
