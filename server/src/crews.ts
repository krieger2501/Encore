import type { z } from "zod";
import { newCode } from "./codes.ts";
import type { Database } from "./database.ts";
import type * as input from "./input.ts";
import { allowNotices, forgetDevices, stopNotices } from "./notices.ts";

/** A small group of people who know each other, not a network. */
export const mostMembers = 12;
export const mostCrews = 10;
/** Per person and crew. Enough for everybody, and nobody can fill the disk. */
const mostGyms = 20;
const mostEvents = 100;
const codeDays = 7;
const eventDays = 30;

export class Refusal extends Error {
  readonly status: 400 | 403 | 404 | 409;
  readonly reason: string;

  constructor(status: 400 | 403 | 404 | 409, reason: string) {
    super(reason);
    this.status = status;
    this.reason = reason;
  }
}

type Member = {
  id: string;
  crew_id: string;
  is_owner: boolean;
  shares_plates: boolean;
  shares_days: boolean;
  shares_weight: boolean;
  shares_medals: boolean;
};

/** The membership of a person. Whoever is not in the crew learns nothing, not even that it exists. */
async function membership(sql: Database, person: string, crew: string): Promise<Member> {
  const [member] = await sql<Member[]>`select * from member where crew_id = ${crew} and person_id = ${person}`;
  if (!member) throw new Refusal(404, "noCrew");
  return member;
}

async function ownership(sql: Database, person: string, crew: string): Promise<Member> {
  const member = await membership(sql, person, crew);
  if (!member.is_owner) throw new Refusal(403, "onlyOwner");
  return member;
}

// Crews

export async function createCrew(sql: Database, person: string, wish: z.infer<typeof input.newCrew>): Promise<string> {
  return sql.begin(async (tx) => {
    await checkRoomForCrew(tx as unknown as Database, person);
    const [crew] = await tx`
      insert into crew (name, has_duel, has_goal) values (${wish.name}, ${wish.hasDuel}, ${wish.hasGoal}) returning id`;
    await addMember(tx as unknown as Database, crew!.id, person, wish.myName, wish.shares, true);
    return crew!.id as string;
  });
}

export async function changeCrew(sql: Database, person: string, crew: string, wish: z.infer<typeof input.changedCrew>) {
  await sql.begin(async (tx) => {
    await ownership(tx as unknown as Database, person, crew);
    await tx`
      update crew set name = ${wish.name}, has_duel = ${wish.hasDuel}, has_goal = ${wish.hasGoal} where id = ${crew}`;
    // The app only offers the switches that matter in this crew, so nothing else may stay. The next numbers bring it back.
    const members = tx`select id from member where crew_id = ${crew}`;
    if (wish.hasDuel) await tx`update week set days = null where member_id in (${members})`;
    else await tx`update week set plates = null where member_id in (${members})`;
    if (!wish.hasGoal) await tx`delete from month where member_id in (${members})`;
  });
}

/** A new code makes the old one useless. */
export async function renewCode(sql: Database, person: string, crew: string) {
  await membership(sql, person, crew);
  await sql`
    update crew set code = ${newCode()}, code_expires_at = now() + ${`${codeDays} days`}::interval where id = ${crew}`;
}

// Joining and leaving

type Invitation = { id: string; name: string; has_duel: boolean; has_goal: boolean };

async function invitation(sql: Database, code: string): Promise<Invitation> {
  const [crew] = await sql<Invitation[]>`
    select id, name, has_duel, has_goal from crew where code = ${code} and code_expires_at > now()`;
  if (!crew) throw new Refusal(404, "noCode");
  return crew;
}

export async function previewCrew(sql: Database, code: string) {
  const crew = await invitation(sql, code);
  const members = await sql`select name from member where crew_id = ${crew.id} order by joined_at`;
  return { name: crew.name, hasDuel: crew.has_duel, hasGoal: crew.has_goal, members: members.map((row) => row.name) };
}

