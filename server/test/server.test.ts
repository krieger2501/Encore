import assert from "node:assert/strict";
import { createHash, generateKeyPairSync, verify } from "node:crypto";
import { createServer, type ServerHttp2Stream } from "node:http2";
import type { AddressInfo } from "node:net";
import { after, before, beforeEach, test } from "node:test";
import { callerAddress, limitKey } from "../src/address.ts";
import { createApp } from "../src/app.ts";
import { newCode, readCode } from "../src/codes.ts";
import { readConfig } from "../src/config.ts";
import { tidyUp } from "../src/crews.ts";
import { connect, type Database, migrate } from "../src/database.ts";
import { Limit } from "../src/limits.ts";
import { Notices } from "../src/notices.ts";
import { type Address, createPush, type Delivery, type Notice } from "../src/push.ts";

const url = process.env.TEST_DATABASE_URL ?? "postgres://localhost/encore_test";
const all = { plates: true, weight: true, medals: true, days: true };
const week = "2026-12-28";
const month = "2026-12-01";

let sql: Database;
let app: ReturnType<typeof createApp>;

before(async () => {
  sql = connect(url);
  await sql`drop schema public cascade`;
  await sql`create schema public`;
  await migrate(sql);
  await migrate(sql);
});
after(() => sql.end());
beforeEach(async () => {
  await sql`truncate person, crew cascade`;
  app = createApp(sql, { address: () => "test" });
});

class Person {
  readonly #token: string;
  constructor(token: string) {
    this.#token = token;
  }

  static async create(): Promise<Person> {
    const answer = await app.request("/v1/people", { method: "POST" });
    assert.equal(answer.status, 201);
    return new Person(((await answer.json()) as { token: string }).token);
  }

  async call(method: string, path: string, body?: unknown) {
    const answer = await app.request(path, {
      method,
      headers: { authorization: `Bearer ${this.#token}`, "content-type": "application/json" },
      body: body === undefined ? undefined : JSON.stringify(body),
    });
    const text = await answer.text();
    return { status: answer.status, body: text ? JSON.parse(text) : undefined };
  }

  async crews() {
    return (await this.call("GET", `/v1/crews?monday=${week}&month=${month}`)).body.crews;
  }

  async start(name = "Test crew", shares = all) {
    const answer = await this.call("POST", "/v1/crews", { name, hasDuel: true, hasGoal: true, myName: "Alex", shares });
    assert.equal(answer.status, 201);
    return (await this.crews()).find((crew: any) => crew.id === answer.body.id);
  }

  join(code: string, myName: string, shares = all) {
    return this.call("POST", "/v1/memberships", { code, myName, shares });
  }

  train(plates: number, days: number, kilograms: number) {
    return this.call("PUT", "/v1/progress", {
      weeks: [{ monday: week, plates, days }],
      months: [{ first: month, kilograms }],
    });
  }
}

test("codes can be typed in any way", () => {
  assert.equal(readCode(" hantel 482 719"), "HANTEL-482719");
  assert.equal(readCode("HANTEL482719"), "HANTEL-482719");
  assert.equal(readCode("HANTEL-48271"), undefined);
  for (let round = 0; round < 50; round++) {
    const code = newCode();
    assert.equal(readCode(code), code);
  }
});

test("an invitation is a page that does not know the code", async () => {
  const page = await app.request("/join/hantel-482719", { headers: { "accept-language": "de-DE,de;q=0.9" } });
  const html = await page.text();
  assert.equal(page.status, 200);
  assert.match(html, /href="encore:\/\/join\/HANTEL-482719"/);
  assert.match(html, /Du bist eingeladen/);
  const style = /<style>([^]*)<\/style>/.exec(html)![1]!;
  const hash = createHash("sha256").update(style).digest("base64");
  assert.ok(page.headers.get("content-security-policy")?.includes(`'sha256-${hash}'`));
  const odd = await app.request(`/join/${encodeURIComponent("<b>HANTEL-482719")}`);
  assert.equal(odd.status, 404);
  assert.equal((await odd.text()).includes("<b>"), false);
});

