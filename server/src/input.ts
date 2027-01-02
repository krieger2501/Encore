import { z } from "zod";

/** Names are shown to others, so no line breaks and no invisible characters. */
const name = (most: number) =>
  z
    .string()
    .transform((text) =>
      text
        .replace(/[\p{C}\p{Zl}\p{Zp}]/gu, "")
        .replace(/\s+/g, " ")
        .trim(),
    )
    .pipe(z.string().min(1).max(most));

const date = z.iso.date();
const monday = date.refine((text) => new Date(`${text}T00:00:00Z`).getUTCDay() === 1, "not a Monday");
const first = date.refine((text) => text.endsWith("-01"), "not the first of a month");

const shares = z.strictObject({ plates: z.boolean(), weight: z.boolean(), medals: z.boolean(), days: z.boolean() });
export type Shares = z.infer<typeof shares>;

export const newCrew = z.strictObject({
  name: name(30),
  hasDuel: z.boolean(),
  hasGoal: z.boolean(),
  myName: name(20),
  shares,
});

export const changedCrew = z.strictObject({ name: name(30), hasDuel: z.boolean(), hasGoal: z.boolean() });

export const joining = z.strictObject({ code: z.string().max(40), myName: name(20), shares });

export const changedMe = z.strictObject({ name: name(20), shares });

/** The address of an iPhone at Apple. */
export const allowedNotices = z.strictObject({ device: z.string().regex(/^[0-9a-f]{64,200}$/) });

/** Counts and sums. There is no field for a single set, on purpose. */
export const progress = z.strictObject({
  weeks: z
    .array(
      z.strictObject({
        monday,
        plates: z.int().min(0).max(12),
        days: z.int().min(0).max(127),
        away: z.boolean().default(false),
      }),
    )
    .max(3),
  months: z.array(z.strictObject({ first, kilograms: z.int().min(0).max(5_000_000) })).max(3),
});

/** `subject` is an identifier from the catalog, never free text. */
export const newEvent = z.discriminatedUnion("kind", [
  z.strictObject({
    kind: z.literal("medal"),
    key: z.string().max(60),
    subject: z.enum(["workouts", "weeksInARow", "tonnes"]),
    value: z.int().min(1).max(100_000),
  }),
  z.strictObject({
    kind: z.literal("goal"),
    key: z.string().max(60),
    subject: z.string().regex(/^[a-z0-9-]{1,60}$/),
  }),
]);

/** Exercises from the catalog only. What somebody added has a name of their own and stays on the iPhone. */
const planSlot = z
  .strictObject({
    exerciseID: z.string().regex(/^(?!own-)[a-z0-9-]{1,60}$/),
    sets: z.int().min(1).max(10),
    minReps: z.int().min(1),
    maxReps: z.int().max(600),
    pairsWithNext: z.boolean(),
  })
  .refine((slot) => slot.minReps <= slot.maxReps);

export const sharedPlan = z.strictObject({
  days: z
    .array(
      z.strictObject({
        /** A rest day has none. */
        name: z.union([z.literal(""), name(60)]),
        isRest: z.boolean(),
        weekdays: z.int().min(0).max(127),
        slots: z.array(planSlot).max(30),
      }),
    )
    .min(1)
    .max(28)
    .refine((days) => days.some((day) => day.slots.length > 0), "nothing to train"),
});

const unit = z.enum(["kg", "lb"]);

const machine = z.strictObject({
  exerciseID: z.string().regex(/^[a-z0-9-]{1,60}$/),
  name: name(60),
  lightest: z.int(),
  heaviest: z.int(),
  step: z.int().positive(),
  addOn: z.int().positive().optional(),
  loads: z.array(z.int().min(0)).min(1).max(200).optional(),
  unit: unit.optional(),
  /** Only for machines that are loaded with plates. */
  sides: z.int().min(1).max(2).optional(),
  emptyWeight: z.int().min(0).optional(),
});

export const sharedGym = z.strictObject({
  name: name(40),
  equipment: z.strictObject({
    bar: z.int(),
    ezBar: z.int(),
    smithBar: z.int().optional(),
    trapBar: z.int().optional(),
    plates: z.array(z.int().positive()).max(20),
    lightestDumbbell: z.int(),
    heaviestDumbbell: z.int(),
    dumbbellStep: z.int().positive(),
    fineStep: z.int().positive().optional(),
    fineUntil: z.int().positive().optional(),
    /** Every single dumbbell, if they have no equal steps. Empty if there is none. */
    dumbbellLoads: z.array(z.int().positive()).max(200).optional(),
    /** Bars that are not there. */
    missing: z
      .array(z.enum(["barbell", "ezBar", "smith", "trapBar"]))
      .max(4)
      .optional(),
    unit: unit.optional(),
  }),
  machines: z.array(machine).max(200),
});