export async function joinCrew(sql: Database, person: string, code: string, name: string, shares: input.Shares) {
  return sql.begin(async (tx) => {
    const crew = await invitation(tx as unknown as Database, code);
    // Two people joining at once must not both take the last place.
    await tx`select 1 from crew where id = ${crew.id} for update`;
    const [known] = await tx`select id from member where crew_id = ${crew.id} and person_id = ${person}`;
    if (known) return crew.id;
    await checkRoomForCrew(tx as unknown as Database, person);
    const [{ count }] = (await tx`select count(*)::int from member where crew_id = ${crew.id}`) as unknown as [
      { count: number },
    ];
    if (count >= mostMembers) throw new Refusal(409, "crewFull");
    await addMember(tx as unknown as Database, crew.id, person, name, shares, false);
    return crew.id;
  });
}

async function checkRoomForCrew(sql: Database, person: string) {
  const [row] = await sql`select count(*)::int from member where person_id = ${person}`;
  if (row!.count >= mostCrews) throw new Refusal(409, "tooManyCrews");
}

async function addMember(
  sql: Database,
  crew: string,
  person: string,
  name: string,
  shares: input.Shares,
  isOwner: boolean,
) {
  const [member] = await sql`
    insert into member (crew_id, person_id, name, is_owner, shares_plates, shares_weight, shares_medals, shares_days)
    values (${crew}, ${person}, ${name}, ${isOwner}, ${shares.plates}, ${shares.weight}, ${shares.medals}, ${shares.days})
    returning id`;
  if (!isOwner) {
    await sql`insert into event (crew_id, member_id, kind, key) values (${crew}, ${member!.id}, 'joined', 'joined')`;
  }
}

/** Leaving, or being removed by the owner. Everything of this person goes with them. */
export async function removeMember(sql: Database, person: string, crew: string, member: string) {
  await sql.begin(async (tx) => {
    const me = await membership(tx as unknown as Database, person, crew);
    if (me.id !== member && !me.is_owner) throw new Refusal(403, "onlyOwner");
    const [gone] = await tx`delete from member where id = ${member} and crew_id = ${crew} returning id`;
    if (!gone) throw new Refusal(404, "noMember");
    // Whoever was removed still knows the code, so it must not open the door again.
    if (me.id !== member) await tx`update crew set code = null, code_expires_at = null where id = ${crew}`;
    await forgetDevices(tx as unknown as Database);
    await settleOwners(tx as unknown as Database);
  });
}

/** Deletes the person and everything that belongs to them, in every crew. */
export async function deletePerson(sql: Database, person: string) {
  await sql.begin(async (tx) => {
    await tx`delete from person where id = ${person}`;
    await settleOwners(tx as unknown as Database);
  });
}

/** Without an owner the longest member takes over. An empty crew disappears. */
async function settleOwners(sql: Database) {
  await sql`delete from crew where not exists (select 1 from member where crew_id = crew.id)`;
  await sql`
    update member set is_owner = true where id in (
      select distinct on (crew_id) id from member m
      where not exists (select 1 from member o where o.crew_id = m.crew_id and o.is_owner)
      order by crew_id, joined_at, id)`;
}

// What people share

/** Takes back what is no longer shared, also from the past. */
export async function changeMe(sql: Database, person: string, crew: string, wish: z.infer<typeof input.changedMe>) {
  await sql.begin(async (tx) => {
    const me = await membership(tx as unknown as Database, person, crew);
    const { shares } = wish;
    await tx`
      update member set name = ${wish.name}, shares_plates = ${shares.plates}, shares_weight = ${shares.weight},
        shares_medals = ${shares.medals}, shares_days = ${shares.days}
      where id = ${me.id}`;
    if (!shares.plates) await tx`update week set plates = null where member_id = ${me.id}`;
    if (!shares.days) await tx`update week set days = null where member_id = ${me.id}`;
    if (!shares.plates && !shares.days) await tx`update week set away = false where member_id = ${me.id}`;
    if (!shares.weight) await tx`delete from month where member_id = ${me.id}`;
    if (!shares.medals) await tx`delete from event where member_id = ${me.id} and kind in ('medal', 'goal')`;
  });
}

