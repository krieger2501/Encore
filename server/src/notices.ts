import type { Database } from "./database.ts";
import { Limit } from "./limits.ts";
import type { Notice, Push } from "./push.ts";

/** Crews live in one time zone so far. In others the reminder comes a bit earlier or later. */
const zone = "Europe/Berlin";
const reminderHours = [10, 11];
/** More than this is not close any more. */
const closeBy = 3;
const mostDevices = 5;

/** Turning it on also says where to. Sending the same again only refreshes the address. */
export async function allowNotices(sql: Database, person: string, member: string, token: string) {
  await sql.begin(async (tx) => {
    await tx`update member set wants_notices = true where id = ${member}`;
    await tx`
      insert into device (token, person_id) values (${token}, ${person})
      on conflict (token) do update set person_id = excluded.person_id, added_at = now()`;
    await tx`
      delete from device where person_id = ${person} and token not in (
        select token from device where person_id = ${person} order by added_at desc limit ${mostDevices})`;
  });
}

export async function stopNotices(sql: Database, member: string) {
  await sql.begin(async (tx) => {
    await tx`update member set wants_notices = false where id = ${member}`;
    await forgetDevices(tx as unknown as Database);
  });
}

/** Without a crew that may use them, addresses have no reason to be here. */
export async function forgetDevices(sql: Database) {
  await sql`
    delete from device where not exists (select 1 from member where person_id = device.person_id and wants_notices)`;
}

/** Decides who hears what. Rare on purpose: a cheer, and one reminder on Sunday. */
export class Notices {
  readonly #sql: Database;
  readonly #push: Push;
  /** Cheering again and again is still one cheer. */
  readonly #cheers = new Limit(1, 24 * 3600);

  constructor(sql: Database, push: Push) {
    this.#sql = sql;
    this.#push = push;
  }

  /** Tells somebody that `person` cheers for them. */
  async cheer(person: string, crew: string, event: string) {
    const sql = this.#sql;
    const [found] = await sql`
      select owner.person_id, me.id as me, me.name as name, crew.name as crew
      from event join member owner on owner.id = event.member_id join crew on crew.id = event.crew_id
        join member me on me.crew_id = crew.id and me.person_id = ${person}
      where event.id = ${event} and crew.id = ${crew} and owner.wants_notices`;
    if (!found || !this.#cheers.allows(`${event} ${found.me}`)) return;
    await this.#send(found.person_id, {
      title: { key: "notice-cheer", args: [found.name] },
      body: found.crew,
      crew,
      name: event,
    });
  }

  /** On the last day of the week, for whoever has somebody close ahead. Called every few minutes. */
  async remind(now = new Date()) {
    const today = localDay(now);
    if (today.weekday !== "Sun" || !reminderHours.includes(today.hour)) return;
    const monday = new Date(Date.parse(today.date) - 6 * 86_400_000).toISOString().slice(0, 10);
    const sql = this.#sql;
    const close = await sql`
      select distinct on (me.person_id) me.person_id, crew.id, crew.name as crew, other.name, theirs.plates - mine.plates as missing
      from member me
        join crew on crew.id = me.crew_id and crew.has_duel
        join week mine on mine.member_id = me.id and mine.monday = ${monday} and not mine.away
        join member other on other.crew_id = crew.id and other.id <> me.id
        join week theirs on theirs.member_id = other.id and theirs.monday = ${monday} and not theirs.away
      where me.wants_notices and theirs.plates - mine.plates between 1 and ${closeBy}
      order by me.person_id, missing, me.joined_at, other.joined_at`;
    for (const { person_id, id, crew, name, missing } of close) {
      // Noted first. A reminder that gets lost is better than two.
      const [isNew] = await sql`
        update person set reminded_week = ${monday}
        where id = ${person_id} and reminded_week is distinct from ${monday} returning id`;
      if (!isNew) continue;
      await this.#send(person_id, {
        title:
          missing === 1
            ? { key: "notice-one-plate", args: [name] }
            : { key: "notice-plates", args: [`${missing}`, name] },
        body: { key: "notice-last-day", args: [crew] },
        crew: id,
        name: "duel",
      });
    }
  }

  async #send(person: string, notice: Notice) {
    const sql = this.#sql;
    const devices = await sql`select token, is_sandbox from device where person_id = ${person}`;
    for (const { token, is_sandbox } of devices) {
      try {
        let isSandbox: boolean = is_sandbox;
        let delivery = await this.#push({ token, isSandbox }, notice);
        if (delivery === "elsewhere") {
          isSandbox = !isSandbox;
          delivery = await this.#push({ token, isSandbox }, notice);
          if (delivery === "sent") await sql`update device set is_sandbox = ${isSandbox} where token = ${token}`;
        }
        if (delivery === "gone" || delivery === "elsewhere") await sql`delete from device where token = ${token}`;
      } catch (error) {
        // Only what went wrong, never for whom.
        console.error(`A notice did not reach Apple: ${error instanceof Error ? error.message : ""}`);
      }
    }
  }
}

function localDay(now: Date) {
  const format = new Intl.DateTimeFormat("en-CA", {
    timeZone: zone,
    weekday: "short",
    year: "numeric",
    month: "2-digit",
    day: "2-digit",
    hour: "2-digit",
    hourCycle: "h23",
  });
  const part = Object.fromEntries(format.formatToParts(now).map(({ type, value }) => [type, value]));
  return {
    weekday: part.weekday!.slice(0, 3),
    date: `${part.year}-${part.month}-${part.day}`,
    hour: Number(part.hour),
  };
}
