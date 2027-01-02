# Working on Encore

Encore is a personal project and all rights are reserved. Ideas and bug reports are welcome as an issue. Please ask there before
you write code, so nobody works for nothing.

## What is where

| Folder | Content |
| --- | --- |
| `ios` | iPhone app, Watch app, Lock Screen and widget, SwiftUI |
| `packages/TrainingCore` | Training rules, exercise catalog, import. No database, no interface |
| `packages/TrainingStore` | Database: gyms, machines, plan, workouts, backup |
| `packages/CrewKit` | Client for the crew server |
| `server` | Crew API, TypeScript and Postgres. [How to run it](server/README.md) |
| `infra` | Containers, deployment and backup of the server. [What to set up](infra/README.md) |
| `cli` | The commands behind `pnpm encore`, for people, coding agents and GitHub |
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

With a free Apple ID the app stops opening after 7 days until it is installed again. The data stays.

More lines for `Local.xcconfig`, if you need them:

| Line | What for |
| --- | --- |
| `CREW_SERVER = encore.example.com` | The Crew tab. It only appears with a server |
| `PAID_ACCOUNT = YES` | Links that open the app right away, and notices from a crew. Needs the paid Apple Developer Program, and [two settings on the server](infra/README.md#links-that-open-the-app) |
| `ENCORE_ENTITLEMENTS =` | If Xcode says that your team does not support HealthKit. Only Apple Health is missing then |

[`Config.xcconfig`](ios/Config.xcconfig) also says what to do if App Groups are the problem. The widget needs one.

## Run the tests

`pnpm encore` has a command for everything that is more than one line. GitHub uses the same ones. It only needs pnpm
(`brew install pnpm`), which brings the right Node and installs what is missing or has changed. Without a command it lists them
all, `pnpm encore ios` lists the ones for the app.

```sh
pnpm encore check               # design rules, translations, file formats
pnpm encore ios test Goal       # builds the app and runs GoalTests on a simulator, screenshots end up in .build/screens
pnpm encore ios watch           # a picture of every Watch screen
pnpm encore update              # raises pnpm, Node and images in workflows, Dependabot does the rest
pnpm encore ci test Goal Plan   # the same tests on GitHub instead, needs gh
pnpm encore ci test version     # everything, before a version
pnpm encore ci results          # waits for GitHub, shows what failed and fetches the screenshots
```

What already is one line stays the way it is. The packages need Swift 6.4 or newer, which is part of Xcode 27:

```sh
swift test --package-path packages/TrainingCore
swift test --package-path packages/TrainingStore
swift test --package-path packages/CrewKit
cd server && pnpm check && pnpm test       # needs Postgres, see server/README.md
pnpm check && pnpm test                    # the commands themselves
```

The UI tests are in German and use made-up data in memory, so they never touch your own workouts. GitHub runs them every night if
something changed. A push only compiles the app and runs the fast tests. For a change, run the classes of the screens it touches.
If up to three tests of a class fail, they get a second try, and the run warns about each one that only passed then.

Before a version, also try Apple Health on an iPhone, because the simulators on GitHub hardly ever answer: switch it on in the
settings, allow everything, finish a short workout, enter a weight, and look for both in Apple Health.

A pull request can be merged when `ready` and `title` are green. `ready` runs the tests of the packages and of the server if their files
changed. It does not wait for the app, so look at `build` and your UI tests yourself. Small npm updates from Dependabot merge
themselves, everything else waits for a person. GitHub starts no checks for the release pull request until someone selects **Approve
workflows to run**.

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

## Versions

Encore has one number, `0.x.y` until it is in the App Store. Only the app has it, the server is deployed by commit.

- **`x` goes up** when something new is in it, **`y`** when it only fixes something. `1.0.0` is the version for the App Store.
- Not every merge is a version. It is one when somebody should train with it.
- Until then, [release-please](https://github.com/googleapis/release-please) collects the changes in one open pull request, with the
  next number and the new part of the [changelog](CHANGELOG.md). Merging it is the release: the commit gets the tag `v0.x.y` and a
  GitHub release, marked as prerelease.

It reads the titles of the merged pull requests, so each needs a prefix. GitHub checks that.

| Title | What happens |
| --- | --- |
| `feat: Swap a machine that is taken` | `x` goes up, the line is under "New" |
| `fix: Keep the rest timer running in the background` | `y` goes up, the line is under "Fixed" |
| `perf: Open the history faster` | `y` goes up, the line is under "Faster" |
| `revert: Swap a machine that is taken` | `y` goes up, the line is under "Taken back" |
| `chore:`, `refactor:`, `test:`, `docs:`, `ci:`, `build:` | Nothing. For everything that people do not notice in the app, also on the server |

If a pull request brings more than one thing, or its line should read differently, put this into its description. It also works after
the merge, with the next push to `main`:

```
BEGIN_COMMIT_OVERRIDE
feat: Keep several plans and switch between them

fix: Count the first cardio session of a day
END_COMMIT_OVERRIDE
```

For a number of your own, such as `1.0.0`, add the line `Release-As: 1.0.0` at the end of such a block.

Before merging the release pull request, run `pnpm encore ci test version` on `main`, which takes about 40 minutes, and try Apple
Health as described under "Run the tests".

The version is in `ios/Config.xcconfig`, only release-please changes it. The build number in Xcode only matters for uploads to Apple.
It goes up by one with each and never starts again.

## Check an export

Reads an export from another app on your own machine and prints what the import would find. Nothing is stored or sent.

```sh
swift run --package-path packages/TrainingCore import-check ~/Downloads/Workouts.csv
```

`.gitignore` keeps CSV files out of the repository, tests use made-up ones.
