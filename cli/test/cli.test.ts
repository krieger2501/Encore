import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { test } from "node:test";
import { readLog, repository, testsFor } from "../ci.ts";
import { cardioKinds, codeProblems, colorProblems, figureProblems, techniqueProblems } from "../design.ts";
import { classes, pictureName, testsThat } from "../ios.ts";
import { $, inRepo, show } from "../shell.ts";
import { newestTag, versions, withVersion } from "../update.ts";
import { entry, textsInCode, withGaps, written } from "../texts.ts";

test("catalogs are written the way Xcode does", () => {
  const catalog = { version: "1.0", strings: { "10 a": {}, "9 a": { b: ["x"] }, New: {}, new: {} } };
  assert.equal(
    written(catalog),
    [
      "{",
      '  "strings" : {',
      '    "9 a" : {\n      "b" : [\n        "x"\n      ]\n    },',
      '    "10 a" : {\n\n    },',
      '    "new" : {\n\n    },',
      '    "New" : {\n\n    }',
      "  },",
      '  "version" : "1.0"',
      "}",
    ].join("\n"),
  );
});

test("texts in the code are found, with a gap for every value", () => {
  const texts = textsInCode('// Text("No")\nText("Start \\(name(of: day, in: (a, b))) now"); Text("100 %")');
  assert.deepEqual([...texts], [withGaps("Start %@ now"), withGaps("100 %%")]);
});

test("a text for a number has two forms in both languages", () => {
  const { localizations } = entry("%lld sets", "%lld Sätze", ["One set", "Ein Satz"]);
  assert.match(JSON.stringify(localizations?.de), /"one":.*Ein Satz.*"other":.*%lld Sätze/);
  assert.match(JSON.stringify(localizations?.en), /"one":.*One set.*"other":.*%lld sets/);
});

const problems = (line: string, file = "ios/Encore/A.swift") => codeProblems(file, line).length;

test("looks belong into Style", () => {
  assert.equal(problems("Text(a).font(.body)"), 1);
  assert.equal(problems("// Text(a).font(.body)"), 0);
  assert.equal(problems("VStack(spacing: 10) {"), 1);
  assert.equal(problems("VStack(spacing: 12) {"), 0);
  assert.equal(problems("a.padding(.top, 5)"), 1);
  assert.equal(problems("VStack(spacing: 3) {", "ios/EncoreWatch/A.swift"), 0);
  assert.equal(problems(".foregroundStyle(.red)"), 1);
  assert.equal(problems(".foregroundStyle(.white)"), 0);
  assert.equal(problems("@Environment(\\.colorScheme) var look"), 1);
  assert.equal(problems(".foregroundStyle(isOn ? Palette.card : Palette.ink)"), 1);
  assert.equal(problems("AxisGridLine().foregroundStyle(Palette.plate)"), 0);
});

test("words and things stand out from what they lie on, in light and in dark", () => {
  const source = readFileSync(inRepo("ios/SharedStyle/Palette.swift"), "utf8");
  assert.deepEqual(colorProblems(source), []);
  const weak = colorProblems(
    source.replace(/let quiet = Color\(.*\)/, "let quiet = Color(light: Swatch.white, dark: Swatch.white)"),
  );
  assert.match(weak.join("\n"), /'quiet' on 'card' has a contrast of 1.0 in light, 4.5 is needed/);
  assert.throws(() => colorProblems(""), /no color 'ink'/);
});

