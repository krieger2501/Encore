import { setTimeout as pause } from "node:timers/promises";
import { appendFileSync, writeFileSync } from "node:fs";
import { classes, isWorthReading } from "./ios.ts";
import { $, output, Problem } from "./shell.ts";
import { emptyFolder, useXcode } from "./simulator.ts";

/**
 * GitHub runs five Macs at once, and starting the simulator takes longer than most classes. So one Mac is for the Watch, and
 * the other four share all classes. Both halves together should take about as long everywhere.
 */
export const machines = [
  "TrainingTests CrewTests",
  "FreedomTests SetupTests",
  "SystemTests PlanTests",
  "HistoryTests GoalTests",
];

/** Which UI tests a run of app.yml gets, one entry per machine. A push only builds, because simulators are slow to start. */
export function testsFor(event: string, choice: string, hasNews: boolean): { tests: string[]; watch: boolean } {
  if (event === "workflow_dispatch") {
    if (choice === "Watch") return { tests: [], watch: true };
    return { tests: choice === "all" ? machines : classes(choice), watch: choice === "all" };
  }
  const isNight = event === "schedule" && hasNews;
  return { tests: isNight ? machines : [], watch: isNight };
}

export async function plan() {
  const { GITHUB_OUTPUT: file, GITHUB_EVENT_NAME: event = "", CHOICE: choice = "" } = process.env;
  if (!file) throw new Problem("This only makes sense on GitHub.");
  const { stdout: news } = await $`git log ${"--since=25 hours ago"} --format=%h -- ios packages`;
  const { tests, watch } = testsFor(event, choice, news !== "");
  const needed = tests.length > 0 || watch;
  const lines = `tests=${JSON.stringify(tests)}\nwatch=${watch}\nneeded=${needed}\nxcode=${await useXcode()}\n`;
  console.log(lines);
  appendFileSync(file, lines);
}

/** `owner/name`, also from an address that leads through a proxy. */
export function repository(address: string): string {
  const [owner, name] = address
    .trim()
    .replace(/\.git$/, "")
    .split(/[/:]/)
    .slice(-2);
  if (!owner || !name) throw new Problem("Where is this repository? git remote has no origin.");
  return `${owner}/${name}`;
}

async function api(path: string, options: string[] = []): Promise<string> {
  const { stdout: address } = await $`git remote get-url origin`;
  const { stdout } = await $`gh api repos/${repository(address)}/${path} ${options}`;
  return stdout;
}

export async function start(choice: string) {
  const input = ["Watch", "all", "looks"].includes(choice) ? choice : classes(choice)[0]!;
  const { stdout: branch } = await $`git branch --show-current`;
  const { stdout: news } = await $`git log --oneline origin/${branch}..HEAD`;
  if (news !== "") throw new Problem(`GitHub does not have this commit yet. First: git push origin ${branch}`);
  await api("actions/workflows/app.yml/dispatches", [
    "-X",
    "POST",
    "-f",
    `ref=${branch}`,
    "-f",
    `inputs[tests]=${input}`,
  ]);
  console.log(`Started ${input} on ${branch}. Next: pnpm encore ci results`);
}

type Run = { id: number; name: string; event: string; status: string; conclusion: string | null };
type Job = { id: number; name: string; conclusion: string | null };

export async function results(id?: string) {
  const { stdout: commit } = await $`git rev-parse HEAD`;
  const load = async (): Promise<Run[]> => {
    if (id) return [JSON.parse(await api(`actions/runs/${id}`))];
    const runs = JSON.parse(await api(`actions/runs?head_sha=${commit}&per_page=50`)).workflow_runs as Run[];
    // Newest first. An older try of the same thing no longer matters.
    return runs.filter((one, at) => runs.findIndex((two) => two.name === one.name && two.event === one.event) === at);
  };
  let runs = await load();
  if (runs.length === 0) throw new Problem("GitHub has no run for this commit. Is it pushed?");
  while (runs.some((one) => one.status !== "completed")) {
    await pause(15_000);
    runs = await load();
  }
  const pictures = emptyFolder(`${output}/screens/GitHub`);
  let hasFailed = false;
  for (const one of runs) {
    console.log(`\n${one.name} (${one.event}): ${one.conclusion}`);
    hasFailed ||= one.conclusion === "failure";
    if (one.conclusion === "success" && one.event !== "workflow_dispatch") continue;
    const jobs = JSON.parse(await api(`actions/runs/${one.id}/jobs?per_page=100`)).jobs as Job[];
    for (const job of jobs.filter((each) => each.conclusion !== "skipped")) {
      console.log(`  ${job.name}: ${job.conclusion}`);
      const { lines, screens } = readLog(await api(`actions/jobs/${job.id}/logs`));
      for (const line of lines.slice(0, 40)) console.log(`    ${line.slice(0, 400)}`);
      for (const [name, picture] of screens) writeFileSync(`${pictures}/${name}.jpg`, picture);
    }
  }
  if (hasFailed) throw new Problem("Something failed, see above.");
}

/** The interesting lines of a log, and the pictures that `printPicture` put into it. */
export function readLog(log: string): { lines: string[]; screens: Map<string, Buffer> } {
  const all = log.split("\n").map((line) => line.replace(/^\uFEFF?\d{4}-\S+Z /, "").trimEnd());
  const screens = all.filter((line) => line.startsWith("SCREEN ")).map((line) => line.split(" "));
  return {
    lines: [...new Set(all.filter((line) => isWorthReading(line) || /##\[error\]|✘|recorded an issue/.test(line)))],
    screens: new Map(screens.map(([, name, picture]) => [name!, Buffer.from(picture!, "base64")])),
  };
}
