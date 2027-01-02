import { existsSync, globSync, mkdirSync, readFileSync, renameSync } from "node:fs";
import { $, inRepo, isOnGitHub, output, Problem, root, show, step } from "./shell.ts";
import { boot, device, emptyFolder, printPicture, simctl, useXcode } from "./simulator.ts";
import { appTexts, readCatalog } from "./texts.ts";

const products = `${output}/ios/Build/Products`;
/** What one machine of GitHub hands to the next. An archive, because its storage forgets what is executable. */
const archive = `${output}/products.tgz`;

export async function build() {
  await useXcode();
  // The compilation cache keeps results by content. Unlike build products they still fit after a fresh checkout.
  await step(
    "Build the app and its tests",
    () => show`xcodebuild build-for-testing -quiet
      -project ios/Encore.xcodeproj -scheme Encore -derivedDataPath ${output}/ios
      -destination ${"generic/platform=iOS Simulator"} ARCHS=arm64 ONLY_ACTIVE_ARCH=YES CODE_SIGN_IDENTITY=-
      COMPILATION_CACHE_ENABLE_CACHING=YES COMPILATION_CACHE_CAS_PATH=${output}/cache
      COMPILER_INDEX_STORE_ENABLE=NO`,
  );
  await findMissingTexts();
  if (!isOnGitHub) return;
  const parts = globSync(["*.xctestrun", "*/Encore.app", "*/EncoreUITests-Runner.app"], { cwd: products });
  await $`tar -czf ${archive} -C ${products} ${parts}`;
}

const texts = () => new Set(Object.keys(readCatalog(appTexts).strings));

/** A missing text is added by every Xcode that builds the app, and then gets in the way of `git pull`. */
async function findMissingTexts() {
  const lists = globSync(`${output}/ios/Build/Intermediates.noindex/**/Encore.build/Objects-normal/**/*.stringsdata`);
  if (lists.length === 0) throw new Problem("The build did not list its texts.");
  const before = texts();
  await $`xcrun xcstringstool sync ${inRepo(appTexts)} ${lists.flatMap((list) => ["--stringsdata", list])}`;
  const missing = [...texts().difference(before)];
  if (missing.length === 0) return;
  console.log(`Not in the catalog yet:\n  ${missing.join("\n  ")}`);
  if (isOnGitHub) throw new Problem("Add these texts: pnpm encore text add");
}

async function prepare(isBuilt = false) {
  if (!isBuilt) await build();
  await useXcode();
  if (existsSync(products)) return;
  if (!existsSync(archive)) throw new Problem("Nothing is built yet. Leave out --built.");
  mkdirSync(products, { recursive: true });
  await $`tar -xzf ${archive} -C ${products}`;
}

/** The app for the simulator, with the Watch app inside. */
export async function builtApp(isBuilt?: boolean): Promise<string> {
  await prepare(isBuilt);
  const [app] = globSync(`${products}/*/Encore.app`);
  if (!app) throw new Problem("The build has no app.");
  return app;
}

/**
 * These look at every screen instead of using the app. They only run when somebody asks. `LookTests` itself is not among
 * them: the small iPhone and the large text show the same screens in light.
 */
const looks = ["DarkTests", "LargeTextTests", "SmallPhoneTests"];

function allClasses(): string[] {
  const code = globSync("ios/EncoreUITests/*Tests.swift", { cwd: root }).toSorted().map(inRepo);
  const classLine = /^(?:final )?class (\w+Tests)\b/gm;
  return code.flatMap((file) => [...readFileSync(file, "utf8").matchAll(classLine)].map((match) => match[1]!));
}

const short = (testClass: string) => testClass.toLowerCase().replace(/tests$/, "");

/** `Goal`, `GoalTests`, `looks`, `all`, or `version` for everything that runs before a version. */
export function classes(name: string): string[] {
  if (name === "looks") return looks;
  const every = allClasses();
  if (name === "all") return every.filter((one) => one !== "LookTests" && !looks.includes(one));
  if (name === "version") return [...classes("all"), ...looks];
  const wanted = every.find((one) => short(one) === short(name));
  if (!wanted) throw new Problem(`There are no tests called ${name}. Choose all, looks, version, ${every.join(", ")}`);
  return [wanted];
}

export async function test(names: string[], { built }: { built?: boolean }) {
  const wanted = new Set(names.flatMap(classes));
  await prepare(built);
  // Two classes want an iPhone of their own: a small one and a dark one. The others share one, because starting it takes
  // longer than testing.
  const small = wanted.intersection(new Set(["SmallPhoneTests"]));
  const dark = wanted.intersection(new Set(["DarkTests"]));
  const results = [];
  for (const group of [wanted.difference(small).difference(dark), dark, small])
    if (group.size > 0) results.push(await runTests([...group]));
  if (results.includes(false)) throw new Problem("Some tests failed.");
}

async function phoneFor(isSmall: boolean) {
  if (isSmall && !(await device("iOS", /^Encore small$/))) {
    const models = ["iPhone SE (3rd generation)", "iPhone 13 mini"];
    for (const model of models) if (await simctl(["create", "Encore small", model])) break;
  }
  const phone = await device("iOS", isSmall ? /^Encore small$/ : /^iPhone 17$/);
  if (!phone)
    throw new Problem("There is no simulator of an iPhone 17. Xcode > Window > Devices and Simulators adds one.");
  return phone;
}

