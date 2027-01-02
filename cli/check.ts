import { readFileSync } from "node:fs";
import { checkDesign } from "./design.ts";
import { inRepo, Problem } from "./shell.ts";
import { catalogs, readCatalog, unformattedCatalogs } from "./texts.ts";

const read = (file: string) => readFileSync(inRepo(file), "utf8");

function textProblems(): string[] {
  const problems = unformattedCatalogs().map((file) => `${file}: run pnpm encore fix`);
  for (const file of catalogs()) {
    for (const [key, { localizations = {} }] of Object.entries(readCatalog(file).strings)) {
      // Xcode lists the empty text of controls without a label, too.
      if (key !== "" && !("de" in localizations)) problems.push(`${file}: no German text for '${key}'`);
      if (`${key}${JSON.stringify(localizations)}`.includes("!"))
        problems.push(`${file}: no exclamation marks: '${key}'`);
    }
  }
  return problems;
}

export function check() {
  const problems = [...checkDesign(read), ...textProblems()];
  if (problems.length > 0) throw new Problem(problems.join("\n"));
  console.log("Design and texts are fine.");
}
