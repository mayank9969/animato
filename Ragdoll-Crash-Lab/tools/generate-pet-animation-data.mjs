// Build a compact Luau data module from the user-supplied pet animation JSON files.
// Run from Ragdoll-Crash-Lab: node tools/generate-pet-animation-data.mjs
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const gameRoot = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..");
const assetRoot = path.resolve(gameRoot, "..");
const pets = ["Wicklow", "Peg", "Tuckle", "Bounder"];

function toLuau(value) {
  if (value === null) return "nil";
  if (Array.isArray(value)) return `{${value.map(toLuau).join(",")}}`;
  if (typeof value === "object") {
    return `{${Object.entries(value).map(([key, item]) => `[${JSON.stringify(key)}]=${toLuau(item)}`).join(",")}}`;
  }
  if (typeof value === "string") return JSON.stringify(value);
  return String(value);
}

const rigs = {};
for (const pet of pets) {
  const sourcePath = path.join(assetRoot, `RCL_Pet_${pet}_animations.json`);
  const source = JSON.parse(fs.readFileSync(sourcePath, "utf8"));
  const clips = {};
  for (const clip of source.clips || []) {
    clips[clip.name] = {
      duration: clip.duration,
      loop: clip.loop === true,
      keys: (clip.keys || []).map((key) => ({ t: key.t, p: key.pose || {} })),
    };
  }
  rigs[source.rig] = clips;
}

const output = `--!nocheck\n-- Generated from the supplied RCL_Pet_*_animations.json files.\nreturn ${toLuau(rigs)}\n`;
const outputPath = path.join(gameRoot, "src/ReplicatedStorage/CrashLab/PetRigAnimationData.lua");
fs.writeFileSync(outputPath, output);
console.log(`Wrote ${path.relative(gameRoot, outputPath)} (${output.length} bytes)`);