test("iOS only hears about the app if there is one", async () => {
  const path = "/.well-known/apple-app-site-association";
  assert.equal((await app.request(path)).status, 404);
  const linked = createApp(sql, { address: () => "test", app: "ABCDE12345.com.example.encore" });
  const answer = await linked.request(path);
  assert.match(answer.headers.get("content-type") ?? "", /^application\/json/);
  assert.deepEqual(((await answer.json()) as any).applinks.details[0].appIDs, ["ABCDE12345.com.example.encore"]);
});

test("limits start again after their period", () => {
  const limit = new Limit(2, 10);
  assert.deepEqual(
    [limit.allows("a", 0), limit.allows("a", 1), limit.allows("a", 2), limit.allows("b", 2)],
    [true, true, false, true],
  );
  assert.equal(limit.allows("a", 10_000), true);
});

test("only the proxy may say where a call comes from", () => {
  assert.equal(callerAddress("::ffff:10.0.0.2", "1.1.1.1, 2.2.2.2", "10.0.0.2"), "2.2.2.2");
  assert.equal(callerAddress("10.0.0.2", undefined, "10.0.0.2"), "10.0.0.2");
  assert.equal(callerAddress("10.0.0.9", "2.2.2.2", "10.0.0.2"), "10.0.0.9");
  assert.equal(callerAddress("10.0.0.9", "2.2.2.2", ""), "10.0.0.9");
});

test("wrong settings are named, but not shown", () => {
  const secret = "not-an-address";
  assert.throws(
    () => readConfig({ DATABASE_URL: secret, TRUSTED_PROXY: "everybody" }),
    (error: Error) => /DATABASE_URL, TRUSTED_PROXY/.test(error.message) && !error.message.includes(secret),
  );
  assert.equal(readConfig({ DATABASE_URL: "postgres://user:word@database/encore" }).PORT, 3000);
});

test("nothing works without an account", async () => {
  assert.equal((await app.request("/v1/crews")).status, 401);
  assert.equal((await new Person("x".repeat(43)).call("GET", "/v1/crews")).status, 401);
  assert.equal((await app.request("/healthz")).status, 200);
  assert.equal((await app.request("/readyz")).status, 200);
});

test("a crew grows by its code", async () => {
  const [alex, sam] = [await Person.create(), await Person.create()];
  const crew = await alex.start();
  assert.equal(crew.members.length, 1);
  assert.equal(crew.members[0].isOwner, true);

  const typed = crew.code.text.toLowerCase().replace("-", " ");
  const preview = await sam.call("GET", `/v1/invitations/${encodeURIComponent(typed)}`);
  assert.deepEqual(preview.body, { name: "Test crew", hasDuel: true, hasGoal: true, members: ["Alex"] });
  assert.equal((await sam.crews()).length, 0);

  assert.equal((await sam.join(typed, "Sam")).status, 201);
  // Joining twice changes nothing.
  assert.equal((await sam.join(typed, "Sam again")).status, 201);
  const [seen] = await sam.crews();
  assert.deepEqual(
    seen.members.map((member: any) => member.name),
    ["Alex", "Sam"],
  );
  assert.equal(seen.members.find((member: any) => member.id !== seen.me).shares, null);
  assert.deepEqual(
    seen.events.map((event: any) => event.kind),
    ["joined"],
  );

  await alex.call("POST", `/v1/crews/${crew.id}/code`);
  assert.equal((await (await Person.create()).join(typed, "Late")).status, 404);
});

test("one person can be in several crews with different names and rules", async () => {
  const [alex, sam] = [await Person.create(), await Person.create()];
  await alex.start("Gym");
  const family = await sam.start("Family");
  await sam.call("PUT", `/v1/crews/${family.id}`, { name: "Family", hasDuel: false, hasGoal: false });
  await alex.join(family.code.text, "Al", { plates: false, weight: false, medals: false, days: true });
  await alex.train(9, 0b0001001, 12_000);
  await alex.call("POST", "/v1/events", { kind: "medal", key: "workouts-100", subject: "workouts", value: 100 });

  const mine = await alex.crews();
  assert.deepEqual(
    mine.map((crew: any) => crew.name),
    ["Gym", "Family"],
  );
  assert.equal(mine[0].members[0].plates, 9);
  assert.equal(mine[0].kilograms, 12_000);
  assert.deepEqual(
    mine[0].events.map((event: any) => event.value),
    [100],
  );

  const [theirs] = await sam.crews();
  const al = theirs.members.find((member: any) => member.name === "Al");
  assert.deepEqual([al.plates, al.days, theirs.kilograms], [null, 0b0001001, 0]);
  assert.deepEqual(
    theirs.events.map((event: any) => event.kind),
    ["joined"],
  );
  // The two memberships cannot be linked by anybody else.
  assert.equal(JSON.stringify(theirs).includes(mine[0].me), false);
});

