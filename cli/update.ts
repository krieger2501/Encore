import { globSync, readFileSync, writeFileSync } from "node:fs";
import { inRepo, root, show, step } from "./shell.ts";

/** Both have their own lockfile, see server/pnpm-workspace.yaml. */
const projects = ["", "server"];
/** Where an image stands that Dependabot does not look at. It knows the Dockerfile and the Compose files. */
const places = [".github/workflows/*.yml", "infra/test.sh"];

const parts = (tag: string) => tag.split(".").map(Number);

function isHigher(one: string, two: string): boolean {
  const at = parts(one).findIndex((part, index) => part !== parts(two)[index]);
  return at >= 0 && parts(one)[at]! > parts(two)[at]!;
}

/** The highest of these tags that is as exact as the current one: 6.5 for 6.4, but neither 6.5.1 nor 6.5-slim. */
export function newestTag(current: string, tags: string[]): string {
  const isAlike = (tag: string) => /^\d+(\.\d+)*$/.test(tag) && parts(tag).length === parts(current).length;
  return tags.filter(isAlike).reduce((best, tag) => (isHigher(tag, best) ? tag : best), current);
}

const mentions = (image: string) => new RegExp(`(?<![\\w/-])${image}:(\\d+(?:\\.\\d+)*)(?![\\w.-])`, "g");

/** The versions of an image that a text mentions. */
export const versions = (text: string, image: string) => [...text.matchAll(mentions(image))].map((match) => match[1]!);

export const withVersion = (text: string, image: string, version: string) =>
  text.replaceAll(mentions(image), `${image}:${version}`);

async function read(address: string, headers = {}): Promise<unknown> {
  const answer = await fetch(address, { headers });
  if (!answer.ok) throw new Error(`${address} answered ${answer.status}`);
  return answer.json();
}

async function tagsOf(image: string): Promise<string[]> {
  const scope = `service=registry.docker.io&scope=repository:library/${image}:pull`;
  const { token } = (await read(`https://auth.docker.io/token?${scope}`)) as { token: string };
  const list = await read(`https://registry-1.docker.io/v2/library/${image}/tags/list`, {
    authorization: `Bearer ${token}`,
  });
  return (list as { tags: string[] }).tags;
}

async function updateImage(image: string, isOnlyTold = false) {
  const files = places.flatMap((place) => globSync(place, { cwd: root })).map(inRepo);
  const current = files.flatMap((file) => versions(readFileSync(file, "utf8"), image))[0];
  if (!current) return;
  const newest = newestTag(current, await tagsOf(image));
  if (newest === current) return console.log(`${image} ${current} is the newest.`);
  if (isOnlyTold) return console.log(`${image} ${newest} is out. infra/README.md says how to move the data.`);
  for (const file of files) {
    const text = readFileSync(file, "utf8");
    const changed = withVersion(text, image, newest);
    if (changed !== text) writeFileSync(file, changed);
  }
  console.log(`${image} ${current} is now ${newest}.`);
}

/** Raises what Dependabot does not see: pnpm, Node, and the images in the workflows and the rehearsal. */
export async function update() {
  for (const project of projects) {
    const inProject = show({ cwd: inRepo(project) });
    await step(`pnpm and Node in /${project}`, async () => {
      await inProject`pnpm self-update`;
      await inProject`pnpm update node --lockfile-only`;
    });
  }
  await step("Images", async () => {
    await updateImage("swift");
    await updateImage("caddy");
    // A new major version cannot read the data of the old one.
    await updateImage("postgres", true);
  });
  console.log("\nLook at it with git diff, then push it as a pull request with a title like 'chore: Update Node'.");
}
