# Crew server

Stores what a crew shares, see [docs/crew.md](../docs/crew.md). Node runs the TypeScript files directly, there is no build step.

## Run it

Needs Docker, and a reverse proxy with HTTPS in front of it.

```sh
cp .env.example .env    # set a password
docker compose up -d --build
curl http://localhost:3000/health
```

Tables are created and updated at the start. The only thing worth a backup is the database:
`docker compose exec database pg_dump -U encore encore`.

Behind Caddy, two lines are enough:

```
crew.example.org {
	reverse_proxy localhost:3000
}
```

To let the app use it, add this line to `ios/Local.xcconfig`. Without it, the app hides everything about crews.

```
CREW_SERVER = crew.example.org
```

## Work on it

Needs Node 26 and any Postgres. The tests delete everything in the database they get.

```sh
pnpm install
createdb encore_test
pnpm test
pnpm check
```

| File | Content |
| --- | --- |
| `src/app.ts` | Addresses, accounts, limits, errors |
| `src/input.ts` | What the server accepts. There is no field for a single set, on purpose |
| `src/crews.ts` | All rules and queries |
| `migrations/` | Tables. A released file never changes, a new one gets the next number |