test("what is no longer shared is gone, also from the past", async () => {
  const alex = await Person.create();
  const crew = await alex.start();
  await alex.train(5, 3, 1000);
  await alex.call("POST", "/v1/events", { kind: "goal", key: "goal-1", subject: "chest-press-machine" });
  await alex.call("PUT", `/v1/crews/${crew.id}/me`, {
    name: "Alex",
    shares: { plates: false, weight: false, medals: false, days: false },
  });
  const [seen] = await alex.crews();
  assert.deepEqual(
    [seen.members[0].plates, seen.members[0].days, seen.kilograms, seen.events.length],
    [null, null, 0, 0],
  );
  assert.equal((await sql`select count(*)::int from month`)[0]!.count, 0);
});

test("a crew only keeps what it has a use for", async () => {
  const alex = await Person.create();
  const crew = await alex.start();
  const seen = async () => {
    const [now] = await alex.crews();
    return [now.members[0].plates, now.members[0].days, now.kilograms];
  };
  const change = (hasDuel: boolean, hasGoal: boolean) =>
    alex.call("PUT", `/v1/crews/${crew.id}`, { name: "Test crew", hasDuel, hasGoal });
  await alex.train(5, 3, 1000);
  assert.deepEqual(await seen(), [5, null, 1000]);

  // Gone at once, and not stored again either.
  await change(false, false);
  assert.deepEqual(await seen(), [null, null, 0]);
  await alex.train(6, 3, 2000);
  assert.deepEqual(await seen(), [null, 3, 0]);

  await change(true, true);
  assert.deepEqual(await seen(), [null, null, 0]);
  await alex.train(6, 3, 2000);
  assert.deepEqual(await seen(), [6, null, 2000]);
});

test("a break is only known where plates or days are", async () => {
  const [alex, sam] = [await Person.create(), await Person.create()];
  const gym = await alex.start("Gym");
  const other = await sam.start("Other");
  await alex.join(other.code.text, "Al", { plates: false, weight: true, medals: true, days: false });
  await alex.call("PUT", "/v1/progress", { weeks: [{ monday: week, plates: 0, days: 0, away: true }], months: [] });
  const away = async () =>
    (await alex.crews()).map((crew: any) => crew.members.find((m: any) => m.id === crew.me).away);
  assert.deepEqual(await away(), [true, false]);
  await alex.call("PUT", `/v1/crews/${gym.id}/me`, {
    name: "Alex",
    shares: { plates: false, weight: false, medals: false, days: false },
  });
  assert.deepEqual(await away(), [false, false]);
});

test("strangers learn nothing about a crew", async () => {
  const [alex, stranger] = [await Person.create(), await Person.create()];
  const crew = await alex.start();
  const gym = crypto.randomUUID();
  for (const [method, path, body] of [
    ["PUT", `/v1/crews/${crew.id}`, { name: "Mine", hasDuel: true, hasGoal: true }],
    ["POST", `/v1/crews/${crew.id}/code`],
    ["PUT", `/v1/crews/${crew.id}/me`, { name: "Me", shares: all }],
    ["DELETE", `/v1/crews/${crew.id}/members/${crew.me}`],
    ["GET", `/v1/crews/${crew.id}/gyms/${gym}`],
    ["DELETE", `/v1/crews/${crew.id}/gyms/${gym}`],
    ["PUT", `/v1/crews/${crew.id}/events/${crypto.randomUUID()}/cheer`],
    ["PUT", "/v1/crews/not-an-id/me", { name: "Me", shares: all }],
  ] as const) {
    assert.equal((await stranger.call(method, path, body)).status, 404, `${method} ${path}`);
  }
  assert.deepEqual((await alex.crews())[0].members.length, 1);
});

