import { defineConfig } from "tsdown";

// Everything the server needs ends up in a few small files, so the image contains neither packages nor sources.
export default defineConfig({
  entry: ["src/main.ts", "src/migrate.ts", "src/healthcheck.ts"],
  platform: "node",
  target: "node26",
  deps: {
    alwaysBundle: [/.*/],
    onlyBundle: ["@hono/node-server", "hono", "postgres", "zod"],
    // Fails the build if something would still have to be installed.
    onlyImport: [],
  },
  hash: false,
  minify: true,
  // Errors in the log keep the line of the source.
  sourcemap: true,
});
