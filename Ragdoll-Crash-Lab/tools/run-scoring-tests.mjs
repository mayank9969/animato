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
    "Color3={fromRGB=function(r,g,b) return {r,g,b} end, new=function(r,g,b) return {r,g,b} end}",
    "Vector2={new=function(x,y) return {X=x,Y=y} end}",
    "UDim={new=function(a,b) return {Scale=a,Offset=b} end}",
    "UDim2={fromOffset=function(x,y) return {X={Offset=x},Y={Offset=y}} end, fromScale=function(x,y) return {X={Scale=x},Y={Scale=y}} end, new=function() return {} end}",
    "typeof=function(v) return type(v) end",
    "TweenInfo={new=function() return {} end}",
    "TweenService={Create=function() return {Play=function() end, Completed={Connect=function() end}} end}",
    "Enum=setmetatable({}, {__index=function(t,k) return setmetatable({}, {__index=function(_,k2) return k..'.'..k2 end}) end})",
    "Instance={new=function() return {Play=function() end, Stop=function() end, Parent=nil} end}",
    "SoundService={FindFirstChildOfClass=function() return nil end}",
    "workspace={FindFirstChild=function() return nil end}",
    "local MODS = {}",
    "local RS_STUB = {}",
    "function RS_STUB.WaitForChild(_, name) return MODS[name] or RS_STUB end",
    "RS_STUB.CrashLab = RS_STUB",
    "game={GetService=function(_, n) if n == 'ReplicatedStorage' then return RS_STUB end return {} end, FindService=function() return nil end}",
    "task={delay=function() end, defer=function() end, spawn=function() end}"
  );
  // Config first: everything else requires it.
  const configSrc = rd(shared + "Config.lua").replace(/^--!nocheck\s*/m, "");
  chunks.push(`local function mod_Config()\n${configSrc}\nend`);
  chunks.push("local Config = mod_Config()");
  // Modules here use the Roblox require(script.Parent.X) idiom; resolve it to our locals.
  chunks.push("script.Parent.Config = Config");
  chunks.push("MODS.Config = Config");
  // script.Parent.X resolves through MODS, so server siblings (and test stubs registered in
  // MODS) behave like real ModuleScript children.
  chunks.push("script = setmetatable({ Parent = {} }, { __index = function(t, k) return MODS[k] or t[k] end })");
  chunks.push("script.Parent = setmetatable({}, { __index = function(_, k) return MODS[k] end })");
  chunks.push(
    "function require(target) if type(target) == 'string' then error('require: unresolved ' .. target) end return target end"
  );
  // Service stubs must exist BEFORE the modules are loaded, because a module reads its
  // dependencies at load time (e.g. `local C = Build.Colors`).
  if (extraDefs) chunks.push(extraDefs);
  for (const [varName, file] of parts) {
    const src = rd(file).replace(/^--!nocheck\s*/m, "");
    chunks.push(`local function mod_${varName}()\n${src}\nend`);
    chunks.push(`local ${varName} = mod_${varName}()`);
    chunks.push(`script.Parent.${varName} = ${varName}`);
    chunks.push(`MODS.${varName} = ${varName}`);
  }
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

console.log("\n== RETRY / SINGLE PAYOUT (RunController) ==");
{
  // RunController pulls in server siblings and Roblox services. Provide inert stubs that are
  // just real enough for the state machine: no instances, no physics, no yields.
  const serverStubs = [
    "local LANE = nil",
    "local function stubOf(name) return setmetatable({}, { __index = function() return function() end end, __newindex = function() end }) end",
    "local MODS_BUILD = stubOf('Build')",
    "MODS.Build = MODS_BUILD",
    "MODS_BUILD.Colors = { White = 0, Yellow = 0, Red = 0, Blue = 0, DarkBlue = 0, Concrete = 0, Black = 0, Orange = 0, Green = 0, Purple = 0, Teal = 0 }",
    "MODS.DataService = { get = function() return nil end, markDirty = function() end }",
    "MODS.LaneService = { get = function() return LANE end, all = function() return {} end }",
    "MODS.CourseBuilder = { aimLauncher = function() end, updateLauncherVisuals = function() end, clearProps = function() end, buildProps = function() end, releaseProps = function() end }",
    "MODS.DummyBuilder = { build = function() return nil end, mainParts = function() return {} end, setAnchored = function() end, attachHatToCharacter = function() end }",
    "MODS.PlayerState = { event = function() end, push = function() end }",
    "warn = function() end",
    "workspace = { Raycast = function() return nil end, Gravity = 196.2, FindFirstChild = function() return nil end }",
    "RaycastParams = { new = function() return { FilterDescendantsInstances = {} } end }",
    "CFrame = { new = function() return { Position = { X=0,Y=0,Z=0 }, LookVector = { X=0,Y=0,Z=-1 } } end, Angles = function() return {} end }",
    "Vector3 = { new = function(x,y,z) return { X=x or 0, Y=y or 0, Z=z or 0, Magnitude=0, Unit={X=0,Y=0,Z=0} } end, zero = { X=0,Y=0,Z=0 } }",
    "PhysicalProperties = { new = function() return {} end }",
    "LANE = LANE",
  ].join("\n");
  const res = runSuite(
    "retry",
    [
      ["LaunchMath", shared + "LaunchMath.lua"],
      ["Scoring", shared + "Scoring.lua"],
      ["RunController", "src/ServerScriptService/CrashLabServer/RunController.lua"],
    ],
    "tests/retry_test_body.lua",
    serverStubs
  );
  failures += res.failed;
  if (res.status !== 0) process.exit(res.status);
}

