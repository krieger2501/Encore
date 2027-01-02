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
- **The server is bundled.** tsdown puts it and its packages into a few minified files, so the image has nothing to install and nothing unused in it. Source maps keep errors readable. While developing, Node runs the TypeScript files directly.
- **The server lives behind the shared edge.** One Caddy serves all projects of the machine, Encore follows its contract and opens no port. A forwarded address only counts if it comes from the edge.
- **Deployments are rehearsed in CI.** `infra/test.sh` runs the real scripts, including a broken version, a backup and a restore. Going online stays one click by hand.
- **The app calculates, the server adds up.** Plates and tonnes leave the iPhone as finished sums, so sets never have to. Whoever cheats only cheats friends.
- **No accounts to manage.** A random token in the iCloud keychain is the account. It appears with the first crew and is deleted with the last one.
- **Without `CREW_SERVER` there is no crew in the app.** Everybody can build Encore without running a server.
- **`CrewService` has two versions:** the client for the server and one in memory for UI tests. The client is also tested against the real server, see `server.yml`.
- **One command for every tool.** `pnpm encore` runs the same steps on a Mac and on GitHub. It is TypeScript that Node runs as it is, with commander for the commands and execa for other programs. Workflows only say when, where and with which cache. What runs on the server stays in Bash, so the machine needs no Node.
- **pnpm brings Node.** `devEngines` names the version and the lockfile pins it, so a Mac, GitHub and coding agents run the same one without nvm or Corepack. Only the image of the server takes Node from its base image.
- **Dependabot, not Renovate.** It groups updates and waits with new versions just as well, and needs no other company with write access to code and workflows. What it does not see is raised by hand: pnpm (`packageManager`), Node (`devEngines`), and the images in workflows and `infra/test.sh`.
- **Actions are pinned to a commit**, with the version as a comment. A tag can be moved to other code, a commit cannot. Dependabot updates both.
- **No analytics.**
- **Exercises are drawn from poses.** Joints in `Figures.json`, limbs calculated with fixed lengths. All 139 figures together are smaller than one photo, and they can move.
- **Two languages inside the app.** Texts go through `localized(_:)` or `Text`, so the language can change without a restart.
- **Backups are the whole database in one file.** An older backup is updated while it is read, a newer one is refused.
- **Apple Health is a mirror, not the storage.** Everything is saved in the app first. With the switch on, workouts, cardio, weight and waist are also written there, steps, pulse and values from the scale are read. Only `Health.swift` talks to it, and every call may fail without consequences. Body data never goes to the server.
- **The gym place is learned, not entered.** With detection on, the first workout in a gym saves its place, and opening the app looks once within 150 m. Nothing runs in the background.
- **Entitlements can be switched off** in `Local.xcconfig`, in case a free Apple ID may not use HealthKit.
- **A pair is a flag on the first exercise.** `pairsWithNext` survives sorting and deleting without numbers to keep in step. After a set the partner is next at once, the rest comes after the round. `WorkoutLog.turn(after:)` is the only place that knows the order.
- **An import never adds rest days or exercises silently.** What Encore adds to or leaves out of a plan is written on the screen before the final tap.
- **The rest is calculated, not stored.** It starts with the last set, its length follows from the exercise. Only what the user changed (`RestChange`) is kept, so a killed app and the Lock Screen always agree. `AppModel.rest(in:)` is the only place that knows.
- **The Lock Screen card carries everything its button needs** (`WorkoutAttributes.NextSet`). The button runs inside the app, also if iOS starts the app just for it. The set number protects against a second tap.
- **When the rest ends, iOS draws the card again by itself**, because that moment is its stale date. Then the next set shows. No push, no background task.
- **The effort of a set is one of three answers and belongs to the exercise of a workout.** It is only asked before a large step.
- **The test at the beginning is not stored.** It is the first set ever with the load that Encore suggested, so `FirstTest` can calculate its result again at any time, also on the Lock Screen. `FirstTest.settled` leaves it out of comparisons.
- **A goal for the body is called `Aim` in code**, because `Goal` already is a load to reach. Every aim is a row with start and end, so the history knows on which days holding counted as a win.
- **Energy comes from the slope of the weight** (7700 kcal per kilogram) with twice its standard error as the range, but at least 150 kcal. More exact numbers would only pretend.
- **Food is only read from one app at a time**, the one with the most days, because two apps would count the same meal twice.
- **The rhythm is played through, not stored.** `Rhythm` goes through the latest workouts and ends where the plan is today, so a deleted or corrected workout needs no repair. The only thing a workout remembers is `keepsDue`: it was done instead of the day that was up, and that day still comes.
- **Fixed weekdays are bits on the plan day.** As long as no day has one, the days follow each other. There is no second setting that could disagree.
- **Time off is a row with a start and an end** (`TimeOff`). Goals, streaks and the crew subtract its days instead of being paused one by one.
- **Weeks in a row are played through, not stored** (`WeekStreak`), like the rhythm. Only the number of workouts a plan asks for is kept
  with its date (`PlanTarget`), because a week is measured by the plan of its time and plans leave no history.
