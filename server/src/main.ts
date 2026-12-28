import { serve } from "@hono/node-server";
import { getConnInfo } from "@hono/node-server/conninfo";
import { createApp } from "./app.ts";
import { tidyUp } from "./crews.ts";
import { connect, migrate } from "./database.ts";

const url = process.env.DATABASE_URL;
if (!url) throw new Error("DATABASE_URL is missing");
const isBehindProxy = process.env.BEHIND_PROXY === "true";

const sql = connect(url);
await migrate(sql);

const app = createApp(sql, {
  // The proxy adds the address it saw at the end. Everything before that could be made up.
  address: (c) =>
    (isBehindProxy ? c.req.header("x-forwarded-for")?.split(",").at(-1)?.trim() : undefined) ??
    getConnInfo(c).remote.address ??
    "",
});
const server = serve({ fetch: app.fetch, port: Number(process.env.PORT ?? 3000) }, ({ port }) => {
  console.log(`Encore crew server listens on port ${port}`);
});

const day = 24 * 60 * 60 * 1000;
const cleaning = setInterval(() => tidyUp(sql).catch(() => console.error("Tidying up failed")), day);

for (const signal of ["SIGTERM", "SIGINT"] as const) {
  process.on(signal, () => {
    clearInterval(cleaning);
    server.close(async () => {
      await sql.end();
      process.exit(0);
    });
  });
}
