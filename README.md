# Encore

<img src="docs/mockups/today.png" width="200" alt="Today screen"> <img src="docs/mockups/set-stack.png" width="200" alt="Logging a set"> <img src="docs/mockups/summary.png" width="200" alt="Summary">

One more. An iPhone training tracker with machine-specific history across several gyms, plain progression rules and a crew of friends.

| Folder | Content | State |
| --- | --- | --- |
| `packages/TrainingCore` | Training rules, exercise catalog, import | In progress |
| `packages/TrainingStore` | Database: gyms, machines, plan, workouts, import, backup | In progress |
| `packages/CrewKit` | Client for the crew server | Works |
| `ios` | iPhone app, later Watch app and Lock Screen widget | Usable for training, see the [state per screen](docs/mockups/README.md) |
| `server` | Crew API, TypeScript and Postgres | Works |
| `infra` | Running the server: containers, deployment, backup | Rehearsed in CI, not online yet. [What to set up](infra/README.md) |
| `docs` | [Concept](docs/concept.md), [mockups](docs/mockups/README.md), [design guide](docs/design.md), [crew](docs/crew.md), [decisions](docs/decisions.md), [import](docs/import.md) | |

## Run the app

Needs Xcode 27 or newer.

1. Open `ios/Encore.xcodeproj` (not the repository folder or a package) and wait until the packages are loaded.
2. At the top, choose the scheme **Encore** and an iPhone simulator, then press Run.

If an iPhone is listed under "mismatched platform", another scheme is selected, usually `import-check`, which is a Mac tool.

On your own iPhone:

1. Create the file `ios/Local.xcconfig` with your team and an identifier of your own. Git ignores it, so it never gets in
   the way of updates:

   ```
   DEVELOPMENT_TEAM = ABCDE12345
   BUNDLE_ID = com.yourname.encore
   ```

2. A free Apple ID is enough. To find the team: choose it once under **Signing & Capabilities**, copy the value of
   `DEVELOPMENT_TEAM` from `git diff`, then discard that change.
3. Turn on Developer Mode on the iPhone under Settings, Privacy & Security.
4. Connect the iPhone, select it and press Run. The first time, trust the developer under Settings, General, VPN & Device Management.

If Xcode says that your team does not support HealthKit, add the line `ENCORE_ENTITLEMENTS =` to `Local.xcconfig`. Only the
connection to Apple Health is missing then.

With a free Apple ID the app stops opening after 7 days until it is installed again. The data stays.

## Run the tests

Needs Swift 6.4 or newer (included in Xcode 27).

```sh
cd packages/TrainingCore && swift test
cd packages/TrainingStore && swift test
cd packages/CrewKit && swift test
```

The app has UI tests in German. In Xcode, press Command-U, or run a single class: `SetupTests`, `TrainingTests`, `HistoryTests`, `CrewTests`
or `SystemTests`. GitHub runs them every night if something changed, and on demand: Actions, App, Run
workflow. A push only compiles the app and runs the fast tests of the packages. Screenshots are attached to each run.

## Check an export

Reads an export from another app on your own machine and prints what the import would find. Nothing is stored or sent.

```sh
swift run import-check ~/Downloads/Workouts.csv
```

Real exports are personal data. `.gitignore` keeps CSV files out of the repository, tests use made-up ones.

## License

All rights reserved. You are welcome to read the code, but there is no permission to copy, change or distribute it.

The typeface Archivo in `ios/Encore/Resources` belongs to the Archivo Project Authors. It comes under the SIL Open Font License,
see `Archivo-OFL.txt` next to it.
