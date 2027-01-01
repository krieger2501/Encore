import { serve } from "@hono/node-server";
import { getConnInfo } from "@hono/node-server/conninfo";
import { callerAddress } from "./address.ts";
import { createApp } from "./app.ts";
import { readConfig } from "./config.ts";
import { tidyUp } from "./crews.ts";
import { connect, migrate } from "./database.ts";

const config = readConfig();
const sql = connect(config.DATABASE_URL);
await migrate(sql);

const app = createApp(sql, {
  address: (c) =>
    callerAddress(getConnInfo(c).remote.address ?? "", c.req.header("x-forwarded-for"), config.TRUSTED_PROXY),
  app: config.APP_ID,
});
const server = serve({ fetch: app.fetch, port: config.PORT }, ({ port }) => {
  console.log(`Encore server listens on port ${port}`);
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
