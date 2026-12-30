#!/usr/bin/env node
// Writes the String Catalogs exactly the way Xcode does, so that a build on a Mac leaves them alone.
// node scripts/format_strings.mjs          after every change to a catalog by hand or by script
// node scripts/format_strings.mjs --check  only says which ones differ
import { globSync, readFileSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const root = join(dirname(fileURLToPath(import.meta.url)), "..");
const inXcodesOrder = new Intl.Collator("en", { numeric: true }).compare;

function written(value, indent = "") {
  if (typeof value !== "object" || value === null) return JSON.stringify(value);
  const inner = `${indent}  `;
  const isList = Array.isArray(value);
  const lines = isList
    ? value.map((item) => inner + written(item, inner))
    : Object.keys(value)
        .sort(inXcodesOrder)
        .map((key) => `${inner}${JSON.stringify(key)} : ${written(value[key], inner)}`);
  const [open, close] = isList ? "[]" : "{}";
  return `${open}\n${lines.join(",\n")}\n${indent}${close}`;
}

const isCheck = process.argv.includes("--check");
const changed = globSync("ios/**/*.xcstrings", { cwd: root }).filter((file) => {
  const path = join(root, file);
  const before = readFileSync(path, "utf8");
  const after = written(JSON.parse(before));
  if (before === after) return false;
  if (!isCheck) writeFileSync(path, after);
  return true;
});
for (const file of changed) console.log(isCheck ? `${file}: run node scripts/format_strings.mjs` : `${file}: written`);
if (isCheck && changed.length > 0) process.exit(1);
