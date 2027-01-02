# Notes for coding agents

- The app is called Encore. Use that name in app texts, targets and identifiers.
- Code, comments, commits and docs are in English. App texts are localised, German first.
- Prefer small, readable types over clever ones. No new dependency without a clear reason.
- Training rules belong in `packages/TrainingCore` and need a test. The app only displays their result.
- `TrainingCore` must not import Foundation, SwiftUI or a database. The command line tool and tests may use Foundation.
- Loads are `Weight` (whole grams), never `Double`.
- Exercise IDs in `ExerciseCatalog` are stored in user data. Never rename or reuse one.
- Never commit a real export or any personal training or body data. Fixtures are made up.
- Saved data belongs in `packages/TrainingStore`. Never change a released migration, add a new one with a test.
- Every visible text needs a German translation in `Localizable.xcstrings`, exercise names in `Exercises.xcstrings`. Add texts with `pnpm encore text add "English" "Deutsch"`, and run `pnpm encore fix` after changing a catalog in any other way. It writes the files the way Xcode does, otherwise every build on a Mac changes them.
- Every exercise needs a figure in `Figures.json` and two sentences in `Technique.json`, in both languages.
- Strings outside of `Text` go through `localized(_:)`, never `String(localized:)`. The app language can differ from the iPhone.
- Pull request titles start with a prefix. `feat:` and `fix:` are only for what people notice in the app, and the rest of the title is their line in the changelog. Everything else is `chore:`, `refactor:`, `test:`, `docs:`, `ci:` or `build:`.
- Never edit `CHANGELOG.md` or the version by hand, and never merge a release pull request or tag without being asked. See "Versions" in `CONTRIBUTING.md`.
- `docs/concept.md` and `docs/mockups` say what to build. Change them first if the plan changes, and keep the state table in `docs/mockups/README.md` current.
- This repository is public. No names, places, numbers or files from real people, also not in tests, comments or commit messages.
- What a crew may know is listed in `docs/crew.md`. Never send anything else to the server, and nothing at all before the user is in a crew.
- App and server share a contract: `packages/CrewKit` and `server/src/input.ts` change together. `LiveServerTests` checks it.
- Views draw, models decide. What a screen has to do now belongs in an observable type like `SetSession`, not in a pile of `@State`.
- Drawing code and shapes run outside of the main actor. Mark such types `nonisolated`.
- **Read `docs/design.md` before touching anything visible.** It is binding. Colors, fonts, radii and heights only come from `ios/Encore/Style`,
  `ios/SharedStyle` and `ios/EncoreWatch/Style`.
- `infra/prod` follows the contract of the edge repository. Check it with `bin/edge check encore -f infra/prod/compose.yaml`. No open port, no Caddy of our own, no secrets.
- Before finishing: `pnpm check` and `pnpm test` in the main folder and in `server`, `swift test` in all packages, `pnpm encore check`, and the UI tests of the screens that changed, all in one run: `pnpm encore ci test Goal Plan`. Run `looks` only if a layout changed, and everything (`version`) only before a version. The Macs are few and slow.
- A test that passed only the second time is a warning in the run. Find out why before it becomes normal.