- **The widget reads a small file, not the database** (`HomeState`). The app writes the next two weeks in advance into the folder of an App
  Group, texts included, so the widget needs no package and no clock of its own. A free Apple account is enough for
  that. Without the group everything else works.
- **Weights nobody has seen are a guess** (`checkedAt` on machines and gyms). They come from the setup with common values, and `EquipmentCheck` asks at the first set.
- **The Watch is a second screen, not a second app.** The iPhone sends one `WatchState` with everything to show, the Watch sends back what was tapped (`WatchAction`) and gets the new state as the answer. No data lives there, so nothing has to be merged. Each tap says which set it means, so one that arrives twice counts once.
- **The Watch measures the pulse in a workout session but does not save it.** The iPhone writes the workout into Apple Health as before, otherwise it would be there twice.
- **Pulse zones come from an average for the age** (208 minus 0.7 per year, limits at 64 and 77 percent). People differ by ten beats, so the zone is a word and a bar, never advice.
- **Everything is stored in grams, the unit is only for reading.** A gym and a machine remember what is printed on them, and `WeightUnit.exact` takes back the gram that adding up pounds loses. The history converts, a set on a pound machine is still shown as it is written there.
- **A stack is a range with a step, or a list.** `StackPattern` turns a few typed numbers into the whole stack, `Machine.use(stack:)` only keeps the list if the steps differ. If the history has weights the machine cannot have, `EquipmentCheck` asks once whether other plates are right.
- **Seconds live where repetitions live.** `isTimed` on the exercise says how to read them. So sets, goals, the Lock Screen, the Watch and the import needed no second path, and nothing timed counts as moved weight.
- **Own exercises are a table, the catalog is code.** `ExerciseCatalog.definition(id:)` finds both, so nothing else has to know the difference. They borrow a figure and never reach the server.
- **A free workout is a workout without a plan day.** It does not move the plan forward.
- **The set screen has one state.** `SetSession.phase` says what the user has to do: answer a question, warm up, lift, hold, correct, or go on.
  The views only draw it, so two things can never be asked at once.
- **Settings are an object of their own** (`AppSettings`), and what the history says is an extension (`AppModel+Progress`). `AppModel`
  keeps the database, the running workout and what is up today. Sessions are read once per change and remembered until the next one.
- **A shared plan is a small JSON file** (`SharedPlan`), checked line by line when it is opened, because it comes from somebody else. It holds
  exercises, sets and rests, never loads, notes, gyms or a name.
- **How to do an exercise is written, not filmed.** Two sentences per exercise in `Technique.json`, in both languages. The design check
  fails if one is missing.
- **Siri starts the app instead of a copy of it.** The shortcut runs inside the app like the buttons on the Lock Screen, so it needs no
  shared storage and no paid team.