/** Saves the numbers in every crew, each time only what this crew may see and has a use for. */
export async function saveProgress(sql: Database, person: string, wish: z.infer<typeof input.progress>) {
  await sql.begin(async (tx) => {
    for (const week of wish.weeks) {
      await tx`
        insert into week (member_id, monday, plates, days, away)
        select member.id, ${week.monday}, case when shares_plates and has_duel then ${week.plates}::smallint end,
          case when shares_days and not has_duel then ${week.days}::smallint end,
          ${week.away} and case when has_duel then shares_plates else shares_days end
        from member join crew on crew.id = crew_id where person_id = ${person}
        on conflict (member_id, monday) do update set plates = excluded.plates, days = excluded.days, away = excluded.away`;
    }
    for (const month of wish.months) {
      await tx`
        insert into month (member_id, first, kilograms)
        select member.id, ${month.first}, ${month.kilograms}
        from member join crew on crew.id = crew_id where person_id = ${person} and shares_weight and has_goal
        on conflict (member_id, first) do update set kilograms = excluded.kilograms`;
    }
    // The app shows two weeks and two months. Older numbers are nobody's business.
    await tx`
      delete from week using (
        select w.member_id, w.monday, row_number() over (partition by w.member_id order by w.monday desc) as place
        from week w join member m on m.id = w.member_id where m.person_id = ${person}) old
      where week.member_id = old.member_id and week.monday = old.monday and place > 5`;
    await tx`
      delete from month using (
        select k.member_id, k.first, row_number() over (partition by k.member_id order by k.first desc) as place
        from month k join member m on m.id = k.member_id where m.person_id = ${person}) old
      where month.member_id = old.member_id and month.first = old.first and place > 3`;
  });
}

export async function addEvent(sql: Database, person: string, event: z.infer<typeof input.newEvent>) {
  await sql`
    insert into event (crew_id, member_id, kind, key, subject, value)
    select crew_id, id, ${event.kind}, ${event.key}, ${event.subject}, ${"value" in event ? event.value : null}
    from member where person_id = ${person} and shares_medals
    on conflict (member_id, key) do nothing`;
  await sql`
    delete from event where id in (
      select id from (
        select e.id, row_number() over (partition by e.member_id order by e.created_at desc, e.id) as place
        from event e join member m on m.id = e.member_id where m.person_id = ${person}) mine
      where place > ${mostEvents})`;
}

export async function setCheer(sql: Database, person: string, crew: string, event: string, isOn: boolean) {
  const me = await membership(sql, person, crew);
  const [found] = await sql`select member_id from event where id = ${event} and crew_id = ${crew}`;
  if (!found) throw new Refusal(404, "noEvent");
  if (found.member_id === me.id) throw new Refusal(400, "ownEvent");
  if (isOn) await sql`insert into cheer (event_id, member_id) values (${event}, ${me.id}) on conflict do nothing`;
  else await sql`delete from cheer where event_id = ${event} and member_id = ${me.id}`;
}

/** `null` turns notices off. */
export async function setNotices(sql: Database, person: string, crew: string, device: string | null) {
  const me = await membership(sql, person, crew);
  if (device) await allowNotices(sql, person, me.id, device);
  else await stopNotices(sql, me.id);
}

// Gyms

