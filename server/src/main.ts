import { serve } from "@hono/node-server";
import { getConnInfo } from "@hono/node-server/conninfo";
import { callerAddress } from "./address.ts";
import { createApp } from "./app.ts";
import { readConfig } from "./config.ts";
import { tidyUp } from "./crews.ts";
import { connect, migrate } from "./database.ts";
import { Notices } from "./notices.ts";
import { createPush, readKey } from "./push.ts";

const config = readConfig();
const sql = connect(config.DATABASE_URL);
await migrate(sql);

const notices = config.APNS_KEY
  ? new Notices(sql, createPush(readKey(config.APNS_KEY), config.APNS_KEY_ID, config.APP_ID))
  : undefined;
const app = createApp(sql, {
  address: (c) =>
    callerAddress(getConnInfo(c).remote.address ?? "", c.req.header("x-forwarded-for"), config.TRUSTED_PROXY),
  app: config.APP_ID,
  notices,
});
const server = serve({ fetch: app.fetch, port: config.PORT }, ({ port }) => {
  console.log(`Encore server listens on port ${port}`);
});

const day = 24 * 60 * 60 * 1000;
const cleaning = setInterval(() => tidyUp(sql).catch(() => console.error("Tidying up failed")), day);
const reminding = setInterval(() => notices?.remind().catch(() => console.error("Reminding failed")), 10 * 60 * 1000);

for (const signal of ["SIGTERM", "SIGINT"] as const) {
  process.on(signal, () => {
    clearInterval(cleaning);
    clearInterval(reminding);
    server.close(async () => {
      await sql.end();
      process.exit(0);
    });
  });
}
