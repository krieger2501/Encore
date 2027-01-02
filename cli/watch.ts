import { setTimeout as pause } from "node:timers/promises";
import { builtApp } from "./ios.ts";
import { output, Problem, step } from "./shell.ts";
import { boot, device, emptyFolder, printPicture, simctl } from "./simulator.ts";

const app = "com.krieger2501.encore.watchkitapp";
const examples = ["start", "set", "rest", "done", "cardio", "intervals", "feeling", "machine", "offline"];

/** The Watch app has no UI tests, so this takes a picture of every screen. It needs no iPhone. */
export async function tryWatch(isBuilt?: boolean) {
  const bundle = `${await builtApp(isBuilt)}/Watch/EncoreWatch.app`;
  const watch = await device("watchOS", /46mm/);
  if (!watch) throw new Problem("There is no simulator of a Watch with 46mm.");
  await step(`Start ${watch.name}`, () => boot(watch));
  if (!(await simctl(["install", watch.udid, bundle], 300))) throw new Problem("The Watch app could not be installed.");

  const pictures = emptyFolder(`${output}/screens/Watch`);
  const missing = [];
  for (const example of examples) {
    const file = `${pictures}/watch-${example}.png`;
    const isThere = (await launch(watch.udid, example)) && (await simctl(["io", watch.udid, "screenshot", file]));
    console.log(`${example}: ${isThere ? "ok" : "no picture"}`);
    if (isThere) await printPicture(file, `watch-${example}`);
    else missing.push(example);
  }
  // One missing picture is the simulator having a bad day. None at all means that the app does not start.
  if (missing.length === examples.length) throw new Problem("The Watch app does not start.");
}

async function launch(watch: string, example: string): Promise<boolean> {
  for (let tries = 0; tries < 4; tries++) {
    if (await simctl(["launch", "--terminate-running-process", watch, app, "-example", example])) {
      await pause(6000);
      return true;
    }
    await pause(10_000);
  }
  return false;
}