export async function shareGym(
  sql: Database,
  person: string,
  crew: string,
  gym: string,
  wish: z.infer<typeof input.sharedGym>,
) {
  await sql.begin(async (tx) => {
    const me = await membership(tx as unknown as Database, person, crew);
    const [known] = await tx`select member_id from gym where crew_id = ${crew} and id = ${gym}`;
    if (known && known.member_id !== me.id) throw new Refusal(403, "notYourGym");
    const [mine] = await tx`select count(*)::int from gym where member_id = ${me.id}`;
    if (!known && mine!.count >= mostGyms) throw new Refusal(409, "tooManyGyms");
    const { name, ...content } = wish;
    await tx`
      insert into gym (id, crew_id, member_id, name, content, machine_count)
      values (${gym}, ${crew}, ${me.id}, ${name}, ${tx.json(content)}, ${wish.machines.length})
      on conflict (crew_id, id) do update
        set name = excluded.name, content = excluded.content, machine_count = excluded.machine_count, updated_at = now()`;
    await tx`
      insert into event (crew_id, member_id, kind, key, subject) values (${crew}, ${me.id}, 'gym', ${`gym-${gym}`}, ${gym})
      on conflict do nothing`;
  });
}

export async function readGym(sql: Database, person: string, crew: string, gym: string) {
  await membership(sql, person, crew);
  const [found] = await sql`select name, content from gym where crew_id = ${crew} and id = ${gym}`;
  if (!found) throw new Refusal(404, "noGym");
  return { name: found.name, ...found.content };
}

export async function unshareGym(sql: Database, person: string, crew: string, gym: string) {
  const me = await membership(sql, person, crew);
  const [gone] = await sql`
    delete from gym where crew_id = ${crew} and id = ${gym} and (member_id = ${me.id} or ${me.is_owner}) returning id`;
  if (!gone) throw new Refusal(404, "noGym");
  await sql`delete from event where crew_id = ${crew} and kind = 'gym' and subject = ${gym}`;
}

// Plans

/** One plan per person and crew. Sending the same one again is no news. */
export async function sharePlan(sql: Database, person: string, crew: string, wish: z.infer<typeof input.sharedPlan>) {
  await sql.begin(async (tx) => {
    const me = await membership(tx as unknown as Database, person, crew);
    const trainings = wish.days.filter((day) => day.slots.length > 0).length;
    const [changed] = await tx`
      insert into plan (member_id, content, trainings) values (${me.id}, ${tx.json(wish)}, ${trainings})
      on conflict (member_id) do update
        set content = excluded.content, trainings = excluded.trainings, updated_at = now()
        where plan.content <> excluded.content
      returning member_id`;
    if (!changed) return;
    await tx`delete from event where member_id = ${me.id} and kind = 'plan'`;
    await tx`insert into event (crew_id, member_id, kind, key) values (${crew}, ${me.id}, 'plan', 'plan')`;
  });
}

export async function readPlan(sql: Database, person: string, crew: string, member: string) {
  await membership(sql, person, crew);
  const [found] = await sql`
    select content from plan join member on member.id = member_id where member_id = ${member} and crew_id = ${crew}`;
  if (!found) throw new Refusal(404, "noPlan");
  return found.content;
}

export async function unsharePlan(sql: Database, person: string, crew: string) {
  await sql.begin(async (tx) => {
    const me = await membership(tx as unknown as Database, person, crew);
    const [gone] = await tx`delete from plan where member_id = ${me.id} returning member_id`;
    if (!gone) throw new Refusal(404, "noPlan");
    await tx`delete from event where member_id = ${me.id} and kind = 'plan'`;
  });
}

// Reading