console.log("\n== CAMERA (lane-space placement) ==");
{
  const res = runSuite("camera", [], "tests/camera_test_body.lua");
  failures += res.failed;
  if (res.status !== 0) process.exit(res.status);
}

console.log("\n== LAYOUT (responsive HUD maths) ==");
{
  const res = runSuite(
    "layout",
    [
      ["LaunchMath", shared + "LaunchMath.lua"],
      ["Scoring", shared + "Scoring.lua"],
      ["UI", client + "UI.lua"],
    ],
    "tests/layout_test_body.lua"
  );
  failures += res.failed;
  if (res.status !== 0) process.exit(res.status);
}

console.log("\n== AUDIO (Sfx engine: honesty, bounds, failure isolation) ==");
{
  // A recording Instance.new: the suite asserts the SoundId and Volume Sfx actually asked for,
  // instead of trusting the module's own return value. INSTANCE_FAILS flips it into a factory
  // that throws, to prove a broken instance can never take the client down with it.
  const audioStubs = [
    "local MADE = {}",      // every instance, in creation order
    "local SOUNDS = {}",    // Sound instances only
    "INSTANCES_MADE = MADE",
    "SOUNDS_MADE = SOUNDS",
    "INSTANCE_FAILS = false",
    "LIVE_NOW = 0",
    "LIVE_PEAK = 0",
    "local CLOCK = 0",
    "function ADVANCE_TIME(dt) CLOCK = CLOCK + (dt or 0.1) end",
    "function RESET_CLOCK() CLOCK = 0 end",
    "function LIVE_COUNT()",
    "  local n = 0",
    "  for _, o in ipairs(SOUNDS) do if o.IsPlaying and not o.destroyed then n = n + 1 end end",
    "  return n",
    "end",
    "-- only Sound instances count: a 3D cue also creates an Attachment holder",
    "function SOUND_COUNT() return #SOUNDS end",
    "Instance = {}",
    "function Instance.new(className)",
    "  if INSTANCE_FAILS then error('simulated Instance.new failure') end",
    "  local o = { ClassName = className, IsPlaying = false, Volume = 0, SoundId = '', Parent = nil, children = {} }",
    "  o.Play = function(self)",
    "    self.IsPlaying = true",
    "    self.played = true",
    "    LIVE_NOW = LIVE_NOW + 1",
    "    if LIVE_NOW > LIVE_PEAK then LIVE_PEAK = LIVE_NOW end",
    "  end",
    "  o.Stop = function(self) if self.IsPlaying then LIVE_NOW = LIVE_NOW - 1 end self.IsPlaying = false end",
    "  o.Destroy = function(self)",
    "    if self.IsPlaying then LIVE_NOW = LIVE_NOW - 1 end",
    "    self.IsPlaying = false",
    "    self.destroyed = true",
    "  end",
    "  o.GetChildren = function(self) return self.children end",
    "  o.FindFirstChild = function(self, n)",
    "    for _, c in ipairs(self.children) do if c.Name == n then return c end end",
    "    return nil",
    "  end",
    "  MADE[#MADE + 1] = o",
    "  if className == 'Sound' then SOUNDS[#SOUNDS + 1] = o end",
    "  return o",
    "end",
    "SoundService = { FindFirstChildOfClass = function() return nil end }",
    "RunService = { Heartbeat = { Connect = function() return { Disconnect = function() end } end } }",
    "task = { delay = function(_, f) if f then pcall(f) end end, defer = function() end, spawn = function() end }",
    "warn = function() end",
    "os = { clock = function() return CLOCK end }",
  ].join("\n");

  const res = runSuite(
    "audio",
    [["Sfx", client + "Sfx.lua"]],
    "tests/audio_test_body.lua",
    audioStubs
  );
  failures += res.failed;
  if (res.status !== 0) process.exit(res.status);
}

if (failures > 0) {
  console.log(`\n${failures} test(s) FAILED`);
  process.exit(1);
}
console.log("\nALL TESTS PASSED");