test("only the owner changes the crew, and there always is one", async () => {
  const [alex, sam, kim] = [await Person.create(), await Person.create(), await Person.create()];
  const crew = await alex.start();
  await sam.join(crew.code.text, "Sam");
  await kim.join(crew.code.text, "Kim");
  const kimsID = (await kim.crews())[0].me;
  assert.equal(
    (await sam.call("PUT", `/v1/crews/${crew.id}`, { name: "Sams", hasDuel: true, hasGoal: true })).status,
    403,
  );
  assert.equal((await sam.call("DELETE", `/v1/crews/${crew.id}/members/${kimsID}`)).status, 403);
  assert.equal((await alex.call("DELETE", `/v1/crews/${crew.id}/members/${kimsID}`)).status, 204);
  assert.equal((await kim.crews()).length, 0);

  await alex.call("DELETE", `/v1/crews/${crew.id}/members/${crew.me}`);
  const [left] = await sam.crews();
  assert.deepEqual(
    left.members.map((member: any) => [member.name, member.isOwner]),
    [["Sam", true]],
  );

  assert.equal((await sam.call("DELETE", "/v1/me")).status, 204);
  assert.equal((await sam.call("GET", "/v1/crews")).status, 401);
  assert.equal((await sql`select count(*)::int from crew`)[0]!.count, 0);
});

test("cheering counts once and not for yourself", async () => {
  const [alex, sam] = [await Person.create(), await Person.create()];
  const crew = await alex.start();
  await sam.join(crew.code.text, "Sam");
  const medal = { kind: "medal", key: "tonnes-100", subject: "tonnes", value: 100 };
  await alex.call("POST", "/v1/events", medal);
  await alex.call("POST", "/v1/events", medal);
  const events = (await sam.crews())[0].events.filter((event: any) => event.kind === "medal");
  assert.equal(events.length, 1);
  const path = `/v1/crews/${crew.id}/events/${events[0].id}/cheer`;
  assert.equal((await alex.call("PUT", path)).status, 400);
  await sam.call("PUT", path);
  await sam.call("PUT", path);
  const find = async (person: Person) =>
    (await person.crews())[0].events.find((event: any) => event.id === events[0].id);
  assert.deepEqual(
    [(await find(alex)).cheers, (await find(alex)).cheered, (await find(sam)).cheered],
    [1, false, true],
  );
  await sam.call("DELETE", path);
  assert.equal((await find(alex)).cheers, 0);
});

/** A server whose notices end up in a list. */
function listen(answer: (to: Address) => Delivery = () => "sent") {
  const sent: { to: Address; notice: Notice }[] = [];
  const notices = new Notices(sql, async (to, notice) => {
    const delivery = answer(to);
    if (delivery === "sent") sent.push({ to, notice });
    return delivery;
  });
  app = createApp(sql, { address: () => "test", notices });
  return { sent, notices };
}

const noticesOf = (crew: any) => `/v1/crews/${crew.id}/notices`;
const device = (digit: string) => digit.repeat(64);
const devices = async () => (await sql`select token from device order by token`).map((row) => row.token[0]).join("");
const moment = () => new Promise((resolve) => setTimeout(resolve, 100));

test("a cheer reaches whoever wants to hear about it, once", async () => {
  const { sent } = listen();
  const [alex, sam] = [await Person.create(), await Person.create()];
  const crew = await alex.start();
  await sam.join(crew.code.text, "Sam");
  await alex.call("POST", "/v1/events", { kind: "medal", key: "tonnes-100", subject: "tonnes", value: 100 });
  const event = (await sam.crews())[0].events.find((one: any) => one.kind === "medal").id;
  const cheer = async (method = "PUT") => {
    await sam.call(method, `/v1/crews/${crew.id}/events/${event}/cheer`);
    await moment();
  };
  assert.equal((await alex.crews())[0].notices, false);
  await cheer();
  assert.equal(sent.length, 0);
  const path = `/v1/crews/${crew.id}/notices`;
  assert.equal((await alex.call("PUT", path, { device: "nonsense" })).status, 400);
  assert.equal((await alex.call("PUT", path, { device: device("a") })).status, 204);
  assert.equal((await alex.crews())[0].notices, true);
  assert.equal((await sam.crews())[0].notices, false);
  await cheer();
  await cheer("DELETE");
  await cheer();
  assert.deepEqual(sent, [
    {
      to: { token: device("a"), isSandbox: false },
      notice: { title: { key: "notice-cheer", args: ["Sam"] }, body: "Test crew", crew: crew.id, name: event },
    },
  ]);
});

