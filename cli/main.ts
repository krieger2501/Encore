import { Command } from "commander";
import { ExecaError } from "execa";
import { check } from "./check.ts";
import { plan, results, start } from "./ci.ts";
import { build, test } from "./ios.ts";
import { Problem } from "./shell.ts";
import { addText, formatCatalogs, unusedTexts } from "./texts.ts";
import { update } from "./update.ts";
import { tryWatch } from "./watch.ts";

const encore = new Command("pnpm encore").description("The tools of this repository, the same on a Mac and on GitHub");
const tests = "classes like Goal, or looks, or all, or version for both";

encore.command("check").description("check design rules, translations and file formats").action(check);
encore.command("fix").description("write the String Catalogs the way Xcode does").action(formatCatalogs);
encore
  .command("update")
  .description("raise what Dependabot does not see: pnpm, Node, images in workflows")
  .action(update);

const text = encore.command("text").description("texts of the app");
text
  .command("add <english> <german>")
  .description('add or change a text, for example "%lld sets" "%lld Sätze" --one "One set" "Ein Satz"')
  .option("--one <texts...>", "English and German for the number one")
  .action((english, german, { one }) => addText(english, german, one));
text.command("unused").description("list texts that no code uses").action(unusedTexts);

const ios = encore.command("ios").description("the app, on simulators of this machine");
ios.command("build").description("build the app and its tests, find texts that are missing").action(build);
ios
  .command("test <tests...>")
  .description(`run UI tests: ${tests}`)
  .option("--built", "use the last build")
  .action(test);
ios
  .command("watch")
  .description("take a picture of every Watch screen")
  .option("--built", "use the last build")
  .action(({ built }) => tryWatch(built));

const ci = encore.command("ci").description("the same on GitHub, needs gh");
ci.command("test <tests...>").description(`run UI tests on this branch: ${tests}, or Watch`).action(start);
ci.command("results [run]").description("wait for this commit, show what failed, fetch screenshots").action(results);
ci.command("plan").description("only for app.yml: decide which UI tests run").action(plan);

try {
  await encore.parseAsync();
} catch (error) {
  if (error instanceof ExecaError) console.error(`\n${error.shortMessage}\n${error.stderr ?? ""}`);
  else if (error instanceof Problem) console.error(`\n${error.message}`);
  else throw error;
  process.exitCode = 1;
}
