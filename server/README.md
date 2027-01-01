# Crew server

Stores what a crew shares, see [docs/crew.md](../docs/crew.md). TypeScript on Node with Hono and Postgres.
How it gets online is in [infra](../infra/README.md).

## Work on it

Needs pnpm 12, which brings Node 26, and Docker for the database.

```sh
docker compose -f infra/compose.yaml up -d postgres    # in the main folder
cd server && pnpm install
DATABASE_URL=postgres://postgres:local@localhost/postgres pnpm dev
```

Node runs the sources directly while you work, without a build. For the simulator, add `CREW_SERVER = localhost:3000` to
`ios/Local.xcconfig`.

| Command      | What it does                                                                   |
| ------------ | ------------------------------------------------------------------------------ |
| `pnpm check` | Format, lint and types                                                         |
| `pnpm fix`   | Corrects format and simple findings                                            |
| `pnpm test`  | Tests against `TEST_DATABASE_URL`. **They delete everything in that database** |
| `pnpm build` | Bundles and minifies the server and its packages into `dist`, with tsdown      |

The image only contains Node, `dist` and `migrations`, no packages and no sources. Source maps are included, so errors in the log
still name the original line.

| File                                   | Content                                                                 |
| -------------------------------------- | ----------------------------------------------------------------------- |
| `src/app.ts`                           | Addresses, accounts, limits, errors                                     |
| `src/input.ts`                         | What the server accepts. There is no field for a single set, on purpose |
| `src/crews.ts`                         | All rules and queries                                                   |
| `src/invitation.ts`                    | The page behind a link to a crew, and the file that links it to the app |
| `src/notices.ts`                       | Who gets a notice, and when                                             |
| `src/push.ts`                          | The way to Apple                                                        |
| `src/config.ts`                        | Settings, checked at the start                                          |
| `src/migrate.ts`, `src/healthcheck.ts` | Small programs of their own, for the deployment and for Docker          |
| `migrations/`                          | Tables. A released file never changes, a new one gets the next number   |
