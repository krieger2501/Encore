import { z } from "zod";
import { readKey } from "./push.ts";

const isKey = (text: string) => {
  try {
    return readKey(text).asymmetricKeyDetails?.namedCurve === "prime256v1";
  } catch {
    return false;
  }
};

const environment = z
  .object({
    DATABASE_URL: z.url({ protocol: /^postgres(ql)?$/ }),
    PORT: z.coerce.number().int().min(1).max(65535).default(3000),
    /** The only address whose X-Forwarded-For counts. Empty without a proxy. */
    TRUSTED_PROXY: z.union([z.ipv4(), z.literal("")]).default(""),
    /** Team and bundle identifier of the app, for links that open it right away. Empty without a paid Apple account. */
    APP_ID: z.union([z.string().regex(/^[A-Z0-9]{10}\.[A-Za-z0-9.-]+$/), z.literal("")]).default(""),
    /** The key for notices from Apple, the whole .p8 file as base64, and its name. Empty turns notices off. */
    APNS_KEY: z.union([z.literal(""), z.string().refine(isKey)]).default(""),
    APNS_KEY_ID: z.union([z.string().regex(/^[A-Z0-9]{10}$/), z.literal("")]).default(""),
  })
  .superRefine((all, context) => {
    // One without the others would look as if it worked.
    const needed = ["APNS_KEY", "APNS_KEY_ID", "APP_ID"] as const;
    if (!all.APNS_KEY && !all.APNS_KEY_ID) return;
    for (const name of needed) if (!all[name]) context.addIssue({ code: "custom", path: [name], message: "missing" });
  });

/** Stops with the names of what is missing or wrong, never with the values. */
export function readConfig(from: NodeJS.ProcessEnv = process.env) {
  const result = environment.safeParse(from);
  if (result.success) return result.data;
  const names = result.error.issues.map((issue) => issue.path.join("."));
  throw new Error(`Check these settings: ${names.join(", ")}`);
}
