# Working on Encore

Encore is a personal project and all rights are reserved. Ideas and bug reports are welcome as an issue. Please ask there before
you write code, so nobody works for nothing.

## What is where

| Folder | Content |
| --- | --- |
| `ios` | iPhone app and Lock Screen widgets, SwiftUI |
| `packages/TrainingCore` | Training rules, exercise catalog, import. No database, no interface |
| `packages/TrainingStore` | Database: gyms, machines, plan, workouts, backup |
| `packages/CrewKit` | Client for the crew server |
| `server` | Crew API, TypeScript and Postgres. [How to run it](server/README.md) |
| `infra` | Containers, deployment and backup of the server. [What to set up](infra/README.md) |
| `docs` | [Concept](docs/concept.md), [mockups and state per screen](docs/mockups/README.md), [design guide](docs/design.md), [crew](docs/crew.md), [import](docs/import.md), [decisions](docs/decisions.md) |

## Run the app

Needs Xcode 27 or newer with the platforms iOS and watchOS (Xcode > Settings > Components). The app contains the Watch app, so it
does not build without watchOS.

1. Open `ios/Encore.xcodeproj` (not the repository folder or a package) and wait until the packages are loaded.
2. At the top, choose the scheme **Encore** and an iPhone simulator, then press Run.

If an iPhone is listed under "mismatched platform", another scheme is selected, usually `import-check`, which is a Mac tool.

### On your own iPhone

1. Create the file `ios/Local.xcconfig` with your team and an identifier of your own. Git ignores it, so it never gets in
   the way of updates:

   ```
   DEVELOPMENT_TEAM = ABCDE12345
   BUNDLE_ID = com.yourname.encore
   ```

2. A free Apple ID is enough. To find the team: choose it once under **Signing & Capabilities**, copy the value of
   `DEVELOPMENT_TEAM` from `git diff`, then discard that change.
3. Turn on Developer Mode on the iPhone under Settings, Privacy & Security.
4. Connect the iPhone, select it and press Run. The first time, trust the developer under Settings, General, VPN & Device
   Management.

If Xcode says that your team does not support HealthKit, add the line `ENCORE_ENTITLEMENTS =` to `Local.xcconfig`. Only the
connection to Apple Health is missing then. With a free Apple ID the app stops opening after 7 days until it is installed again.
The data stays.

The Crew tab only appears with a server. Add its address to the same file: `CREW_SERVER = encore.example.com`.

## Run the tests

Needs Swift 6.4 or newer (included in Xcode 27).

```sh
swift test --package-path packages/TrainingCore
swift test --package-path packages/TrainingStore
swift test --package-path packages/CrewKit
python3 scripts/check_design.py            # colors, spacing, translations
node scripts/format_strings.mjs            # String Catalogs the way Xcode writes them
cd server && pnpm check && pnpm test       # needs Postgres, see server/README.md
```

The app has UI tests in German. In Xcode, press Command-U, or run a single class: `SetupTests`, `TrainingTests`, `HistoryTests`,
`GoalTests`, `PlanTests`, `CrewTests` or `SystemTests`. GitHub runs them every night if something changed, and on demand: Actions, App, Run workflow. A push
only compiles the app and runs the fast tests. Screenshots are attached to each run.

### iPhone and Watch together

1. In Xcode, choose **Encore** and an iPhone simulator that has a Watch (Window > Devices and Simulators), add the launch arguments
   `-inMemory` and `-ready`, and press Run.
2. Choose the scheme **EncoreWatch** and the Watch of that iPhone, and press Run. The Watch shows the training of today.

With `-tour` the Watch app starts a workout and logs two sets on its own. `-example rest` shows one screen without an iPhone.

## Rules

[AGENTS.md](AGENTS.md) has them all, for people and coding agents alike. The most important ones:

- Mockups come first. Change the mockup, then the screen, then the state in `docs/mockups/README.md`.
- Training rules belong in `TrainingCore` and need a test.
- Code, comments and commits are in English. Every visible text also needs German.
- Never change a released database migration, add a new one.
- **No personal data.** The repository is public. No real exports, names or places, also not in tests or commit messages.

## Check an export

Reads an export from another app on your own machine and prints what the import would find. Nothing is stored or sent.

```sh
swift run --package-path packages/TrainingCore import-check ~/Downloads/Workouts.csv
```

`.gitignore` keeps CSV files out of the repository, tests use made-up ones.
