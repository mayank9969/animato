#!/usr/bin/env node
// Regenerate tools/roblox-api-index.json from the official Roblox API dump.
//
//   node tools/sync-api-index.mjs [path-to-API-Dump.json]
//
// With no path, this downloads the dump from the Roblox client tracker. That needs network access,
// which the authoring sandbox only sometimes has, so a local copy can be passed instead:
//
//   curl -sL -o /tmp/api-dump.json \
//     "https://api.github.com/repos/MaximumADHD/Roblox-Client-Tracker/contents/API-Dump.json?ref=roblox" \
//     -H "Accept: application/vnd.github.raw"
//   node tools/sync-api-index.mjs /tmp/api-dump.json
//
// The index is deliberately a SUBSET: the services, enums and classes this game actually references.
// Pinning a small file keeps the check fast and the diff reviewable. If the game starts using a new
// service, add it to SERVICES below and re-run -- check-roblox-api.mjs skips services it does not
// know about, so an un-listed service would go unchecked rather than fail.

import { readFileSync, writeFileSync } from "node:fs";
import { join } from "node:path";

const ROOT = join(import.meta.dirname, "..");
const OUT = join(ROOT, "tools/roblox-api-index.json");

const SERVICES = [
  "UserInputService",
  "GuiService",
  "RunService",
  "Players",
  "Workspace",
  "Lighting",
  "TweenService",
  "SoundService",
  "Debris",
  "ReplicatedStorage",
  "ContextActionService",
];

const ENUMS = [
  "UserInputType",
  "UserInputState",
  "KeyCode",
  "CameraType",
  "EasingStyle",
  "EasingDirection",
  "Material",
  "PartType",
  "NormalId",
  "RaycastFilterType",
  "RenderPriority",
  "RollOffMode",
  "SurfaceGuiSizingMode",
  "SurfaceType",
  "TextTruncate",
  "TextXAlignment",
  "TextYAlignment",
  "ZIndexBehavior",
  "ApplyStrokeMode",
  "Font",
];

const CLASSES = ["Part", "Model", "Folder", "Sound", "TextLabel", "SpawnLocation"];

const source = process.argv[2];
let dumpText;
if (source) {
  dumpText = readFileSync(source, "utf8");
} else {
  const url =
    "https://api.github.com/repos/MaximumADHD/Roblox-Client-Tracker/contents/API-Dump.json?ref=roblox";
  const res = await fetch(url, { headers: { Accept: "application/vnd.github.raw" } });
  if (!res.ok) {
    console.error(`Could not download the API dump: HTTP ${res.status}`);
    process.exit(1);
  }
  dumpText = await res.text();
}

const dump = JSON.parse(dumpText);
const classes = new Map(dump.Classes.map((c) => [c.Name, c]));

/** Members including inherited ones, walked up the Superclass chain. */
function membersOf(name) {
  const out = new Set();
  const seen = new Set();
  let c = classes.get(name);
  while (c && !seen.has(c.Name)) {
    seen.add(c.Name);
    for (const m of c.Members) out.add(m.Name);
    c = c.get ? null : classes.get(c.Superclass);
  }
  return [...out].sort();
}

const enumMap = new Map(dump.Enums.map((e) => [e.Name, e.Items.map((i) => i.Name)]));

const index = {
  _comment:
    "Generated from the official Roblox API dump by tools/sync-api-index.mjs. " +
    "Used by tools/check-roblox-api.mjs to reject invented service members and enum items.",
  version: dump.Version,
  services: {},
  enums: {},
  classes: {},
};

const missing = [];
for (const s of SERVICES) {
  if (!classes.has(s)) {
    missing.push(`service ${s}`);
    continue;
  }
  index.services[s] = membersOf(s);
}
for (const e of ENUMS) {
  if (!enumMap.has(e)) {
    missing.push(`enum ${e}`);
    continue;
  }
  index.enums[e] = enumMap.get(e);
}
for (const c of CLASSES) {
  if (!classes.has(c)) {
    missing.push(`class ${c}`);
    continue;
  }
  index.classes[c] = membersOf(c);
}

if (missing.length) {
  console.error("The API dump is missing things this index expects:\n  " + missing.join("\n  "));
  process.exit(1);
}

writeFileSync(OUT, JSON.stringify(index, null, 1) + "\n");
console.log(
  `Wrote ${OUT}\n  ${Object.keys(index.services).length} services, ` +
    `${Object.keys(index.enums).length} enums, ${Object.keys(index.classes).length} classes`
);
