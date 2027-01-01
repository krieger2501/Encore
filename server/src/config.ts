import { z } from "zod";

const environment = z.object({
  DATABASE_URL: z.url({ protocol: /^postgres(ql)?$/ }),
  PORT: z.coerce.number().int().min(1).max(65535).default(3000),
  /** The only address whose X-Forwarded-For counts. Empty without a proxy. */
  TRUSTED_PROXY: z.union([z.ipv4(), z.literal("")]).default(""),
  /** Team and bundle identifier of the app, for links that open it right away. Empty without a paid Apple account. */
  APP_ID: z.union([z.string().regex(/^[A-Z0-9]{10}\.[A-Za-z0-9.-]+$/), z.literal("")]).default(""),
});

/** Stops with the names of what is missing or wrong, never with the values. */
export function readConfig(from: NodeJS.ProcessEnv = process.env) {
  const result = environment.safeParse(from);
  if (result.success) return result.data;
  const names = result.error.issues.map((issue) => issue.path.join("."));
  throw new Error(`Check these settings: ${names.join(", ")}`);
}
