import { globSync } from "node:fs";
import { Problem, root } from "./shell.ts";

/** The parts of docs/design.md that a script can check. */

const spacing = [0, 2, 4, 6, 8, 12, 16, 20, 24];
const spaces = /(?:spacing:\s*|\.padding\((?:[^()]*,\s*)?)(\d+)\b/g;

/** Only files in Style may define looks. Everything else uses them. */
const forbidden: [RegExp, string][] = [
  [/\.font\(/, "use .textStyle(...)"],
  [/\bFont\./, "use .textStyle(...)"],
  [/\.(bold|italic|fontWeight|fontWidth|kerning|tracking)\(/, "use .textStyle(...)"],
  [/\bColor\(|\bColor\.\w|UIColor/, "use Palette"],
  [/\.(foregroundStyle|tint|fill|background|stroke)\(\s*\.(?!rect|white\b|clear\b)\w+/, "use Palette"],
  [/cornerRadius:\s*\d/, "use Metrics.Radius"],
  [/(minHeight|height):\s*(44|48|56|60|72)\b/, "use Metrics.Height"],
  [/\.shadow\(|Gradient\(|Material\b/, "no shadows, gradients or materials of our own"],
  [/colorScheme|preferredColorScheme/, "the iPhone decides between light and dark, a color from Palette fits both"],
  [
    /(?<!GridLine\(\))\.foregroundStyle\((?:[^()]*[?:] )?Palette\.(ground|card|feature|celebration|plate)\b/,
    "a surface is not a color for words",
  ],
];

export function codeProblems(file: string, code: string): string[] {
  // The Watch scales its few spaces with the case, see WatchMetrics.
  const isWatch = file.startsWith("ios/EncoreWatch/");
  return code.split("\n").flatMap((line, index) => {
    if (line.trim().startsWith("//")) return [];
    const place = `${file}:${index + 1}`;
    const looks = forbidden.filter(([pattern]) => pattern.test(line));
    const steps = isWatch ? [] : [...line.matchAll(spaces)].filter((match) => !spacing.includes(Number(match[1])));
    return [
      ...looks.map(([, advice]) => `${place}: ${advice}\n    ${line.trim()}`),
      ...steps.map((match) => `${place}: ${match[1]} is not a spacing step (${spacing.join(", ")})`),
    ];
  });
}

type Pair = [front: string, back: string];
const pairs = (fronts: string[], backs: string[]) =>
  fronts.flatMap((front) => backs.map((back): Pair => [front, back]));

/** Every pair of words and what they lie on. */
const readable: Pair[] = [
  ...pairs(["ink", "quiet"], ["ground", "card", "feature", "rest", "celebration"]),
  ...pairs(["workText", "danger", "pinText"], ["ground", "card"]),
  ...pairs(["onInk", "onInkQuiet"], ["ink"]),
  ["onPin", "pin"],
  ["onPlate", "plate"],
  ["ink", "track"],
  // The system writes white on swipes.
  ...pairs(["white"], ["swipeDelete", "swipeEnd"]),
];

/** Every thing that has to stand out from its surface. */
const visible: Pair[] = [
  ...pairs(["ink", "plate", "work", "line"], ["ground", "card"]),
  ...pairs(["swipeDelete", "swipeEnd"], ["card"]),
];

type Look = "light" | "dark";
type Color = Record<Look, number>;

/** Both values of every color in Palette.swift. */
function palette(source: string): Map<string, Color> {
  const paint = new Map(
    [...source.matchAll(/let (\w+): UInt32 = 0x(\w{6})/g)].map(([, name, value]) => [
      name!,
      Number.parseInt(value!, 16),
    ]),
  );
  const swatch = (name: string) => {
    const value = paint.get(name);
    if (value === undefined) throw new Problem(`Palette.swift: there is no swatch '${name}'`);
    return value;
  };
  const roles = source.matchAll(/let (\w+) = Color\(light: Swatch\.(\w+), dark: Swatch\.(\w+)\)/g);
  const colors = [...roles].map(([, name, light, dark]): [string, Color] => [
    name!,
    { light: swatch(light!), dark: swatch(dark!) },
  ]);
  return new Map([["white", { light: 0xffffff, dark: 0xffffff }], ...colors]);
}

function brightness(color: number): number {
  const [red, green, blue] = [16, 8, 0]
    .map((shift) => ((color >> shift) & 0xff) / 255)
    .map((part) => (part <= 0.03928 ? part / 12.92 : ((part + 0.055) / 1.055) ** 2.4)) as [number, number, number];
  return 0.2126 * red + 0.7152 * green + 0.0722 * blue;
}

function contrast(one: number, other: number): number {
  const values = [brightness(one), brightness(other)];
  return (Math.max(...values) + 0.05) / (Math.min(...values) + 0.05);
}

/** Words need a contrast of 4.5 and things one of 2.6, in light and in dark. */
export function colorProblems(source: string): string[] {
  const colors = palette(source);
  const color = (name: string) => {
    const value = colors.get(name);
    if (!value) throw new Problem(`Palette.swift: there is no color '${name}'`);
    return value;
  };
  // A feature card is dark in both looks and a celebration light, and so is everything on them.
  const fixed: Record<string, Look> = { feature: "dark", celebration: "light" };
  const looks: Look[] = ["light", "dark"];
  const tooWeak = (list: Pair[], needed: number) =>
    list.flatMap(([front, back]) =>
      looks
        .map((look) => ({ look, value: contrast(color(front)[fixed[back] ?? look], color(back)[look]) }))
        .filter(({ value }) => value < needed)
        .map(
          ({ look, value }) =>
            `Palette.swift: '${front}' on '${back}' has a contrast of ${value.toFixed(1)} in ${look}, ${needed} is needed`,
        ),
    );
  return [...tooWeak(readable, 4.5), ...tooWeak(visible, 2.6)];
}

type Figure = { view: "side" | "front"; a: Record<string, unknown> };
const joints = { side: ["hip", "lean", "hand", "foot"], front: ["y", "el", "hand", "kn", "foot"] };

/** Every exercise and every kind of cardio has a whole figure, and no figure is left over. */
export function figureProblems(wanted: Set<string>, figures: Record<string, Figure>, file = "Figures.json"): string[] {
  const names = new Set(Object.keys(figures));
  return [
    ...[...wanted.symmetricDifference(names)].map((id) => `${file}: '${id}' needs a figure and a catalog entry`),
    ...Object.entries(figures).flatMap(([id, { view, a }]) => {
      const missing = joints[view].filter((joint) => !(joint in a));
      return missing.length > 0 ? [`${file}: '${id}' misses ${missing.join(", ")}`] : [];
    }),
  ];
}

export function cardioKinds(source: string): Set<string> {
  const [, kinds] = /enum CardioKind.*?case ([^\n]+)/s.exec(source) ?? [];
  if (!kinds) throw new Problem("Cardio.swift: there is no list of the kinds of cardio");
  return new Set(kinds.split(", "));
}

const isShort = (sentence: string) => sentence.length > 0 && sentence.length <= 120 && !sentence.includes("!");

/** Every exercise says in two sentences how it is done, in both languages. */
export function techniqueProblems(
  exercises: Set<string>,
  technique: Record<string, Record<string, string[]>>,
): string[] {
  const names = new Set(Object.keys(technique));
  return [
    ...[...exercises.symmetricDifference(names)].map(
      (id) => `Technique.json: '${id}' needs two sentences and a catalog entry`,
    ),
    ...Object.entries(technique).flatMap(([id, texts]) =>
      ["de", "en"]
        .filter((language) => texts[language]?.length !== 2 || !texts[language].every(isShort))
        .map((language) => `Technique.json: '${id}' needs two short sentences in '${language}'`),
    ),
  ];
}

export function checkDesign(read: (file: string) => string): string[] {
  const code = globSync(["ios/Encore/**/*.swift", "ios/EncoreWatch/**/*.swift"], { cwd: root }).toSorted();
  const catalog = read("packages/TrainingCore/Sources/TrainingCore/Catalog/ExerciseCatalog.swift");
  const exercises = new Set([...catalog.matchAll(/id: "([^"]+)"/g)].map((match) => match[1]!));
  return [
    ...code.filter((file) => !file.split("/").includes("Style")).flatMap((file) => codeProblems(file, read(file))),
    ...colorProblems(read("ios/SharedStyle/Palette.swift")),
    ...figureProblems(exercises, JSON.parse(read("ios/Encore/Resources/Figures.json"))),
    ...figureProblems(
      cardioKinds(read("packages/TrainingCore/Sources/TrainingCore/Progression/Cardio.swift")),
      JSON.parse(read("ios/Encore/Resources/CardioFigures.json")),
      "CardioFigures.json",
    ),
    ...techniqueProblems(exercises, JSON.parse(read("ios/Encore/Resources/Technique.json"))),
  ];
}
