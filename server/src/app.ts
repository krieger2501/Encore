import { type Context, Hono } from "hono";
import { bodyLimit } from "hono/body-limit";
import { routePath } from "hono/route";
import { z } from "zod";
import { limitKey } from "./address.ts";
import { hashToken, newToken, readCode } from "./codes.ts";
import * as crews from "./crews.ts";
import type { Database } from "./database.ts";
import * as input from "./input.ts";
import { invitationPage, linkedApp, pagePolicy } from "./invitation.ts";
import { Limit } from "./limits.ts";
import type { Notices } from "./notices.ts";

type Env = { Variables: { person: string } };

export type Options = {
  /** Where the caller comes from. Behind a proxy this is in a header, and only then the header can be trusted. */
  address: (context: Context) => string;
  /** The app that opens invitations, as team and bundle identifier. Without it, iOS asks the page. */
  app?: string;
  /** Sends notices to iPhones. Without it, the app does not offer them. */
  notices?: Notices;
};

const id = (c: Context, name: string) => {
  const value = z.uuid().safeParse(c.req.param(name));
  if (!value.success) throw new crews.Refusal(404, "notFound");
  return value.data.toLowerCase();
};

export function createApp(sql: Database, options: Options) {
  const app = new Hono<Env>();
  const newPeople = new Limit(10, 3600);
  const codeTries = new Limit(20, 3600);
  const calls = new Limit(120, 60);
  /** Before anything reaches the database. Generous, because a whole gym can have one address. */
  const callers = new Limit(600, 60);
  const caller = (c: Context) => limitKey(options.address(c));

  app.use(bodyLimit({ maxSize: 64 * 1024, onError: (c) => c.json({ reason: "tooLarge" }, 413) }));

  app.use("/v1/*", async (c, next) => {
    // Answers are personal, so nobody on the way may keep them.
    c.header("Cache-Control", "no-store");
    if (!callers.allows(caller(c))) return c.json({ reason: "tooManyTries" }, 429);
    await next();
  });

  app.onError((error, c) => {
    if (error instanceof crews.Refusal) return c.json({ reason: error.reason }, error.status);
    if (error instanceof z.ZodError || error instanceof SyntaxError) return c.json({ reason: "badRequest" }, 400);
    // Only what went wrong, never what was sent.
    console.error(`${c.req.method} ${routePath(c)}: ${error.name} ${"code" in error ? error.code : ""}`);
    return c.json({ reason: "failed" }, 500);
  });
  app.notFound((c) => c.json({ reason: "notFound" }, 404));

  /** Is the server up? Open to everybody, for the deployment and a monitor. */
  app.get("/healthz", (c) => c.json({ ok: true }));
  /** Does it also reach its database? The proxy keeps this one inside. */
  app.get("/readyz", async (c) => {
    await sql`select 1`;
    return c.json({ ok: true });
  });

  app.get("/join/:code", (c) => {
    const { html, status } = invitationPage(c.req.param("code"), c.req.header("accept-language"));
    c.header("Content-Security-Policy", pagePolicy);
    c.header("Vary", "Accept-Language");
    return c.html(html, status);
  });
  app.get("/.well-known/apple-app-site-association", (c) =>
    options.app ? c.json(linkedApp(options.app)) : c.json({ reason: "notFound" }, 404),
  );

  /** An account is only a token. The app keeps it in the keychain, the server only knows its hash. */
  app.post("/v1/people", async (c) => {
    if (!newPeople.allows(caller(c))) return c.json({ reason: "tooManyTries" }, 429);
    const token = newToken();
    await sql`insert into person (token_hash) values (${hashToken(token)})`;
    return c.json({ token }, 201);
  });

  app.use("/v1/*", async (c, next) => {
    const token = /^Bearer (\S{20,100})$/.exec(c.req.header("authorization") ?? "")?.[1];
    if (!token) return c.json({ reason: "noAccount" }, 401);
    const [person] = await sql`
      update person set seen_on = current_date where token_hash = ${hashToken(token)} returning id`;
    if (!person) return c.json({ reason: "noAccount" }, 401);
    if (!calls.allows(person.id)) return c.json({ reason: "tooManyTries" }, 429);
    c.set("person", person.id);
    await next();
  });

  const code = (c: Context<Env>, text: string) => {
    if (!codeTries.allows(c.var.person) || !codeTries.allows(caller(c))) throw new crews.Refusal(403, "tooManyTries");
    const read = readCode(text);
    if (!read) throw new crews.Refusal(404, "noCode");
    return read;
  };

  app.delete("/v1/me", async (c) => {
    await crews.deletePerson(sql, c.var.person);
    return c.body(null, 204);
  });

  app.get("/v1/crews", async (c) => {
    const { monday, month } = z.object({ monday: z.iso.date(), month: z.iso.date() }).parse(c.req.query());
    return c.json(await crews.snapshot(sql, c.var.person, monday, month, !!options.notices));
  });
  app.post("/v1/crews", async (c) => {
    const crew = await crews.createCrew(sql, c.var.person, input.newCrew.parse(await c.req.json()));
    await crews.renewCode(sql, c.var.person, crew);
    return c.json({ id: crew }, 201);
  });
  app.put("/v1/crews/:crew", async (c) => {
    await crews.changeCrew(sql, c.var.person, id(c, "crew"), input.changedCrew.parse(await c.req.json()));
    return c.body(null, 204);
  });
  app.post("/v1/crews/:crew/code", async (c) => {
    await crews.renewCode(sql, c.var.person, id(c, "crew"));
    return c.body(null, 204);
  });

  app.get("/v1/invitations/:code", async (c) => c.json(await crews.previewCrew(sql, code(c, c.req.param("code")))));
  app.post("/v1/memberships", async (c) => {
    const wish = input.joining.parse(await c.req.json());
    return c.json({ id: await crews.joinCrew(sql, c.var.person, code(c, wish.code), wish.myName, wish.shares) }, 201);
  });
  app.put("/v1/crews/:crew/me", async (c) => {
    await crews.changeMe(sql, c.var.person, id(c, "crew"), input.changedMe.parse(await c.req.json()));
    return c.body(null, 204);
  });
  app.delete("/v1/crews/:crew/members/:member", async (c) => {
    await crews.removeMember(sql, c.var.person, id(c, "crew"), id(c, "member"));
    return c.body(null, 204);
  });

  app.put("/v1/crews/:crew/notices", async (c) => {
    if (!options.notices) throw new crews.Refusal(404, "noNotices");
    const { device } = input.allowedNotices.parse(await c.req.json());
    await crews.setNotices(sql, c.var.person, id(c, "crew"), device);
    return c.body(null, 204);
  });
  app.delete("/v1/crews/:crew/notices", async (c) => {
    await crews.setNotices(sql, c.var.person, id(c, "crew"), null);
    return c.body(null, 204);
  });

  app.put("/v1/progress", async (c) => {
    await crews.saveProgress(sql, c.var.person, input.progress.parse(await c.req.json()));
    return c.body(null, 204);
  });
  app.post("/v1/events", async (c) => {
    await crews.addEvent(sql, c.var.person, input.newEvent.parse(await c.req.json()));
    return c.body(null, 204);
  });
  app.put("/v1/crews/:crew/events/:event/cheer", async (c) => {
    await crews.setCheer(sql, c.var.person, id(c, "crew"), id(c, "event"), true);
    // Nobody waits for Apple.
    options.notices
      ?.cheer(c.var.person, id(c, "crew"), id(c, "event"))
      .catch(() => console.error("Telling about a cheer failed"));
    return c.body(null, 204);
  });
  app.delete("/v1/crews/:crew/events/:event/cheer", async (c) => {
    await crews.setCheer(sql, c.var.person, id(c, "crew"), id(c, "event"), false);
    return c.body(null, 204);
  });

  app.get("/v1/crews/:crew/gyms/:gym", async (c) =>
    c.json(await crews.readGym(sql, c.var.person, id(c, "crew"), id(c, "gym"))),
  );
  app.put("/v1/crews/:crew/gyms/:gym", async (c) => {
    const gym = input.sharedGym.parse(await c.req.json());
    await crews.shareGym(sql, c.var.person, id(c, "crew"), id(c, "gym"), gym);
    return c.body(null, 204);
  });
  app.delete("/v1/crews/:crew/gyms/:gym", async (c) => {
    await crews.unshareGym(sql, c.var.person, id(c, "crew"), id(c, "gym"));
    return c.body(null, 204);
  });

  app.get("/v1/crews/:crew/plans/:member", async (c) =>
    c.json(await crews.readPlan(sql, c.var.person, id(c, "crew"), id(c, "member"))),
  );
  app.put("/v1/crews/:crew/plan", async (c) => {
    await crews.sharePlan(sql, c.var.person, id(c, "crew"), input.sharedPlan.parse(await c.req.json()));
    return c.body(null, 204);
  });
  app.delete("/v1/crews/:crew/plan", async (c) => {
    await crews.unsharePlan(sql, c.var.person, id(c, "crew"));
    return c.body(null, 204);
  });

  return app;
}
