import { mkdirSync, readdirSync, readFileSync, rmSync } from "node:fs";
import { $, isOnGitHub, output, Problem } from "./shell.ts";

const byVersion = new Intl.Collator("en", { numeric: true }).compare;

/** The machines of GitHub have several versions of Xcode. On a Mac at home the chosen one counts. */
export async function useXcode(): Promise<string> {
  if (isOnGitHub) {
    const versions = readdirSync("/Applications").filter(
      (name) => /^Xcode_27.*\.app$/.test(name) && !/beta/i.test(name),
    );
    const newest = versions.toSorted(byVersion).at(-1);
    if (!newest) throw new Problem("This machine has no Xcode 27.");
    process.env.DEVELOPER_DIR = `/Applications/${newest}/Contents/Developer`;
  }
  const { stdout } = await $`xcodebuild -version`;
  return stdout.replaceAll(/\s+/g, "");
}

type Device = { udid: string; name: string; state: string };

/** The simulator with a name like this and the newest system. */
export async function device(system: "iOS" | "watchOS", name: RegExp): Promise<Device | undefined> {
  const { stdout } = await $`xcrun simctl list devices available -j`;
  const byRuntime = Object.entries<Device[]>(JSON.parse(stdout).devices);
  return byRuntime
    .filter(([runtime]) => runtime.includes(`.${system}-`))
    .toSorted(([one], [other]) => byVersion(one, other))
    .flatMap(([, devices]) => devices)
    .findLast((one) => name.test(one.name));
}

/** Says whether it worked. Simulators hang now and then, so nothing waits for them without a limit. */
export async function simctl(args: string[], seconds = 60): Promise<boolean> {
  const { failed } = await $({ reject: false, timeout: seconds * 1000 })`xcrun simctl ${args}`;
  return !failed;
}

export async function boot({ udid, name, state }: Device) {
  if (state !== "Booted") await simctl(["boot", udid], 300);
  if (!(await simctl(["bootstatus", udid, "-b"], 600))) throw new Problem(`${name} did not start.`);
}

export function emptyFolder(path: string): string {
  rmSync(path, { recursive: true, force: true });
  mkdirSync(path, { recursive: true });
  return path;
}

/** Coding agents can read the logs of GitHub but not its storage. `pnpm encore ci results` turns this into pictures again. */
export async function printPicture(file: string, name: string) {
  if (!isOnGitHub) return;
  const small = `${output}/small.jpg`;
  await $`sips -Z 900 -s format jpeg -s formatOptions 50 ${file} --out ${small}`;
  console.log(`SCREEN ${name} ${readFileSync(small).toString("base64")}`);
}