test("the address of an iPhone stays only as long as a crew may use it", async () => {
  assert.equal((await (await Person.create()).start()).notices, null);
  listen();
  const [alex, sam] = [await Person.create(), await Person.create()];
  const [one, two] = [await alex.start("One"), await alex.start("Two")];
  await alex.call("PUT", noticesOf(one), { device: device("a") });
  await alex.call("PUT", noticesOf(two), { device: device("b") });
  assert.equal(await devices(), "ab");
  await alex.call("DELETE", noticesOf(one));
  assert.equal(await devices(), "ab");
  await alex.call("DELETE", `/v1/crews/${two.id}/members/${two.me}`);
  assert.equal(await devices(), "");
  // The same iPhone with a new account.
  await alex.call("PUT", noticesOf(one), { device: device("a") });
  const other = await sam.start("Other");
  await sam.call("PUT", noticesOf(other), { device: device("a") });
  await alex.call("DELETE", "/v1/me");
  assert.equal(await devices(), "a");
  assert.equal((await alex.call("PUT", noticesOf(other), { device: device("c") })).status, 401);
  for (const digit of "123456") await sam.call("PUT", noticesOf(other), { device: device(digit) });
  assert.equal(await devices(), "23456");
});

test("Sunday reminds once, and only of somebody close ahead", async () => {
  const { sent, notices } = listen();
  const people = [];
  for (let count = 0; count < 4; count++) people.push(await Person.create());
  const [alex, sam, kim, robin] = people as [Person, Person, Person, Person];
  const crew = await alex.start();
  await sam.join(crew.code.text, "Sam");
  await kim.join(crew.code.text, "Kim");
  await robin.join(crew.code.text, "Robin");
  await alex.train(9, 1, 0);
  await sam.train(10, 1, 0);
  await kim.train(12, 1, 0);
  await robin.train(5, 1, 0);
  for (const [index, person] of people.entries())
    await person.call("PUT", `/v1/crews/${crew.id}/notices`, { device: device(`${index}`) });
  await notices.remind(new Date("2027-01-02T09:30:00Z"));
  await notices.remind(new Date("2027-01-03T08:30:00Z"));
  await notices.remind(new Date("2027-01-03T11:00:00Z"));
  assert.equal(sent.length, 0);
  await notices.remind(new Date("2027-01-03T09:00:00Z"));
  await notices.remind(new Date("2027-01-03T09:10:00Z"));
  // Kim leads, and Robin is too far behind.
  const told = sent.map(({ to, notice }) => [to.token[0], notice.title.key, ...notice.title.args]).toSorted();
  assert.deepEqual(told, [
    ["0", "notice-one-plate", "Sam"],
    ["1", "notice-plates", "2", "Kim"],
  ]);
  assert.deepEqual(sent[0]!.notice.body, { key: "notice-last-day", args: ["Test crew"] });
  // A new week, and Sam is on a break.
  const next = [{ monday: "2027-01-04", plates: 3, days: 1 }];
  await alex.call("PUT", "/v1/progress", { weeks: next, months: [] });
  await sam.call("PUT", "/v1/progress", { weeks: [{ ...next[0], plates: 5, away: true }], months: [] });
  await notices.remind(new Date("2027-01-10T09:00:00Z"));
  assert.equal(sent.length, 2);
});

test("an app from Xcode is found on the other server of Apple, a dead address is dropped", async () => {
  const { sent, notices } = listen(({ token, isSandbox }) =>
    token[0] === "a" ? (isSandbox ? "sent" : "elsewhere") : token[0] === "b" ? "gone" : "elsewhere",
  );
  const [alex, sam] = [await Person.create(), await Person.create()];
  const crew = await alex.start();
  await sam.join(crew.code.text, "Sam");
  await alex.train(1, 1, 0);
  await sam.train(2, 1, 0);
  for (const digit of "abc") await alex.call("PUT", `/v1/crews/${crew.id}/notices`, { device: device(digit) });
  await notices.remind(new Date("2027-01-03T09:00:00Z"));
  assert.equal(await devices(), "a");
  assert.deepEqual([sent.length, sent[0]!.to.isSandbox], [1, true]);
  assert.equal((await sql`select is_sandbox from device`)[0]!.is_sandbox, true);
});

