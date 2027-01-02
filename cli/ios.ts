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

/** These look at every screen instead of using the app. They only run when somebody asks. */
const looks = ["LookTests", "DarkTests", "LargeTextTests", "SmallPhoneTests"];

function allClasses(): string[] {
  const code = globSync("ios/EncoreUITests/*Tests.swift", { cwd: root }).toSorted().map(inRepo);
  const classLine = /^(?:final )?class (\w+Tests)\b/gm;
  return code.flatMap((file) => [...readFileSync(file, "utf8").matchAll(classLine)].map((match) => match[1]!));
}

const short = (testClass: string) => testClass.toLowerCase().replace(/tests$/, "");

/** `Goal`, `GoalTests`, `looks` or `all`. */
export function classes(name: string): string[] {
  if (name === "looks") return looks;
  const every = allClasses();
  if (name === "all") return every.filter((one) => !looks.includes(one));
  const wanted = every.find((one) => short(one) === short(name));
  if (!wanted) throw new Problem(`There are no tests called ${name}. Choose all, looks, ${every.join(", ")}`);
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
export const isWorthReading = (line: string) => /^Test [Cc]ase .*(passed|failed)|error:|^AUDIT/.test(line);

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
  const folder = emptyFolder(`${output}/tests`);
  const result = `${folder}/result.xcresult`;
  const [testRun] = globSync(`${products}/*.xctestrun`);

  console.log(`\n${testClasses.join(", ")}`);
  // Without the last option xcodebuild collects simulator logs for up to ten minutes when it is done.
  const tests = $({ reject: false, all: true })`xcodebuild test-without-building
    -xctestrun ${testRun!} -destination ${`platform=iOS Simulator,id=${phone.udid}`}
    ${testClasses.map((one) => `-only-testing:EncoreUITests/${one}`)} -resultBundlePath ${result}
    -collect-test-diagnostics never`;
  for await (const line of tests.iterable({ from: "all" })) if (isWorthReading(line)) console.log(line);
  const { failed, all } = await tests;
  if (failed && !all.split("\n").some(isWorthReading)) console.log(all.split("\n").slice(-40).join("\n"));

  if (isOnGitHub && testClasses.includes("TrainingTests"))
    await step("What happened on the Lock Screen", () => showLog(phone.udid));
  if (existsSync(result)) await step("Screenshots", () => savePictures(result));
  return !failed;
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

/** Every class has a folder of its own, so a new run only replaces its own pictures. */
async function savePictures(result: string) {
  const raw = `${output}/tests/raw`;
  await $`xcrun xcresulttool export attachments --path ${result} --output-path ${raw}`;
  const tests: TestWithPictures[] = JSON.parse(readFileSync(`${raw}/manifest.json`, "utf8"));
  const byClass = Map.groupBy(tests, ({ testIdentifier }) => testIdentifier.split("/")[0]!);
  for (const [testClass, own] of byClass) {
    const pictures = emptyFolder(`${output}/screens/${testClass}`);
    for (const { exportedFileName, suggestedHumanReadableName } of own.flatMap((one) => one.attachments)) {
      const [ending] = /\.(png|jpe?g|heic)$/i.exec(exportedFileName) ?? [];
      if (!ending) continue;
      const name = pictureName(suggestedHumanReadableName);
      renameSync(`${raw}/${exportedFileName}`, `${pictures}/${name}${ending}`);
      await printPicture(`${pictures}/${name}${ending}`, name);
    }
    console.log(pictures);
  }
}
