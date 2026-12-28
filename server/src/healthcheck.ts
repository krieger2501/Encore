// Docker asks this every few seconds: is the server up, and does it reach its database?
const port = process.env.PORT ?? "3000";
const answer = await fetch(`http://127.0.0.1:${port}/readyz`, { signal: AbortSignal.timeout(3000) }).catch(
  () => undefined,
);
process.exit(answer?.ok ? 0 : 1);
