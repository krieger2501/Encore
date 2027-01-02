import { globSync, readFileSync, writeFileSync } from "node:fs";
import { inRepo, Problem, root } from "./shell.ts";

type Unit = { stringUnit: { state: string; value: string } };
type Localization = Partial<Unit> & { variations?: unknown; stringSet?: unknown };
export type Entry = { extractionState?: string; localizations?: Record<string, Localization> };
export type Catalog = { sourceLanguage: string; strings: Record<string, Entry>; version: string };

/** The texts of the app. Exercise names and permissions have catalogs of their own. */
export const appTexts = "ios/Encore/Resources/Localizable.xcstrings";

export const readCatalog = (file: string) => JSON.parse(readFileSync(inRepo(file), "utf8")) as Catalog;
export const catalogs = () => globSync("ios/*/Resources/*.xcstrings", { cwd: root }).toSorted();

const inXcodesOrder = new Intl.Collator("en", { numeric: true }).compare;

/** JSON exactly the way Xcode writes it, so that a build on a Mac leaves the file alone. */
export function written(value: unknown, indent = ""): string {
  if (typeof value !== "object" || value === null) return JSON.stringify(value);
  const inner = `${indent}  `;
  const lines = Array.isArray(value)
    ? value.map((item) => inner + written(item, inner))
    : Object.entries(value)
        .toSorted(([one], [other]) => inXcodesOrder(one, other))
        .map(([key, item]) => `${inner}${JSON.stringify(key)} : ${written(item, inner)}`);
  const [open, close] = Array.isArray(value) ? "[]" : "{}";
  return `${open}\n${lines.join(",\n")}\n${indent}${close}`;
}

/** Catalogs that Xcode would write differently. */
export const unformattedCatalogs = () =>
  catalogs().filter((file) => readFileSync(inRepo(file), "utf8") !== written(readCatalog(file)));

export function formatCatalogs() {
  for (const file of unformattedCatalogs()) {
    writeFileSync(inRepo(file), written(readCatalog(file)));
    console.log(`${file}: written`);
  }
}

const unit = (value: string): Unit => ({ stringUnit: { state: "translated", value } });
const plural = (one: string, other: string) => ({ variations: { plural: { one: unit(one), other: unit(other) } } });

export function entry(english: string, german: string, one?: string[]): Entry {
  const localizations: Record<string, Localization> = one
    ? { en: plural(one[0]!, english), de: plural(one[1]!, german) }
    : { de: unit(german) };
  return { extractionState: "manual", localizations };
}

export function addText(english: string, german: string, one?: string[]) {
  if (one && one.length !== 2) throw new Problem("--one needs two texts: English, then German.");
  const catalog = readCatalog(appTexts);
  const isNew = !(english in catalog.strings);
  catalog.strings[english] = entry(english, german, one);
  writeFileSync(inRepo(appTexts), written(catalog));
  console.log(`${isNew ? "Added" : "Changed"}: ${english}`);
}

/** Every text in quotes in the code, with a gap for each value in it. */
export function textsInCode(code: string): Set<string> {
  const value = String.raw`\\\((?:[^()]|\((?:[^()]|\([^()]*\))*\))*\)`;
  const text = new RegExp(String.raw`"((?:[^"\\]|${value}|\\.)*)"`, "g");
  const lines = code.split("\n").filter((line) => !line.trim().startsWith("//"));
  return new Set(
    [...lines.join("\n").matchAll(text)].map((match) => match[1]!.replaceAll(new RegExp(value, "g"), "\0")),
  );
}

export const withGaps = (key: string) => key.replaceAll(/%(\d\$)?(lld|@)/g, "\0").replaceAll("%%", "%");

export function unusedTexts() {
  const files = globSync(["ios/**/*.swift", "packages/TrainingCore/Sources/**/*.swift"], { cwd: root });
  const used = textsInCode(files.map((file) => readFileSync(inRepo(file), "utf8")).join("\n"));
  const unused = Object.entries(readCatalog(appTexts).strings)
    .filter(([key, text]) => text.extractionState === "manual" && !used.has(withGaps(key)))
    .map(([key]) => key);
  console.log(unused.join("\n") || "Every text is used.");
}
