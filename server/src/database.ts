import { readdir, readFile } from "node:fs/promises";
import postgres from "postgres";

export type Database = postgres.Sql;

export function connect(url: string): Database {
  return postgres(url, {
    max: 10,
    onnotice: () => {},
    // Dates stay text. A JavaScript date would add a time zone that nobody asked for.
    types: { date: { to: 1082, from: [1082], serialize: (x: string) => x, parse: (x: string) => x } },
  }) as unknown as Database;
}

/** Runs every file in `migrations` once, in order. A released file never changes. */
export async function migrate(sql: Database): Promise<void> {
  const folder = new URL("../migrations/", import.meta.url);
  const files = (await readdir(folder)).filter((name) => name.endsWith(".sql"));
  files.sort((a, b) => Number.parseInt(a) - Number.parseInt(b));
  await sql.begin(async (tx) => {
    // Two servers that start at the same time must not run the same file twice.
    await tx`select pg_advisory_xact_lock(4827)`;
    await tx`create table if not exists migration (name text primary key, run_at timestamptz not null default now())`;
    const done = new Set((await tx`select name from migration`).map((row) => row.name));
    for (const name of files) {
      if (done.has(name)) continue;
      await tx.unsafe(await readFile(new URL(name, folder), "utf8"));
      await tx`insert into migration (name) values (${name})`;
    }
  });
}
