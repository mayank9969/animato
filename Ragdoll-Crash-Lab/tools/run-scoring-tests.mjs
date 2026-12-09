// Runs tests/scoring_test_body.lua against Config.lua + Scoring.lua with the standalone Luau CLI (`luau` must be on PATH).
// Usage: node tools/run-scoring-tests.mjs
import fs from "node:fs";
import path from "node:path";
import os from "node:os";
import { spawnSync } from "node:child_process";
import { fileURLToPath } from "node:url";
const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..");
const rd = (p) => fs.readFileSync(path.join(root, p), "utf8");
const dir = "src/ReplicatedStorage/CrashLab/";
const out =
  'Color3={fromRGB=function(r,g,b) return {r,g,b} end}\n' +
  'Enum=setmetatable({}, {__index=function(t,k) return setmetatable({}, {__index=function(_,k2) return k.."."..k2 end}) end})\n' +
  'local script={Parent={}}\nlocal function mod_Config(script, require)\n' + rd(dir + "Config.lua") + '\nend\n' +
  'local function mod_Scoring(script, require)\n' + rd(dir + "Scoring.lua") + '\nend\n' +
  'script.Parent.Config = mod_Config(script, function(m) return m end)\n' +
  'local Scoring = mod_Scoring(script, function(m) return m end)\n' + rd("tests/scoring_test_body.lua");
const tmp = path.join(os.tmpdir(), "crashlab_scoring_test.lua");
fs.writeFileSync(tmp, out);
const r = spawnSync("luau", [tmp], { encoding: "utf8" });
process.stdout.write(r.stdout || ""); process.stderr.write(r.stderr || "");
process.exit(r.status ?? 1);
