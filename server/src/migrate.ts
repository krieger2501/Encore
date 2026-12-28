import { readConfig } from "./config.ts";
import { connect, migrate } from "./database.ts";

// The server does the same at its start. A deployment runs this first, so a failure never touches the running version.
const sql = connect(readConfig().DATABASE_URL);
try {
  await migrate(sql);
  console.log("The database is up to date");
} finally {
  await sql.end();
}