/** Everything the app shows about all crews of a person, in one answer. */
export async function snapshot(sql: Database, person: string, monday: string, first: string, hasNotices = false) {
  const [crews, members, weeks, months, events, gyms, plans] = await Promise.all([
    sql`
      select crew.*, member.id as me, member.wants_notices from crew join member on member.crew_id = crew.id
      where member.person_id = ${person} order by member.joined_at`,
    sql`
      select m.* from member m join member me on me.crew_id = m.crew_id
      where me.person_id = ${person} order by m.joined_at`,
    sql`
      select week.* from week join member m on m.id = week.member_id join member me on me.crew_id = m.crew_id
      where me.person_id = ${person} and monday in (${monday}, ${monday}::date - 7)`,
    sql`
      select m.crew_id, month.first, sum(kilograms)::int as kilograms
      from month join member m on m.id = month.member_id join member me on me.crew_id = m.crew_id
      where me.person_id = ${person} and first in (${first}, (${first}::date - interval '1 month')::date)
      group by m.crew_id, month.first`,
    sql`
      select * from (
        select e.*, me.id as me, row_number() over (partition by e.crew_id order by e.created_at desc) as place,
          (select count(*)::int from cheer where event_id = e.id) as cheers,
          exists (select 1 from cheer where event_id = e.id and member_id = me.id) as cheered
        from event e join member me on me.crew_id = e.crew_id
        where me.person_id = ${person} and e.created_at > now() - ${`${eventDays} days`}::interval) latest
      where place <= 20 order by created_at desc`,
    sql`
      select gym.id, gym.crew_id, gym.member_id, gym.name, gym.machine_count from gym join member me on me.crew_id = gym.crew_id
      where me.person_id = ${person} order by gym.name`,
    sql`
      select m.crew_id, plan.member_id, plan.trainings from plan join member m on m.id = plan.member_id
      join member me on me.crew_id = m.crew_id where me.person_id = ${person} order by m.joined_at`,
  ]);
  const at = (member: string, isLast: boolean) =>
    weeks.find((week) => week.member_id === member && (week.monday === monday) !== isLast);
  const moved = (crew: string, isLast: boolean) =>
    months.find((month) => month.crew_id === crew && (month.first === first) !== isLast)?.kilograms ?? 0;

  return {
    crews: crews.map((crew) => ({
      id: crew.id,
      name: crew.name,
      hasDuel: crew.has_duel,
      hasGoal: crew.has_goal,
      me: crew.me,
      // Nothing to offer without a key from Apple.
      notices: hasNotices ? crew.wants_notices : null,
      code: crew.code_expires_at > new Date() ? { text: crew.code, expiresAt: crew.code_expires_at } : null,
      members: members
        .filter((member) => member.crew_id === crew.id)
        .map((member) => ({
          id: member.id,
          name: member.name,
          isOwner: member.is_owner,
          plates: at(member.id, false)?.plates ?? null,
          platesLastWeek: at(member.id, true)?.plates ?? null,
          days: at(member.id, false)?.days ?? null,
          away: at(member.id, false)?.away ?? false,
          // Only you can see what you share.
          shares:
            member.id === crew.me
              ? {
                  plates: member.shares_plates,
                  weight: member.shares_weight,
                  medals: member.shares_medals,
                  days: member.shares_days,
                }
              : null,
        })),
      kilograms: moved(crew.id, false),
      kilogramsLastMonth: moved(crew.id, true),
      events: events
        .filter((event) => event.crew_id === crew.id)
        .map((event) => ({
          id: event.id,
          member: event.member_id,
          kind: event.kind,
          subject: event.subject,
          value: event.value,
          at: event.created_at,
          cheers: event.cheers,
          cheered: event.cheered,
        })),
      gyms: gyms
        .filter((gym) => gym.crew_id === crew.id)
        .map((gym) => ({ id: gym.id, member: gym.member_id, name: gym.name, machineCount: gym.machine_count })),
      plans: plans
        .filter((plan) => plan.crew_id === crew.id)
        .map((plan) => ({ member: plan.member_id, trainings: plan.trainings })),
    })),
  };
}

/** Old news and people without a crew who never came back. Runs once a day. */
export async function tidyUp(sql: Database) {
  await sql`delete from event where created_at < now() - interval '90 days'`;
  await sql`delete from week where monday not between current_date - 60 and current_date + 14`;
  await sql`delete from month where first not between current_date - 100 and current_date + 45`;
  await sql`
    delete from person where seen_on < current_date - 365
      or (seen_on < current_date - 30 and not exists (select 1 from member where person_id = person.id))`;
  await settleOwners(sql);
}
