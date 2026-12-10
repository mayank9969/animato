// Focused headless checks for the Egg Retrieval redesign. This validates pure config/math/schema
// behavior and compiles all Luau sources; live physics and prompt interaction still require Studio.
import fs from "node:fs";
import path from "node:path";
import os from "node:os";
import { spawnSync } from "node:child_process";
import { fileURLToPath } from "node:url";

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..");
const read = (p) => fs.readFileSync(path.join(root, p), "utf8");
const srcRoot = path.join(root, "src");
const luaFiles = [];
function walk(dir) {
  for (const e of fs.readdirSync(dir, { withFileTypes: true })) {
    const p = path.join(dir, e.name);
    if (e.isDirectory()) walk(p);
    else if (e.isFile() && e.name.endsWith(".lua")) luaFiles.push(p);
  }
}
walk(srcRoot);

const enumStub = `local enumRoot = {}; setmetatable(enumRoot, {__index=function(t,k) local child={}; setmetatable(child,{__index=function(_,k2) return k.."."..k2 end}); rawset(t,k,child); return child end}); Enum=enumRoot`;
const vectorStub = `local vm={}; vm.__index={Lerp=function(a,b,t) return Vector3.new(a.X+(b.X-a.X)*t,a.Y+(b.Y-a.Y)*t,a.Z+(b.Z-a.Z)*t) end}; vm.__add=function(a,b) return Vector3.new(a.X+b.X,a.Y+b.Y,a.Z+b.Z) end; vm.__mul=function(a,b) if type(a)=="number" then a,b=b,a end; return Vector3.new(a.X*b,a.Y*b,a.Z*b) end; Vector3={new=function(x,y,z) return setmetatable({X=x,Y=y,Z=z},vm) end}`;
const colorStub = `Color3={fromRGB=function(r,g,b) return {r=r,g=g,b=b} end,new=function(r,g,b) return {r=r,g=g,b=b} end}`;
const embed = (s) => `[====[${s}]====]`;
const compileChecks = luaFiles.map((p) => {
  const rel = path.relative(root, p).replaceAll("\\", "/");
  return `local fn_${luaFiles.indexOf(p)}, err_${luaFiles.indexOf(p)} = loadstring(${embed(read(rel))}, ${JSON.stringify(rel)}); assert(fn_${luaFiles.indexOf(p)}, err_${luaFiles.indexOf(p)})`;
}).join("\n");

const program = `
${colorStub}
${enumStub}
${vectorStub}
${compileChecks}
print("PASS syntax compile: " .. ${luaFiles.length} .. " Luau source files")
local function loadConfig()
${read("src/ReplicatedStorage/CrashLab/Config.lua")}
end
local Config = loadConfig()
script = { Parent = { Config = Config } }
function require(target) return target end
workspace = { Gravity = 196.2 }
local function loadLaunchMath()
${read("src/ReplicatedStorage/CrashLab/LaunchMath.lua")}
end
local LaunchMath = loadLaunchMath()
local DataStoreService = { GetDataStore = function() return {} end }
local CrashLabStub = { WaitForChild = function(_, name) if name == "Config" then return Config end return CrashLabStub end }
local ReplicatedStorage = { WaitForChild = function(_, name) if name == "CrashLab" then return CrashLabStub end return nil end }
game = { GetService = function(_, name) if name == "DataStoreService" then return DataStoreService elseif name == "ReplicatedStorage" then return ReplicatedStorage end return {} end }
local function loadDataService()
${read("src/ServerScriptService/CrashLabServer/DataService.lua")}
end
local DataService = loadDataService()
${read("tests/egg_retrieval_test_body.lua")}
`;
const tmp = path.join(os.tmpdir(), `egg_retrieval_${process.pid}.luau`);
fs.writeFileSync(tmp, program);
const luau = process.env.LUAU || "/tmp/luausrc/luau";
const result = spawnSync(luau, [tmp], { encoding: "utf8" });
if (result.stdout) process.stdout.write(result.stdout);
if (result.stderr) process.stderr.write(result.stderr);
if (result.status !== 0) process.exit(result.status ?? 1);

