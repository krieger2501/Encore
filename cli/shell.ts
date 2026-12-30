import { fileURLToPath } from "node:url";
import { execa } from "execa";

/** The repository, wherever the command was called from. */
export const root = fileURLToPath(new URL("..", import.meta.url)).replace(/\/$/, "");
export const inRepo = (path: string) => `${root}/${path}`;
/** Everything the commands produce. Git ignores it. */
export const output = inRepo(".build");
export const isOnGitHub = process.env.GITHUB_ACTIONS === "true";

/** Runs a program quietly. The result has what it printed. */
export const $ = execa({ cwd: root, stdin: "ignore" });
/** Runs a program and shows what it prints. */
export const show = execa({ cwd: root, stdio: "inherit" });

/** Something the reader can fix. Shown as one line, without a stack trace. */
export class Problem extends Error {}

/** Folds the lines of one step in the log of GitHub. */
export async function step<T>(title: string, work: () => Promise<T>): Promise<T> {
  console.log(isOnGitHub ? `::group::${title}` : `\n${title}`);
  try {
    return await work();
  } finally {
    if (isOnGitHub) console.log("::endgroup::");
  }
}
