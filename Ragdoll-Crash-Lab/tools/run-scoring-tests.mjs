// Runs the headless test bodies against the real source with the standalone Luau CLI.
// `luau` must be on PATH (build it from https://github.com/luau-lang/luau) or pass LUAU=/path/to/luau.
// Usage: node tools/run-scoring-tests.mjs
//
// Two suites:
//   tests/scoring_test_body.lua       - scoring + coins (the two spec examples must match exactly)
//   tests/presentation_test_body.lua  - announcer queue, camera smoothing, layout invariants
import fs from "node:fs";
import path from "node:path";
import os from "node:os";
import { spawnSync } from "node:child_process";
import { fileURLToPath } from "node:url";

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..");
const rd = (p) => fs.readFileSync(path.join(root, p), "utf8");
const shared = "src/ReplicatedStorage/CrashLab/";
const client = "src/StarterPlayer/StarterPlayerScripts/CrashLabClient/";

// Shims for the handful of Roblox globals our modules touch at load time.
// The announcer's own clock is injected by the test, so time here is deterministic.
const prelude = [
  "Color3={fromRGB=function(r,g,b) return {r,g,b} end}",
  "Enum=setmetatable({}, {__index=function(t,k) return setmetatable({}, {__index=function(_,k2) return k..'.'..k2 end}) end})",
  "local script={Parent={}}",
  "local function load(name, body)",
  "  local chunk = assert(loadstring(body, name))",
  "  return chunk()",
  "end",
].join("\n");

function wrap(name, file) {
  return `do ${prelude}\nlocal function mod()\n${rd(file)}\nend\nreturn mod()\nend`;
}

function runSuite(name, parts, bodyFile, extraDefs) {
  const chunks = [];
  chunks.push("local script={Parent={}}");
  chunks.push(
    "Color3={fromRGB=function(r,g,b) return {r,g,b} end}",
    "Enum=setmetatable({}, {__index=function(t,k) return setmetatable({}, {__index=function(_,k2) return k..'.'..k2 end}) end})",
    "Instance={new=function() return {Play=function() end, Stop=function() end, Parent=nil} end}",
    "SoundService={FindFirstChildOfClass=function() return nil end}",
    "workspace={FindFirstChild=function() return nil end}",
    "game={GetService=function(_, n) return {} end, FindService=function() return nil end}",
    "task={delay=function() end, defer=function() end, spawn=function() end}"
  );
  // Config first: everything else requires it.
  const configSrc = rd(shared + "Config.lua").replace(/^--!nocheck\s*/m, "");
  chunks.push(`local function mod_Config()\n${configSrc}\nend`);
  chunks.push("local Config = mod_Config()");
  // Modules here use the Roblox require(script.Parent.X) idiom; resolve it to our locals.
  chunks.push("script.Parent.Config = Config");
  chunks.push(
    "function require(target) if type(target) == 'string' then error('require: unresolved ' .. target) end return target end"
  );
  for (const [varName, file] of parts) {
    const src = rd(file).replace(/^--!nocheck\s*/m, "");
    chunks.push(`local function mod_${varName}()\n${src}\nend`);
    chunks.push(`local ${varName} = mod_${varName}()`);
  }
  if (extraDefs) chunks.push(extraDefs);
  chunks.push(rd(bodyFile));
  const out = chunks.join("\n");
  const tmp = path.join(os.tmpdir(), `crashlab_${name}.lua`);
  fs.writeFileSync(tmp, out);

  const luau = process.env.LUAU || "luau";
  const r = spawnSync(luau, [tmp], { encoding: "utf8" });
  if (r.error) {
    console.error(`\nCould not run the Luau CLI (${luau}): ${r.error.message}`);
    console.error("Install Luau or set LUAU=/path/to/luau. Tests were NOT run.\n");
    process.exit(2);
  }
  process.stdout.write(r.stdout || "");
  process.stderr.write(r.stderr || "");
  const failed = (r.stdout || "").split("\n").filter((l) => l.startsWith("FAIL")).length;
  return { status: r.status ?? 1, failed };
}

let failures = 0;

console.log("== SCORING ==");
{
  const res = runSuite(
    "scoring",
    [
      ["Scoring", shared + "Scoring.lua"],
    ],
    "tests/scoring_test_body.lua"
  );
  failures += res.failed;
  if (res.status !== 0) process.exit(res.status);
}

console.log("\n== PRESENTATION (announcer, camera, layout) ==");
{
  const res = runSuite(
    "presentation",
    [
      ["Scoring", shared + "Scoring.lua"],
      ["Announcer", client + "Announcer.lua"],
    ],
    "tests/presentation_test_body.lua"
  );
  failures += res.failed;
  if (res.status !== 0) process.exit(res.status);
}

if (failures > 0) {
  console.log(`\n${failures} test(s) FAILED`);
  process.exit(1);
}
console.log("\nALL TESTS PASSED");
