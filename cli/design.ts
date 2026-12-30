import { globSync } from "node:fs";
import { root } from "./shell.ts";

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
  [/\.preferredColorScheme\(\.dark/, "dark is for training screens, see the guide"],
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

type Figure = { view: "side" | "front"; a: Record<string, unknown> };
const joints = { side: ["hip", "lean", "hand", "foot"], front: ["y", "el", "hand", "kn", "foot"] };

export function figureProblems(exercises: Set<string>, figures: Record<string, Figure>): string[] {
  const names = new Set(Object.keys(figures));
  return [
    ...[...exercises.symmetricDifference(names)].map(
      (id) => `Figures.json: '${id}' needs a figure and a catalog entry`,
    ),
    ...Object.entries(figures).flatMap(([id, { view, a }]) => {
      const missing = joints[view].filter((joint) => !(joint in a));
      return missing.length > 0 ? [`Figures.json: '${id}' misses ${missing.join(", ")}`] : [];
    }),
  ];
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
    ...figureProblems(exercises, JSON.parse(read("ios/Encore/Resources/Figures.json"))),
    ...techniqueProblems(exercises, JSON.parse(read("ios/Encore/Resources/Technique.json"))),
  ];
}