test("Apple gets a signed notice without any text in it", async () => {
  const { privateKey, publicKey } = generateKeyPairSync("ec", { namedCurve: "P-256" });
  const calls: { headers: any; body: any }[] = [];
  const apple = createServer();
  apple.on("stream", (stream: ServerHttp2Stream, headers) => {
    let text = "";
    stream.on("data", (part) => (text += part));
    stream.on("end", () => {
      calls.push({ headers, body: JSON.parse(text) });
      const reason = { b: "BadDeviceToken", c: "Unregistered", d: "TopicDisallowed" }[headers[":path"]!.at(-1)!];
      stream.respond({ ":status": reason === "Unregistered" ? 410 : reason ? 400 : 200 });
      stream.end(reason ? JSON.stringify({ reason }) : "");
    });
  });
  await new Promise<void>((resolve) => apple.listen(0, resolve));
  const origin = `http://localhost:${(apple.address() as AddressInfo).port}`;
  const push = createPush(privateKey, "KEY1234567", "ABCDE12345.com.example.encore", { live: origin, sandbox: origin });
  const notice = { title: { key: "notice-cheer", args: ["Sam"] }, body: "Test crew", crew: "1", name: "2" };
  const deliveries = [];
  for (const digit of "abcd") deliveries.push(await push({ token: device(digit), isSandbox: false }, notice));
  apple.close();
  assert.deepEqual(deliveries, ["sent", "elsewhere", "gone", "failed"]);
  const { headers, body } = calls[0]!;
  assert.deepEqual([headers["apns-topic"], headers["apns-collapse-id"]], ["com.example.encore", "2"]);
  const alert = { "title-loc-key": "notice-cheer", "title-loc-args": ["Sam"], body: "Test crew" };
  assert.deepEqual(body, { aps: { alert }, crew: "1" });
  const [head, claims, signature] = headers.authorization.slice("bearer ".length).split(".");
  assert.equal(JSON.parse(Buffer.from(claims, "base64url").toString()).iss, "ABCDE12345");
  const proof = { key: publicKey, dsaEncoding: "ieee-p1363" } as const;
  assert.ok(verify("sha256", Buffer.from(`${head}.${claims}`), proof, Buffer.from(signature, "base64url")));
});

test("notices need all their settings", () => {
  const { privateKey } = generateKeyPairSync("ec", { namedCurve: "P-256" });
  const key = Buffer.from(privateKey.export({ type: "pkcs8", format: "pem" })).toString("base64");
  const from = { DATABASE_URL: url, APNS_KEY: key, APNS_KEY_ID: "KEY1234567", APP_ID: "ABCDE12345.com.example.encore" };
  assert.equal(readConfig(from).APNS_KEY, key);
  assert.throws(() => readConfig({ ...from, APP_ID: "" }), /: APP_ID$/);
  assert.throws(() => readConfig({ ...from, APNS_KEY: "" }), /: APNS_KEY$/);
  assert.throws(() => readConfig({ ...from, APNS_KEY: "bm8=" }), /: APNS_KEY$/);
});

test("a gym is shared with its machines and nothing personal", async () => {
  const [alex, sam] = [await Person.create(), await Person.create()];
  const crew = await alex.start();
  await sam.join(crew.code.text, "Sam");
  const gym = crypto.randomUUID();
  const path = `/v1/crews/${crew.id}/gyms/${gym}`;
  const machine = { exerciseID: "leg-press", name: "Leg press", lightest: 20_000, heaviest: 200_000, step: 10_000 };
  const content = {
    name: "North",
    equipment: {
      bar: 20_000,
      ezBar: 10_000,
      plates: [20_000],
      lightestDumbbell: 2000,
      heaviestDumbbell: 40_000,
      dumbbellStep: 2000,
    },
    machines: [machine],
  };
  assert.equal((await alex.call("PUT", path, content)).status, 204);
  assert.equal((await alex.call("PUT", path, { ...content, machines: [{ ...machine, setup: "Seat 4" }] })).status, 400);
  const home = { ...content.equipment, dumbbellLoads: [4000, 7500], missing: ["ezBar"] };
  assert.equal((await alex.call("PUT", path, { ...content, equipment: { ...home, missing: ["bed"] } })).status, 400);
  assert.equal((await alex.call("PUT", path, { ...content, equipment: home })).status, 204);
  assert.equal((await alex.call("PUT", path, content)).status, 204);
  assert.deepEqual(
    (await sam.crews())[0].gyms.map((shared: any) => [shared.name, shared.machineCount]),
    [["North", 1]],
  );
  assert.deepEqual((await sam.call("GET", path)).body, content);
  assert.equal((await sam.call("PUT", path, content)).status, 403);
  assert.equal((await sam.call("DELETE", path)).status, 404);
  assert.equal((await alex.call("DELETE", path)).status, 204);
  assert.equal((await sam.crews())[0].gyms.length, 0);
});