/** One line per test, plus everything that went wrong. */
export const isWorthReading = (line: string) => /^Test [Cc]ase .*(passed|failed)|error:|^AUDIT|^SECOND TRY/.test(line);

/** `GoalTests/testReview` for every test that ended like this, as xcodebuild wants to have it. */
export function testsThat(ended: "passed" | "failed", log: string): string[] {
  const line = /^Test [Cc]ase '-\[EncoreUITests\.(\w+) (\w+)\]' (passed|failed)/gm;
  const matching = [...log.matchAll(line)].filter(([, , , end]) => end === ended);
  return [...new Set(matching.map(([, testClass, name]) => `${testClass}/${name}`))];
}

/** More than this is not bad luck of a simulator, and a second try would only take time. */
const mostRetries = 3;

async function runTests(testClasses: string[]): Promise<boolean> {
  const phone = await phoneFor(testClasses.includes("SmallPhoneTests"));
  await step(`Start ${phone.name}`, () => boot(phone));
  // Setting it from the test alone left the simulator light. The machines of GitHub are new every time, so they start light.
  const isDark = testClasses.includes("DarkTests");
  if (isDark || !isOnGitHub) {
    const look = isDark ? "dark" : "light";
    if (!(await simctl(["ui", phone.udid, "appearance", look], 300)))
      throw new Problem(`${phone.name} did not turn ${look}.`);
  }
  emptyFolder(`${output}/tests`);
  console.log(`\n${testClasses.join(", ")}`);
  const first = await runOnce(phone.udid, testClasses, "first");
  let { passed } = first;
  const again = testsThat("failed", first.log);
  if (!passed && again.length > 0 && again.length <= mostRetries) {
    console.log(`\nSECOND TRY of ${again.join(", ")}`);
    const second = await runOnce(phone.udid, again, "second");
    const better = testsThat("passed", second.log);
    passed = second.passed && better.length === again.length;
    // Nobody should have to search for a test that only works sometimes.
    for (const one of better) {
      console.log(`SECOND TRY passed: ${one}`);
      if (isOnGitHub) console.log(`::warning title=Passed only the second time::${one}`);
    }
  }

  if (isOnGitHub && testClasses.includes("TrainingTests"))
    await step("What happened on the Lock Screen", () => showLog(phone.udid));
  return passed;
}

async function runOnce(phone: string, tests: string[], attempt: "first" | "second") {
  const result = `${output}/tests/${attempt}.xcresult`;
  const [testRun] = globSync(`${products}/*.xctestrun`);
  // Without the last option xcodebuild collects simulator logs for up to ten minutes when it is done.
  const running = $({ reject: false, all: true })`xcodebuild test-without-building
    -xctestrun ${testRun!} -destination ${`platform=iOS Simulator,id=${phone}`}
    ${tests.map((one) => `-only-testing:EncoreUITests/${one}`)} -resultBundlePath ${result}
    -collect-test-diagnostics never`;
  for await (const line of running.iterable({ from: "all" })) if (isWorthReading(line)) console.log(line);
  const { failed, all } = await running;
  if (failed && !all.split("\n").some(isWorthReading)) console.log(all.split("\n").slice(-40).join("\n"));

  if (existsSync(result)) await step("Screenshots", () => savePictures(result, attempt));
  return { passed: !failed, log: all };
}

async function showLog(phone: string) {
  const { stdout } = await $({ reject: false, timeout: 120_000 })`xcrun simctl spawn ${phone}
    log show --last 20m --style compact --predicate ${'subsystem == "com.krieger2501.encore"'}`;
  const lines = stdout.split("\n").slice(-60);
  console.log(lines.map((line) => line.slice(0, 200)).join("\n"));
}

type Attachment = { exportedFileName: string; suggestedHumanReadableName: string };
type TestWithPictures = { testIdentifier: string; attachments: Attachment[] };

/** `101-today_0_6F1C….png` was called `101-today` by the test. */
export const pictureName = (name: string) => name.replace(/_\d+_[0-9A-F-]{36}|\.\w+$/g, "").replaceAll(" ", "-");

/** Every class has a folder of its own, so a new run only replaces its own pictures. So does a second try. */
async function savePictures(result: string, attempt: "first" | "second") {
  const raw = `${output}/tests/${attempt}`;
  const suffix = attempt === "second" ? "-second-try" : "";
  await $`xcrun xcresulttool export attachments --path ${result} --output-path ${raw}`;
  const tests: TestWithPictures[] = JSON.parse(readFileSync(`${raw}/manifest.json`, "utf8"));
  const byClass = Map.groupBy(tests, ({ testIdentifier }) => testIdentifier.split("/")[0]!);
  for (const [testClass, own] of byClass) {
    const pictures = emptyFolder(`${output}/screens/${testClass}${suffix}`);
    for (const { exportedFileName, suggestedHumanReadableName } of own.flatMap((one) => one.attachments)) {
      const [ending] = /\.(png|jpe?g|heic)$/i.exec(exportedFileName) ?? [];
      if (!ending) continue;
      const name = pictureName(suggestedHumanReadableName) + suffix;
      renameSync(`${raw}/${exportedFileName}`, `${pictures}/${name}${ending}`);
      await printPicture(`${pictures}/${name}${ending}`, name);
    }
    console.log(pictures);
  }
}