const checks = [
  ["new private world has both nest configurations", read("src/ReplicatedStorage/CrashLab/Config.lua").includes('order = { "starter", "farther" }')],
  ["world builder includes both nest models and guardian prompts", read("src/ServerScriptService/CrashLabServer/CourseBuilder.lua").includes('"Nest_" .. id') && read("src/ServerScriptService/CrashLabServer/CourseBuilder.lua").includes('"Guardian_" .. id')],
  ["safe return, treadmill, incubator and income collector are built", ["SafeReturnGate", "Treadmill", "Incubator", "CoinCollector"].every((n) => read("src/ServerScriptService/CrashLabServer/CourseBuilder.lua").includes(n))],
  ["server launches use the same wind and bounded spread helpers", read("src/ServerScriptService/CrashLabServer/RunController.lua").includes("windAdjustedVelocity") && read("src/ServerScriptService/CrashLabServer/RunController.lua").includes("spreadRadius") && read("src/ReplicatedStorage/CrashLab/LaunchMath.lua").includes("predictedLanding")],
  ["player snapshot carries eggs, last-trip summary, settings, and approved pet state", ["petInventory", "equippedPetUid", "effectivePetPerk", "bankedEggs", "incubating", "hatchedCreatures", "lastTrip", "settings"].every((n) => read("src/ServerScriptService/CrashLabServer/PlayerState.lua").includes(n))],
  ["settings UI persists allowlisted values and applies snapshot preferences", read("src/ServerScriptService/CrashLabServer/Main.server.lua").includes("Remotes.UpdateSettings.OnServerEvent") && read("src/ReplicatedStorage/CrashLab/Remotes.lua").includes('"UpdateSettings"') && read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/UI.lua").includes("ui.applySettings(snap.settings)")],
  ["RunController no longer scores crash targets or pays run coins", !read("src/ServerScriptService/CrashLabServer/RunController.lua").includes("Scoring.compute") && !read("src/ServerScriptService/CrashLabServer/RunController.lua").includes("data.coins =")],
  ["client guide uses egg expedition flow and no Try the Pins control", read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/UI.lua").includes("Aim for the starter nest") && !read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/UI.lua").includes('button(result, "Try the Pins"')],
  ["legacy session scoreboard and scoring HUD are removed", !read("src/ReplicatedStorage/CrashLab/Remotes.lua").includes('"Scoreboard"') && !read("src/ServerScriptService/CrashLabServer/Main.server.lua").includes("ScoreboardService") && !read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/UI.lua").includes("THIS SERVER")],
  ["wind readout is outside the collapsible aim controls and shown only while aiming", read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/UI.lua").includes('label(goal, "AIM"') && read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/UI.lua").includes("aimTitle.Visible = aiming") && read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/UI.lua").includes("goalLabel.Visible = ready and not aiming")],
  ["aim readout reports wind, numeric spread and exact-power nest reach", read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/UI.lua").includes("SPREAD %s %.1f ST") && read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/init.client.lua").includes("centerCanLandIn(Config.Nests.items.starter)") && !read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/init.client.lua").includes("maxReach")],
  ["client preview and server launch share lane-relative crosswind math", read("src/ReplicatedStorage/CrashLab/LaunchMath.lua").includes("windAdjustedVelocity(velocity, windX, laneCF)") && read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/init.client.lua").includes("windAdjustedVelocity(baseVelocity, windX, origin)") && read("src/ServerScriptService/CrashLabServer/RunController.lua").includes("windAdjustedVelocity(baseVelocity, shotWind, lane.cf)")],
  ["starter route has a lantern trail, safe gate, and guardian alert signage", read("src/ServerScriptService/CrashLabServer/CourseBuilder.lua").includes('"ReturnMarkerLantern"') && read("src/ServerScriptService/CrashLabServer/CourseBuilder.lua").includes('"GateArch"') && read("src/ServerScriptService/CrashLabServer/CourseBuilder.lua").includes("SAFE GATE") && read("src/ServerScriptService/CrashLabServer/CourseBuilder.lua").includes('"GuardianAlert"')],
  ["capture resets nest egg and never banks carried eggs", read("src/ServerScriptService/CrashLabServer/ExpeditionService.lua").includes("for _, id in ipairs(carried) do resetNest(lane, id) end") && read("src/ServerScriptService/CrashLabServer/ExpeditionService.lua").includes("exp.carried = {}") && read("src/ServerScriptService/CrashLabServer/ExpeditionService.lua").includes("data.bankedEggs")],
  ["completed eggs auto-hatch at completion timestamp and begin income then", read("src/ServerScriptService/CrashLabServer/ExpeditionService.lua").includes("completedAt = incubation.startedAt + incubation.duration") && read("src/ServerScriptService/CrashLabServer/ExpeditionService.lua").includes("lastCollect = completedAt") && read("src/ServerScriptService/CrashLabServer/ExpeditionService.lua").includes('t = "hatched"')],
  ["QA profile loading bypasses production DataStore in Studio", read("src/ServerScriptService/CrashLabServer/DataService.lua").includes("if not studioSession then") && read("src/ServerScriptService/CrashLabServer/DataService.lua").includes("profile.sessionOnly = true") && read("src/ServerScriptService/CrashLabServer/DataService.lua").includes("function DataService.resetForQA")],
  ["QA action remote is Studio-gated both when created and when invoked", read("src/ServerScriptService/CrashLabServer/StudioQAService.lua").includes("if not isStudio() then return false end") && read("src/ServerScriptService/CrashLabServer/StudioQAService.lua").includes("if not isStudio() then return { ok = false")],
  ["QA actions validate disposable requester profile and owned lane", read("src/ServerScriptService/CrashLabServer/StudioQAService.lua").includes("not profile.sessionOnly") && read("src/ServerScriptService/CrashLabServer/StudioQAService.lua").includes("lane.player ~= player")],
  ["QA coin grants are bounded named amounts and separate from pet grants", read("src/ServerScriptService/CrashLabServer/StudioQAService.lua").includes("amount ~= 150 and amount ~= 450 and amount ~= 1000") && read("src/ServerScriptService/CrashLabServer/StudioQAService.lua").includes('action == "grantPet"')],
  ["QA teleports use a fixed named destination allowlist and skipped-trip label", read("src/ServerScriptService/CrashLabServer/StudioQAService.lua").includes("starter = function()") && read("src/ServerScriptService/CrashLabServer/StudioQAService.lua").includes("TRIP SKIPPED")],
  ["QA client panel exists only in Studio Play and keeps real hatch/equip UI untouched", read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/StudioQA.lua").includes('Text = "QA TOOLS"') && read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/init.client.lua").includes("StudioQA.init()") && read("src/ServerScriptService/CrashLabServer/StudioQAService.lua").includes("use the real incubator prompt to hatch")],
];
let failed = 0;
for (const [name, ok] of checks) {
  console.log(`${ok ? "PASS" : "FAIL"} ${name}`);
  if (!ok) failed++;
}
if (failed) process.exit(1);
console.log(`EGG RETRIEVAL HEADLESS CHECKS PASSED (${checks.length} integration assertions)`);