const plan = (slots: unknown[]) => ({
  days: [
    { name: "Legs", isRest: false, weekdays: 0, slots },
    { name: "", isRest: true, weekdays: 0, slots: [] },
  ],
});

test("one plan per person, without anything personal", async () => {
  const [alex, sam, stranger] = [await Person.create(), await Person.create(), await Person.create()];
  const crew = await alex.start();
  await sam.join(crew.code.text, "Sam");
  const slot = { exerciseID: "leg-press", sets: 3, minReps: 8, maxReps: 12, pairsWithNext: false };
  const path = `/v1/crews/${crew.id}/plan`;
  const theirs = `/v1/crews/${crew.id}/plans/${crew.me}`;
  const news = async () => (await sam.crews())[0].events.filter((event: any) => event.kind === "plan");

  assert.equal((await alex.call("PUT", path, plan([slot]))).status, 204);
  assert.deepEqual((await sam.crews())[0].plans, [{ member: crew.me, trainings: 1 }]);
  assert.deepEqual((await sam.call("GET", theirs)).body, plan([slot]));
  const [first] = await news();

  // The same again is no news, a changed one is.
  await alex.call("PUT", path, plan([slot]));
  assert.deepEqual(
    (await news()).map((event: any) => event.id),
    [first.id],
  );
  await alex.call("PUT", path, plan([slot, slot]));
  assert.equal((await news()).length, 1);
  assert.notEqual((await news())[0].id, first.id);

  const odd = [
    { ...slot, load: 100 },
    { ...slot, exerciseID: "own-5e1f" },
    { ...slot, minReps: 13 },
    { ...slot, sets: 11 },
  ];
  for (const one of odd) assert.equal((await alex.call("PUT", path, plan([one]))).status, 400);
  assert.equal((await alex.call("PUT", path, plan([]))).status, 400);

  assert.equal((await stranger.call("GET", theirs)).status, 404);
  assert.equal((await stranger.call("PUT", path, plan([slot]))).status, 404);
  assert.equal((await sam.call("DELETE", path)).status, 404);
  assert.equal((await alex.call("DELETE", path)).status, 204);
  assert.deepEqual([(await sam.crews())[0].plans, await news()], [[], []]);
  assert.equal((await sam.call("GET", theirs)).status, 404);
});

test("odd input is refused", async () => {
  const alex = await Person.create();
  await alex.start();
  const bad = [
    { weeks: [{ monday: "2026-12-29", plates: 1, days: 1 }], months: [] },
    { weeks: [{ monday: week, plates: 13, days: 1 }], months: [] },
    { weeks: [], months: [{ first: "2026-12-02", kilograms: 1 }] },
    { weeks: [], months: [], sets: [{ load: 100, reps: 5 }] },
  ];
  for (const body of bad) assert.equal((await alex.call("PUT", "/v1/progress", body)).status, 400);
  const name = await alex.call("POST", "/v1/crews", {
    name: " \n\u200b ",
    hasDuel: true,
    hasGoal: true,
    myName: "A",
    shares: all,
  });
  assert.equal(name.status, 400);
  assert.equal(
    (await alex.call("POST", "/v1/events", { kind: "medal", key: "x", subject: "squat", value: 200 })).status,
    400,
  );
  assert.equal((await alex.call("POST", "/v1/crews", { name: "x".repeat(70_000) })).status, 413);
});

test("a crew has room for twelve, a person for ten crews", async () => {
  const alex = await Person.create();
  const crew = await alex.start();
  for (let count = 2; count <= 12; count++) {
    app = createApp(sql, { address: () => `home ${count}` });
    assert.equal((await (await Person.create()).join(crew.code.text, `P${count}`)).status, 201);
  }
  assert.equal((await (await Person.create()).join(crew.code.text, "P13")).status, 409);
  for (let count = 2; count <= 10; count++) await alex.start(`Crew ${count}`);
  const answer = await alex.call("POST", "/v1/crews", {
    name: "Crew 11",
    hasDuel: true,
    hasGoal: true,
    myName: "Alex",
    shares: all,
  });
  assert.equal(answer.status, 409);
});

