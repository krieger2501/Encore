# Decisions

- **The app is called Encore.** It is what a crowd shouts when it wants one more. `TrainingCore` keeps its name because it describes what the package does.
- **Native Swift and SwiftUI, iOS 27 and later.** HealthKit, the Watch and the Lock Screen are central features.
- **GRDB on SQLite.** Years of history need explicit, tested schema changes.
- **All saved data goes through `TrainingStore`.** The app never touches SQL. Released migrations never change.
- **`TrainingCore` has no UI, database or Foundation dependency.** It runs on iPhone, Watch and Linux.
- **Loads are whole grams.** No rounding errors with 1.25 kg plates.
- **History belongs to a machine, not to an exercise.** 40 kg on two machines are not the same. Free weights are a machine without a gym.
- **Everything works offline.** The server only knows the crew, never sets, body data or locations.
- **Simple server.** TypeScript, Postgres and Docker Compose are enough for a few friends.
- **No analytics.**
- **Exercises are drawn from poses.** Joints in `Figures.json`, limbs calculated with fixed lengths. All 66 figures together are smaller than one photo, and they can move.
- **Two languages inside the app.** Texts go through `localized(_:)` or `Text`, so the language can change without a restart.
- **Backups are the whole database in one file.** An older backup is updated while it is read, a newer one is refused.
- **Apple Health is a mirror, not the storage.** Everything is saved in the app first. With the switch on, workouts, cardio, weight and waist are also written there, steps, pulse and values from the scale are read. Only `Health.swift` talks to it, and every call may fail without consequences. Body data never goes to the server.
- **The gym place is learned, not entered.** With detection on, the first workout in a gym saves its place, and opening the app looks once within 150 m. Nothing runs in the background.
- **Entitlements can be switched off** in `Local.xcconfig`, in case a free Apple ID may not use HealthKit.
- **A pair is a flag on the first exercise.** `pairsWithNext` survives sorting and deleting without numbers to keep in step. After a set the partner is next at once, the rest comes after the round. `WorkoutLog.turn(after:)` is the only place that knows the order.
- **An import never adds rest days or exercises silently.** What Encore adds to or leaves out of a plan is written on the screen before the final tap.