test("every exercise needs a whole figure and two short sentences", () => {
  const exercises = new Set(["a", "b"]);
  const side = { view: "side" as const, a: { hip: 1, lean: 1, hand: 1, foot: 1 } };
  assert.deepEqual(figureProblems(exercises, { a: side, b: side }), []);
  assert.equal(figureProblems(exercises, { a: side }).length, 1);
  assert.equal(figureProblems(exercises, { a: side, b: { view: "side", a: {} } }).length, 1);
  assert.deepEqual(cardioKinds("enum CardioKind: String {\n  case run, bike\n}"), new Set(["run", "bike"]));
  assert.match(figureProblems(new Set(["run"]), {}, "CardioFigures.json").join(), /^CardioFigures.json: 'run'/);
  const good = { de: ["Eins.", "Zwei."], en: ["One.", "Two."] };
  assert.deepEqual(techniqueProblems(exercises, { a: good, b: good }), []);
  assert.equal(techniqueProblems(exercises, { a: good, b: { ...good, en: ["One."] } }).length, 1);
});

test("a push only builds, a night runs everything if there is something new", () => {
  assert.deepEqual(testsFor("push", "", true), { tests: [], watch: false });
  assert.deepEqual(testsFor("schedule", "", false), { tests: [], watch: false });
  assert.deepEqual(testsFor("schedule", "", true), { tests: classes("all"), watch: true });
  assert.deepEqual(testsFor("workflow_dispatch", "Watch", true), { tests: [], watch: true });
  assert.deepEqual(testsFor("workflow_dispatch", "goal", true), { tests: ["GoalTests"], watch: false });
  assert.equal(testsFor("workflow_dispatch", "all", true).tests.length, 8);
  assert.deepEqual(testsFor("workflow_dispatch", "Goal Plan goal", true), {
    tests: ["GoalTests", "PlanTests"],
    watch: false,
  });
  assert.deepEqual(testsFor("workflow_dispatch", "version", true), {
    tests: [...classes("all"), ...classes("looks")],
    watch: true,
  });
  assert.deepEqual(classes("looks"), ["DarkTests", "LargeTextTests", "SmallPhoneTests"]);
  assert.throws(() => classes("nothing"), /no tests called nothing/);
});

test("a test that failed is known by name, once", () => {
  const log = ["testA]' passed", "testB]' failed", "testB]' failed"]
    .map((end) => `Test Case '-[EncoreUITests.GoalTests ${end} (1.000 seconds).`)
    .join("\n");
  assert.deepEqual(testsThat("failed", log), ["GoalTests/testB"]);
  assert.deepEqual(testsThat("passed", log), ["GoalTests/testA"]);
});

test("a log gives back its pictures and what failed", () => {
  const picture = Buffer.from("picture").toString("base64");
  const time = "2026-01-01T00:00:00.0000000Z";
  const log = `${time} nothing\n${time} SCREEN 1-today ${picture}\n${time} Test Case 'a' failed (1 s).\n${time} b: error: no`;
  const { lines, screens } = readLog(log);
  assert.deepEqual(lines, ["Test Case 'a' failed (1 s).", "b: error: no"]);
  assert.equal(screens.get("1-today")?.toString(), "picture");
  assert.equal(pictureName("1-to day_0_6F1C0A8E-1111-2222-3333-444455556666.png"), "1-to-day");
});

test("the repository is found in every kind of address", () => {
  for (const address of ["git@github.com:a/b.git", "https://github.com/a/b", "http://proxy:80/git/a/b.git\n"])
    assert.equal(repository(address), "a/b");
});

test("programs run in the repository, quietly or visibly", async () => {
  assert.equal((await $`git rev-parse --show-prefix`).stdout, "");
  assert.equal((await show`git --version`).failed, false);
  assert.equal((await $({ reject: false })`git nonsense`).failed, true);
});

test("an image is raised to a tag of the same kind, and only that image", () => {
  assert.equal(newestTag("6.4", ["6.4.2", "6.10", "6.9", "7-slim", "latest", "6.11.1"]), "6.10");
  assert.equal(newestTag("19", ["18", "19.1"]), "19");
  const text = "container: swift:6.4\nother/swift:6.4 swift:6.4-slim";
  assert.deepEqual(versions(text, "swift"), ["6.4"]);
  assert.equal(withVersion(text, "swift", "6.5"), "container: swift:6.5\nother/swift:6.4 swift:6.4-slim");
});