test("guessing codes ends soon", async () => {
  const guesser = await Person.create();
  const results = [];
  for (let count = 0; count < 21; count++)
    results.push((await guesser.call("GET", "/v1/invitations/HANTEL-000000")).body.reason);
  assert.equal(results[19], "noCode");
  assert.equal(results[20], "tooManyTries");
});

test("tidying up keeps everybody who is in a crew", async () => {
  const [alex, lonely] = [await Person.create(), await Person.create()];
  await alex.start();
  await sql`update person set seen_on = current_date - 40`;
  await tidyUp(sql);
  assert.equal((await alex.crews()).length, 1);
  assert.equal((await lonely.call("GET", "/v1/crews")).status, 401);
});

test("a whole IPv6 network counts as one caller", () => {
  assert.equal(limitKey("203.0.113.7"), "203.0.113.7");
  assert.equal(limitKey("2001:db8:1:2:3:4:5:6"), limitKey("2001:0DB8:1:2::9"));
  assert.notEqual(limitKey("2001:db8:1:2::1"), limitKey("2001:db8:1:3::1"));
  assert.equal(limitKey("::1"), "0:0:0:0::/64");
});

test("whoever was removed cannot come back with the old code", async () => {
  const [alex, sam] = [await Person.create(), await Person.create()];
  const crew = await alex.start();
  await sam.join(crew.code.text, "Sam");
  const member = (await alex.crews())[0].members.find((one: any) => one.name === "Sam");
  assert.equal((await alex.call("DELETE", `/v1/crews/${crew.id}/members/${member.id}`)).status, 204);
  assert.equal((await sam.join(crew.code.text, "Sam")).status, 404);
  assert.equal((await alex.crews())[0].code, null);
  assert.equal((await alex.call("POST", `/v1/crews/${crew.id}/code`)).status, 204);
  assert.ok((await alex.crews())[0].code.text);
});

test("leaving by yourself keeps the code for the others", async () => {
  const [alex, sam] = [await Person.create(), await Person.create()];
  const crew = await alex.start();
  await sam.join(crew.code.text, "Sam");
  await sam.call("DELETE", `/v1/crews/${crew.id}/members/${(await sam.crews())[0].me}`);
  assert.equal((await alex.crews())[0].code.text, crew.code.text);
});

test("nobody can fill the database", async () => {
  const alex = await Person.create();
  const crew = await alex.start();
  for (let day = 1; day <= 8; day += 1) {
    const monday = new Date(Date.UTC(2026, 0, 5 + 7 * day)).toISOString().slice(0, 10);
    const first = `2025-0${day}-01`;
    await alex.call("PUT", "/v1/progress", {
      weeks: [{ monday, plates: 1, days: 1 }],
      months: [{ first, kilograms: 1 }],
    });
  }
  const [rows] =
    await sql`select (select count(*)::int from week) as weeks, (select count(*)::int from month) as months`;
  assert.deepEqual({ ...rows }, { weeks: 5, months: 3 });

  const equipment = {
    bar: 20000,
    ezBar: 10000,
    plates: [20000],
    lightestDumbbell: 2000,
    heaviestDumbbell: 50000,
    dumbbellStep: 2000,
  };
  const gyms = Array.from({ length: 21 }, () => crypto.randomUUID());
  const answers: number[] = [];
  for (const gym of gyms) {
    const body = { name: "Gym", equipment, machines: [] };
    answers.push((await alex.call("PUT", `/v1/crews/${crew.id}/gyms/${gym}`, body)).status);
  }
  assert.deepEqual([...new Set(answers.slice(0, 20)), answers[20]], [204, 409]);
  // One that is there already can still change.
  assert.equal(
    (await alex.call("PUT", `/v1/crews/${crew.id}/gyms/${gyms[0]}`, { name: "Other", equipment, machines: [] })).status,
    204,
  );
});

test("strangers are stopped before they reach the database", async () => {
  let last = 0;
  for (let call = 0; call < 601; call += 1) last = (await app.request("/v1/crews")).status;
  assert.equal(last, 429);
  assert.equal((await app.request("/healthz")).status, 200);
});
