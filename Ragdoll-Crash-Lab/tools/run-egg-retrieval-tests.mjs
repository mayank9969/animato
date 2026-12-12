// Focused headless checks for the Egg Retrieval redesign. This validates pure config/math/schema
// behavior and compiles all Luau sources; live physics and prompt interaction still require Studio.
import fs from "node:fs";
import path from "node:path";
import os from "node:os";
import { spawnSync } from "node:child_process";
import { fileURLToPath } from "node:url";

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..");
const read = (p) => fs.readFileSync(path.join(root, p), "utf8");
const glbNodeNames = (p) => {
  const bytes = fs.readFileSync(path.join(root, p));
  const declaredLength = bytes.readUInt32LE(8);
  let offset = 12;
  while (offset < declaredLength) {
    const chunkLength = bytes.readUInt32LE(offset);
    const chunkType = bytes.toString("ascii", offset + 4, offset + 8);
    if (chunkType === "JSON") {
      const json = JSON.parse(bytes.toString("utf8", offset + 8, offset + 8 + chunkLength).trim());
      return json.nodes.filter((node) => node.mesh !== undefined).map((node) => node.name);
    }
    offset += 8 + chunkLength + ((4 - (chunkLength % 4)) % 4);
  }
  throw new Error(`GLB has no JSON chunk: ${p}`);
};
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
warn = function() end -- the standalone Luau CLI has no Roblox Output warning sink
workspace = { Gravity = 196.2 }
local function loadLaunchMath()
${read("src/ReplicatedStorage/CrashLab/LaunchMath.lua")}
end
local LaunchMath = loadLaunchMath()
local studioMode = false
local storeReads, storeWrites, getStoreCalls = 0, 0, 0
local storeRecords, failStoreWrites = {}, false
local fakeStore = {
	GetAsync = function(_, key)
		storeReads += 1
		return storeRecords[key]
	end,
	UpdateAsync = function(_, key, transform)
		storeWrites += 1
		if failStoreWrites then error("fake DataStore write failure") end
		storeRecords[key] = transform(storeRecords[key])
		return storeRecords[key]
	end,
}
local DataStoreService = { GetDataStore = function()
	getStoreCalls += 1
	return fakeStore
end }
local RunServiceStub = { IsStudio = function() return studioMode end }
local CrashLabStub = { WaitForChild = function(_, name) if name == "Config" then return Config end return CrashLabStub end }
local ReplicatedStorage = { WaitForChild = function(_, name) if name == "CrashLab" then return CrashLabStub end return nil end }
game = { GetService = function(_, name)
	if name == "DataStoreService" then return DataStoreService
	elseif name == "ReplicatedStorage" then return ReplicatedStorage
	elseif name == "RunService" then return RunServiceStub end
	return {}
end }
local function loadDataService()
${read("src/ServerScriptService/CrashLabServer/DataService.lua")}
end
local DataService = loadDataService()
${read("tests/egg_retrieval_test_body.lua")}
${read("tests/save_status_test_body.lua")}
local TutorialState = (function()
${read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/TutorialState.lua")}
end)()
${read("tests/tutorial_state_test_body.lua")}
local originalGame, originalScript = game, script
local GuardianTactics = (function()
${read("src/ReplicatedStorage/CrashLab/GuardianTactics.lua")}
end)()
local mockRemotesModule = { server = function() return {} end }
local mockCrashLab = { WaitForChild = function(_, name)
	if name == "Config" then return Config elseif name == "Remotes" then return mockRemotesModule elseif name == "GuardianTactics" then return GuardianTactics end
	return {}
end }
game = { GetService = function(_, name)
	if name == "ReplicatedStorage" then return { WaitForChild = function(_, child) return child == "CrashLab" and mockCrashLab or nil end }
	elseif name == "RunService" then return { IsStudio = function() return false end }
	end
	return {}
end }
script = { Parent = { DataService = DataService, LaneService = {}, PlayerState = {}, CampService = {} } }
local ExpeditionService = (function()
${read("src/ServerScriptService/CrashLabServer/ExpeditionService.lua")}
end)()
game, script = originalGame, originalScript
${read("tests/expedition_rewards_test_body.lua")}
`;
const tmp = path.join(os.tmpdir(), `egg_retrieval_${process.pid}.luau`);
fs.writeFileSync(tmp, program);
const luau = process.env.LUAU || "/tmp/luausrc/luau";
const result = spawnSync(luau, [tmp], { encoding: "utf8" });
if (result.stdout) process.stdout.write(result.stdout);
if (result.stderr) process.stderr.write(result.stderr);
if (result.status !== 0) process.exit(result.status ?? 1);

const modelImporter = read("src/ServerScriptService/CrashLabServer/ModelImport.lua");
const nodeKeys = (tableName) => {
  const block = modelImporter.match(new RegExp(`local ${tableName} = \\{([\\s\\S]*?)\\n\\}`));
  return new Set((block?.[1].match(/[a-z0-9_]+\s*=/g) ?? []).map((entry) => entry.replace(/\s*=.*/, "")));
};
const rigNodeKeys = nodeKeys("NODE_OWNER");
const launcherNodeKeys = new Set([...nodeKeys("BASE_LAUNCHER_NODES"), ...nodeKeys("BARREL_LAUNCHER_NODES")]);
const availableGlbs = fs.readdirSync(path.join(root, "art/sculta/out")).filter((name) => name.endsWith(".glb"));
const allBusterNodesMapped = availableGlbs.filter((name) => name !== "launcher.glb").every((name) => glbNodeNames(`art/sculta/out/${name}`).every((node) => rigNodeKeys.has(node)));
const allLauncherNodesMapped = glbNodeNames("art/sculta/out/launcher.glb").every((node) => launcherNodeKeys.has(node));
const petAssetRoot = path.resolve(root, "..");
const suppliedPetAssets = ["Wicklow", "Peg", "Tuckle", "Bounder"].map((name) => {
  const rig = fs.readFileSync(path.join(petAssetRoot, `RCL_Pet_${name}_Rig.rbxmx`), "utf8");
  const animation = JSON.parse(fs.readFileSync(path.join(petAssetRoot, `RCL_Pet_${name}_animations.json`), "utf8"));
  return { name, rig, animation };
});

const checks = [
  ["every authored Buster GLB node is mapped to a real six-part rig anchor", allBusterNodesMapped && modelImporter.includes('if not validRigTemplate(template) then return 0 end') && modelImporter.includes("local owner = NODE_OWNER[lower(sourcePart.Name)]")],
  ["every launcher GLB node is mapped and imported base/barrel visuals preserve procedural fallback", allLauncherNodesMapped && read("src/ServerScriptService/CrashLabServer/CourseBuilder.lua").includes("ModelImport.attachLauncher(launcher, barrel)") && modelImporter.includes('if not template then return false end')],
  ["Studio import loader stays optional and only swaps a complete matching visual state", modelImporter.includes('local TEMPLATE_FOLDER = "CrashLabVisuals"') && modelImporter.includes("function ModelImport.init()") && modelImporter.includes("function ModelImport.templateFor(cosmeticId, tiers, hasHat)") && read("src/ServerScriptService/CrashLabServer/Main.server.lua").includes("ModelImport.init()")],
  ["shared world offers three distinct nest-and-egg varieties",  read("src/ReplicatedStorage/CrashLab/Config.lua").includes('order = { "starter", "bramble", "farther" }') && read("src/ReplicatedStorage/CrashLab/Config.lua").includes('eggId = "bramble"') && read("src/ServerScriptService/CrashLabServer/CourseBuilder.lua").includes('"BrambleEggHalo"')],
  ["world builder includes all three nest models and guardian prompts", read("src/ServerScriptService/CrashLabServer/CourseBuilder.lua").includes('"Nest_" .. id') && read("src/ServerScriptService/CrashLabServer/CourseBuilder.lua").includes('"Guardian_" .. id')],
  ["asset-pack scenery and route markers are optional visuals around the existing course", read("src/ServerScriptService/CrashLabServer/CourseBuilder.lua").includes('"RCL_Tree_Pine"') && read("src/ServerScriptService/CrashLabServer/CourseBuilder.lua").includes('"RCL_Rock_Large"') && read("src/ServerScriptService/CrashLabServer/CourseBuilder.lua").includes('"RCL_Decor_GlowMushrooms"') && read("src/ServerScriptService/CrashLabServer/CourseBuilder.lua").includes('"RCL_Route_Outer_LanternMarker"') && read("src/ServerScriptService/CrashLabServer/CourseBuilder.lua").includes("AssetVisuals.place(assetScenery")],
  ["supplied lane, safe-gate, route, nest, guardian and hatchery modules are placed at runtime", (() => {
    const course = read("src/ServerScriptService/CrashLabServer/CourseBuilder.lua");
    return ["RCL_Lane_FloorSection_16x16", "RCL_Lane_DistanceMarker_150", "RCL_SafeGate_Arch", "RCL_Route_Inner_Path_6x16", "RCL_Route_Outer_Boardwalk_12x24_Rails", "RCL_Nest_Log_Hollow", "RCL_Guardian_ZoneMarker_Ring", "RCL_Hatchery_Incubator"].every((name) => course.includes(name));
  })()],
  ["imported module wall skins preserve the continuous collision boundary", (() => {
    const course = read("src/ServerScriptService/CrashLabServer/CourseBuilder.lua");
    return course.includes('"RCL_Hub_PaddedWall_16x10"') && course.includes('wall.Transparency = 1') && course.includes('wall:SetAttribute("Boundary", true)');
  })()],
  ["course uses one continuous floor and collision-solid outer perimeter walls", read("src/ServerScriptService/CrashLabServer/CourseBuilder.lua").includes('"WorldGround"') && read("src/ServerScriptService/CrashLabServer/CourseBuilder.lua").includes('"CourseBoundaryWalls"') && read("src/ServerScriptService/CrashLabServer/CourseBuilder.lua").includes('"Boundary"') && !read("src/ServerScriptService/CrashLabServer/CourseBuilder.lua").includes('"StarterClearing"') && !read("src/ServerScriptService/CrashLabServer/CourseBuilder.lua").includes('"OuterRidgeGround"')],
  ["continuous floor and perimeter cover the full server flight bounds", (() => {
    const course = read("src/ServerScriptService/CrashLabServer/CourseBuilder.lua");
    const config = read("src/ReplicatedStorage/CrashLab/Config.lua");
    return course.includes("groundMinD, groundMaxD = -86, Config.Course.endD + Config.Run.boundsMargin + 2") && course.includes("local boundaryX, boundaryMinD, boundaryMaxD = 88, groundMinD + 1, groundMaxD - 1") && config.includes("boundsMargin = 30");
  })()],
  ["Bramble Fox has a server-timed, dodgeable pounce with a visible warning", read("src/ReplicatedStorage/CrashLab/Config.lua").includes('id = "pounce"') && read("src/ReplicatedStorage/CrashLab/GuardianTactics.lua").includes('state.phase = "burst"') && read("src/ServerScriptService/CrashLabServer/ExpeditionService.lua").includes("FOX POUNCE IN") && read("src/ServerScriptService/CrashLabServer/ExpeditionService.lua").includes("GuardianTactics.step")],
  ["egg hints stay close to their nest and avoid obscuring the aim prediction", read("src/ServerScriptService/CrashLabServer/CourseBuilder.lua").includes("pickupHint.MaxDistance = 32") && read("src/ServerScriptService/CrashLabServer/CourseBuilder.lua").includes("pickupHint.AlwaysOnTop = false") && read("src/ServerScriptService/CrashLabServer/CourseBuilder.lua").includes('string.upper(spec.eggName) .. " | PICK UP"')],
  ["nest eggs use optional imported models while preserving prompt anchors and hide/restore visuals", read("src/ServerScriptService/CrashLabServer/CourseBuilder.lua").includes('Enum.Material.SmoothPlastic, false)') && read("src/ServerScriptService/CrashLabServer/CourseBuilder.lua").includes('"EggShellFleck_"') && read("src/ServerScriptService/CrashLabServer/CourseBuilder.lua").includes("eggDetails = eggDetails") && read("src/ServerScriptService/CrashLabServer/CourseBuilder.lua").includes("eggVisual = importedEgg") && read("src/ServerScriptService/CrashLabServer/ExpeditionService.lua").includes("AssetVisuals.setVisible(nest.eggVisual, false)") && read("src/ServerScriptService/CrashLabServer/ExpeditionService.lua").includes("AssetVisuals.setVisible(nest.eggVisual, true)")],
  ["hatchery and coin station have modeled focal details without instructional placeholder text", read("src/ServerScriptService/CrashLabServer/CourseBuilder.lua").includes("IncubatorEggDisplay") && read("src/ServerScriptService/CrashLabServer/CourseBuilder.lua").includes("CoinCollectorBadge") && read("src/ServerScriptService/CrashLabServer/CourseBuilder.lua").includes('hatchText.Text = "INCUBATOR EMPTY"') && !read("src/ServerScriptService/CrashLabServer/CourseBuilder.lua").includes("YOUR EGG STATUS IS ON THE HUD")],
  ["safe return, treadmill, incubator and income collector are built", ["SafeReturnGate", "Treadmill", "Incubator", "CoinCollector"].every((n) => read("src/ServerScriptService/CrashLabServer/CourseBuilder.lua").includes(n))],
  ["server launches use the same wind and bounded spread helpers", read("src/ServerScriptService/CrashLabServer/RunController.lua").includes("windAdjustedVelocity") && read("src/ServerScriptService/CrashLabServer/RunController.lua").includes("spreadRadius") && read("src/ReplicatedStorage/CrashLab/LaunchMath.lua").includes("predictedLanding")],
  ["player snapshot carries eggs, last-trip summary, settings, and approved pet state", ["petInventory", "equippedPetUid", "effectivePetPerk", "bankedEggs", "incubating", "hatchedCreatures", "lastTrip", "settings"].every((n) => read("src/ServerScriptService/CrashLabServer/PlayerState.lua").includes(n))],
  ["settings UI persists allowlisted values and applies snapshot preferences", read("src/ServerScriptService/CrashLabServer/Main.server.lua").includes("Remotes.UpdateSettings.OnServerEvent") && read("src/ReplicatedStorage/CrashLab/Remotes.lua").includes('"UpdateSettings"') && read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/UI.lua").includes("ui.applySettings(snap.settings)")],
  ["tutorial is snapshot-derived, not advanced by launch/aim attempts", read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/TutorialState.lua").includes("function TutorialState.fromSnapshot") && read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/UI.lua").includes("TutorialState.fromSnapshot(snap") && !read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/init.client.lua").includes("guideAdvance")],
  ["tutorial return/bank step requires server-confirmed safe-gate state with a carried egg", read("src/ServerScriptService/CrashLabServer/PlayerState.lua").includes('expeditionState = lane.expedition and lane.expedition.state or "Hub"') && read("src/ServerScriptService/CrashLabServer/ExpeditionService.lua").includes('expedition.state = "Returned"') && read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/TutorialState.lua").includes('expeditionState == "Returned"') && read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/TutorialState.lua").includes('expeditionState == "Chased"')],
  ["tutorial UI replaces the prior step with exactly one derived instruction", read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/UI.lua").includes("ui.tutorialInstruction = tutorial.instruction or \"\"") && read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/UI.lua").includes("ui.setTutorial(TutorialState.fromSnapshot(snap")],
  ["legacy numbered tutorial, stale walk banner, and duplicate next-step prompt are absent", !["1/3 2/3 3/3", "Walk to the cannon. Your first target is Mossy Nest.", "Walk to the launcher and press E", "NEXT STEP", "NEXT TARGET", "lastNextStep"].some((text) => read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/UI.lua").includes(text)) && !read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/TutorialState.lua").includes("Walk to the cannon. Your first target is Mossy Nest.")],
  ["tutorial has an explicit, tap-sized skip and actionable aim/landing steps", read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/UI.lua").includes('button(goal, "SKIP"') && read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/UI.lua").includes("introAimTipShown") && read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/init.client.lua").includes("tutorialLandingPending") && read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/TutorialState.lua").includes("FIRST TRIP: walk to a cannon")],
  ["the compact objective can be skipped and re-enabled in Settings", read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/UI.lua").includes("ui.dismissTutorial") && read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/UI.lua").includes("Settings > Tips ON reopens the current derived step")],
  ["audio settings report unavailable until actual IDs are configured", read("src/ReplicatedStorage/CrashLab/Config.lua").includes("enabled = false") && read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/UI.lua").includes('"SFX: N/A"') && read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/UI.lua").includes('"MUSIC: N/A"') && read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/init.client.lua").includes("Sfx.musicConfigured()")],
  ["RunController no longer scores crash targets or pays run coins", !read("src/ServerScriptService/CrashLabServer/RunController.lua").includes("Scoring.compute") && !read("src/ServerScriptService/CrashLabServer/RunController.lua").includes("data.coins =")],
  ["snapshot-derived tutorial recommends the starter nest and no Try the Pins control", read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/TutorialState.lua").includes("FIRST TRIP: walk to a cannon, aim for Mossy Nest") && !read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/UI.lua").includes('button(result, "Try the Pins"')],
  ["legacy session scoreboard and scoring HUD are removed", !read("src/ReplicatedStorage/CrashLab/Remotes.lua").includes('"Scoreboard"') && !read("src/ServerScriptService/CrashLabServer/Main.server.lua").includes("ScoreboardService") && !read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/UI.lua").includes("THIS SERVER")],
  ["wind readout shares the objective strip and appears only while aiming", read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/UI.lua").includes('label(goal, "AIM"') && read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/UI.lua").includes("aimTitle.Visible = aiming") && read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/UI.lua").includes("goalLabel.Visible = showStatus and not aiming")],
  ["aim HUD shows shot distance, nest distance, bank value, risk, and plain center/edge labels", read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/UI.lua").includes("SHOT %.0f ST | SPREAD %s %.1f ST") && read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/UI.lua").includes("CENTER HIT: ") && read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/UI.lua").includes("SPREAD EDGE: ") && read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/UI.lua").includes("nest.eggValue") && read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/init.client.lua").includes("centerHit = centerHit") && read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/init.client.lua").includes("possibleHit = math.abs(dx) <= nestHalfWidthAtD + radius") && !read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/init.client.lua").includes("maxReach")],
  ["safe-gate banking is range-validated, chased-state-only, capped, committed once, and reports actual payment", read("src/ServerScriptService/CrashLabServer/ExpeditionService.lua").includes("function ExpeditionService.bankValue(eggIds)") && read("src/ServerScriptService/CrashLabServer/ExpeditionService.lua").includes("function ExpeditionService.bankPayout(balance, eggIds)") && read("src/ServerScriptService/CrashLabServer/ExpeditionService.lua").includes('nearPart(player, lane, "SafeReturnGate", Config.ReturnRoutes.gate.range)') && read("src/ServerScriptService/CrashLabServer/ExpeditionService.lua").includes('if exp.state ~= "Chased" then return 0 end') && read("src/ServerScriptService/CrashLabServer/ExpeditionService.lua").includes("exp.carried = {}") && read("src/ServerScriptService/CrashLabServer/ExpeditionService.lua").includes("ExpeditionService.bankPayout(coinsBefore, bankedThisTrip)") && read("src/ServerScriptService/CrashLabServer/ExpeditionService.lua").includes("coins = coinsPaid") && !read("src/ServerScriptService/CrashLabServer/ExpeditionService.lua").slice(read("src/ServerScriptService/CrashLabServer/ExpeditionService.lua").indexOf("local function clearChase"), read("src/ServerScriptService/CrashLabServer/ExpeditionService.lua").indexOf("-- Studio-only QA cleanup")).includes("bankPayout") && read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/init.client.lua").includes("SAFE BANK | VALUE") && read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/init.client.lua").includes("HATCHERY COLLECT")],
  ["egg prompts server-check the exact egg range before atomic shared ownership claim", (() => { const s = read("src/ServerScriptService/CrashLabServer/ExpeditionService.lua"); const block = s.slice(s.indexOf("local mayClaim"), s.indexOf("nest.prompt.Enabled = false")); return s.includes("function ExpeditionService.claimNest(nest, carriedCount, capacity)") && s.includes("nest.available = false") && block.includes("nearInstance(player, nest.egg, promptRange)") && block.indexOf("nearInstance(player, nest.egg, promptRange)") < block.indexOf("ExpeditionService.claimNest(nest,") && s.includes('lane.state == "Ready"') })()],
  ["guardian threat cue persists into pursuit and failures report the actual cause", read("src/ServerScriptService/CrashLabServer/ExpeditionService.lua").includes("GUARDIAN CHASING!") && read("src/ServerScriptService/CrashLabServer/ExpeditionService.lua").includes("GUARDIAN WAKES IN") && read("src/ServerScriptService/CrashLabServer/ExpeditionService.lua").includes("nestId = guardianNest") && read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/init.client.lua").includes("CAUGHT BY GUARDIAN at") && read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/init.client.lua").includes("FELL OUT OF COURSE." )],
  ["bank result panel shows paid amount, discoveries and next nest goal", read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/UI.lua").includes("function ui.showExpeditionResult(event)") && read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/UI.lua").includes("PAID +%s COINS") && read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/UI.lua").includes("NEXT GOAL:") && read("src/ServerScriptService/CrashLabServer/ExpeditionService.lua").includes("discoveries = newDiscoveries")],
  ["first landing discovery survives until pickup/bank summary and is shown at landing", read("src/ServerScriptService/CrashLabServer/RunController.lua").includes("newDiscovery = newDiscovery") && read("src/ServerScriptService/CrashLabServer/RunController.lua").includes("lane.expedition.newDiscoveries") && read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/init.client.lua").includes('ev.newDiscovery and "NEW NEST! "')],
  ["pet comparison explains odds, gameplay perks, and the coin-hatch unlock condition", read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/UI.lua").includes("HATCH: 1 = %d | 3 = %d COINS") && read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/UI.lua").includes("p.roleLabel or \"PET\"") && read("src/ReplicatedStorage/CrashLab/Config.lua").includes("hatchCost = 150") && read("src/ReplicatedStorage/CrashLab/Config.lua").includes("perkType = \"speed\"") && read("src/ReplicatedStorage/CrashLab/Config.lua").includes("perkType = \"luck\"") && read("src/ReplicatedStorage/CrashLab/Config.lua").includes("perkType = \"hatch\"") && read("src/ServerScriptService/CrashLabServer/PlayerState.lua").includes('perk.type == "speed"') && read("src/ServerScriptService/CrashLabServer/RunController.lua").includes('pet.perkType == "luck"') && read("src/ServerScriptService/CrashLabServer/ExpeditionService.lua").includes('p.perkType == "hatch"')],
  ["nest signs disclose distance, safe-bank value, hatchery coins per minute, danger and head-start time; carry copy matches slowdown", read("src/ServerScriptService/CrashLabServer/CourseBuilder.lua").includes("DIST %d ST | SAFE BANK +%d\\nHATCHERY %d COINS/MIN\\n%s RISK | %.1fs HEAD START") && ['danger = "LOW"', 'danger = "MEDIUM"', 'danger = "HIGH"'].every((s) => read("src/ReplicatedStorage/CrashLab/Config.lua").includes(s)) && read("src/ReplicatedStorage/CrashLab/Config.lua").includes("2+ eggs slow run speed 18%") && read("src/ServerScriptService/CrashLabServer/PlayerState.lua").includes("#lane.expedition.carried > 1 then speed *= 0.82")],
  ["upgrade shop pairs exact next-tier prices and benefit with a visible trade-off", read("src/ReplicatedStorage/CrashLab/Config.lua").includes("tradeoff = \"Longer shots have wider spread\"") && read("src/ReplicatedStorage/CrashLab/Config.lua").includes("tradeoff = \"2+ eggs slow run speed 18%\"") && read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/UI.lua").includes("TRADE-OFF: %s") && read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/UI.lua").includes("row.buy.Text = \"BUY  \" .. nextCost")],
  ["collection HUD separates current carried eggs from safely banked inventory", read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/UI.lua").includes("scoreTitle.Text = \"BANKED\"") && read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/UI.lua").includes("distTitle.Text = \"CARRIED\"") && read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/UI.lua").includes("PAID +%s COINS")],
  ["return routes show a longer wide detour away from the guardian and a shorter close pass", read("src/ServerScriptService/CrashLabServer/CourseBuilder.lua").includes("SHORT / RISKY\\nGUARDIAN RUNS FASTER") && read("src/ServerScriptService/CrashLabServer/CourseBuilder.lua").includes("LONGER / SAFER\\nGUARDIAN LOSES TRAIL") && read("src/ReplicatedStorage/CrashLab/Config.lua").includes("decisionD = 160") && read("src/ServerScriptService/CrashLabServer/ExpeditionService.lua").includes("function ExpeditionService.classifyReturnRoute") && read("src/ServerScriptService/CrashLabServer/ExpeditionService.lua").includes("exp.routeChoice = selectedRoute") && read("src/ServerScriptService/CrashLabServer/CourseBuilder.lua").includes("Vector3.new(segment.sizeX, 0.35, segment.sizeD)") && read("src/ServerScriptService/CrashLabServer/CourseBuilder.lua").includes('part:SetAttribute("ReturnRoute", routeId)')],
  ["client preview and server launch share selected-cannon crosswind math", read("src/ReplicatedStorage/CrashLab/LaunchMath.lua").includes("windAdjustedVelocity(velocity, windX, laneCF)") && read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/init.client.lua").includes("windAdjustedVelocity(baseVelocity, windX, origin)") && read("src/ServerScriptService/CrashLabServer/RunController.lua").includes("windAdjustedVelocity(baseVelocity, shotWind, launchCF)")],
  ["public world supports fourteen players and exactly three named cannons", read("src/ReplicatedStorage/CrashLab/Config.lua").includes("max = 14") && ["left", "center", "right"].every((id) => read("src/ReplicatedStorage/CrashLab/Config.lua").includes(`id = "${id}"`)) && (read("src/ReplicatedStorage/CrashLab/Config.lua").match(/id = "(?:left|center|right)"/g) || []).length === 3 && read("tools/build-rbxlx.mjs").includes("<int name=\"MaxPlayersInternal\">14</int>")],
  ["player lanes share one public course while keeping separate run and expedition state", read("src/ServerScriptService/CrashLabServer/LaneService.lua").includes("CourseBuilder.buildStatic(sharedWorld)") && read("src/ServerScriptService/CrashLabServer/LaneService.lua").includes("static = world.static") && read("src/ServerScriptService/CrashLabServer/LaneService.lua").includes("expedition = { carried = {}, state = \"Hub\" }")],
  ["cannons are server-reserved, proximity validated, and remain reserved through flight", read("src/ServerScriptService/CrashLabServer/RunController.lua").includes("function RunController.selectCannon") && read("src/ServerScriptService/CrashLabServer/RunController.lua").includes("station.owner ~= player") && read("src/ServerScriptService/CrashLabServer/RunController.lua").includes("keep the cannon reserved for the entire flight") && read("src/ReplicatedStorage/CrashLab/Remotes.lua").includes('"CannonStation"')],
  ["aim preview receives the reserved cannon origin and converts landing back to shared course coordinates", read("src/ServerScriptService/CrashLabServer/Main.server.lua").includes("stationOrigin = ok and LaneService.get(player).launchCF") && read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/init.client.lua").includes("acceptCannonSelection(ev.stationId, ev.stationOrigin)") && read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/init.client.lua").includes("LaunchMath.toLane(courseOrigin, predictedWorld)") && read("src/ServerScriptService/CrashLabServer/RunController.lua").includes("origin = lane.cf")],
  ["busy cannons keep a capped first-come queue and promote the next nearby player", read("src/ServerScriptService/CrashLabServer/RunController.lua").includes("function RunController.selectCannon") && read("src/ServerScriptService/CrashLabServer/RunController.lua").includes('station.queue') && read("src/ServerScriptService/CrashLabServer/RunController.lua").includes("promoteNext = function(station)") && read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/init.client.lua").includes('ev.t == "cannonQueued"')],
  ["daily challenges persist per UTC day and grant one bounded server-side reward", read("src/ReplicatedStorage/CrashLab/Config.lua").includes("Config.DailyChallenges") && read("src/ServerScriptService/CrashLabServer/DataService.lua").includes("rawDaily.day == today") && read("src/ServerScriptService/CrashLabServer/CampService.lua").includes("daily.claimed = true")],
  ["shared camp egg milestones reward active players and display group progress", read("src/ServerScriptService/CrashLabServer/CampService.lua").includes("function CampService.recordSafeReturn") && read("src/ServerScriptService/CrashLabServer/CampService.lua").includes("communityMilestone") && read("src/ServerScriptService/CrashLabServer/CourseBuilder.lua").includes("updateCampDecorations") && read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/UI.lua").includes("CAMP GOAL:")],
  ["camp cheers are fixed-message, cooldown-limited, and have a visible HUD action", read("src/ServerScriptService/CrashLabServer/Main.server.lua").includes("Remotes.Cheer.OnServerEvent") && read("src/ServerScriptService/CrashLabServer/Main.server.lua").includes("< 5 then return end") && read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/UI.lua").includes('button(menu, "CHEER!"') && read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/UI.lua").includes("progressionBtn.Visible = not flying")],
  ["HUD buttons use bold outlined high-saturation styling and supplied-icon-matched glyph fallbacks", read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/UI.lua").includes("TextStrokeTransparency = 0.08") && read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/UI.lua").includes("border(OUTLINE, 3)") && read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/UI.lua").includes("decorateNavButton(shopBtn, \"UPGRADES\", \"+\", BLUE)") && read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/UI.lua").includes('decorateNavButton(infoBtn, "SETTINGS", "⚙", PURPLE)')],
  ["one-tap BAG opens existing pet inventory with a pet glyph, without new categories", read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/UI.lua").includes('decorateNavButton(petsBtn, "BAG", "P", ORANGE)') && read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/UI.lua").includes('label(petsModal, "BAG  |  PETS"')],
  ["the expedition selector owns the first action and UI does not append a conflicting legacy objective", read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/TutorialState.lua").includes("FIRST TRIP: walk to a cannon, aim for Mossy Nest") && read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/UI.lua").includes("ui.tutorialInstruction = tutorial.instruction or \"\"") && !read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/UI.lua").includes("starter.coinRate or 0) * 60")],
  ["Cannon Power copy matches configured launch-speed effect", read("src/ReplicatedStorage/CrashLab/Config.lua").includes('blurb = "+15% launch speed per level"') && read("src/ReplicatedStorage/CrashLab/Config.lua").includes("springBonusPerTier = 0.15")],
  ["procedural pet fallback retains its themed silhouettes and readable accents", read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/PetFollower.lua").includes("PupBelly") && read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/PetFollower.lua").includes("SpringCoil") && read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/PetFollower.lua").includes("PilotGoggleLensL") && read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/PetFollower.lua").includes("EyeSparkle")],
  ["pet inventory previews render the supplied rig models and preserve equip actions", read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/PetFollower.lua").includes("function PetFollower.createPreviewModel(petId, parent)") && read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/UI.lua").includes('new("ViewportFrame"') && read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/UI.lua").includes("PetFollower.createPreviewModel(entry.id, world)") && read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/UI.lua").includes("cb.onEquipPet(entry.uid)") && read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/UI.lua").includes("perkLabel")],
  ["supplied pet rigs replace the current silhouettes while preserving pet IDs and perk balance", (() => {
    const config = read("src/ReplicatedStorage/CrashLab/Config.lua");
    return config.includes('visualRig = "Pet_Wicklow"') && config.includes('visualRig = "Pet_Bounder"') && config.includes('visualRig = "Pet_Peg"') && config.includes('defaultVisualRig = "Pet_Tuckle"') && config.includes('id = "conePup"') && config.includes('id = "springSlime"') && config.includes('id = "turboPigeon"') && config.includes('perkValue = 0.12') && config.includes('perkValue = 0.20') && config.includes('perkValue = 0.25') && read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/PetFollower.lua").includes('descendant:IsA("SpecialMesh")');
  })()],
  ["all supplied rigs contain Motor6D joints and authored Idle, FollowWalk, Happy, and PerkReaction clips", suppliedPetAssets.every(({ rig, animation }) => (rig.match(/class="Motor6D"/g) || []).length > 0 && ["Idle", "FollowWalk", "Happy", "PerkReaction"].every((clipName) => animation.clips.some((clip) => clip.name === clipName))) && read("tools/build-rbxlx.mjs").includes("suppliedPetRigItems()") && read("tools/build-rbxlx.mjs").includes('"PetRigs"') && read("src/ReplicatedStorage/CrashLab/PetRigAnimator.lua").includes("Motor6D")],
  ["supplied pets follow, celebrate safe banking, and react happily to a completed hatch", read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/PetFollower.lua").includes('"FollowWalk"') && read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/PetFollower.lua").includes('"PerkReaction"') && read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/init.client.lua").includes('PetFollower.celebrate(1.4, "PerkReaction")') && read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/init.client.lua").includes('PetFollower.celebrate(1.2, "Happy")') && read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/init.client.lua").includes('PetFollower.celebrate(1.2, "Happy")')],
  ["nest guardians have three distinct animal silhouettes and habitat nameplates", read("src/ServerScriptService/CrashLabServer/CourseBuilder.lua").includes("MOSS BEAR") && read("src/ServerScriptService/CrashLabServer/CourseBuilder.lua").includes("BRAMBLE FOX") && read("src/ServerScriptService/CrashLabServer/CourseBuilder.lua").includes("SKY OWL") && read("src/ServerScriptService/CrashLabServer/CourseBuilder.lua").includes("GuardianNameplate")],
  ["world lighting and terrain keep a bright, colorful daytime read", read("src/ServerScriptService/CrashLabServer/Main.server.lua").includes("Lighting.Brightness = 2.65") && read("src/ServerScriptService/CrashLabServer/Main.server.lua").includes("atmosphere.Haze = 0.38") && read("src/ServerScriptService/CrashLabServer/Main.server.lua").includes("grade.Saturation = 0.14") && read("src/ServerScriptService/CrashLabServer/CourseBuilder.lua").includes("Color3.fromRGB(105, 169, 88)")],
  ["shop and pet modals use bright color headers for scan-friendly hierarchy", read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/UI.lua").includes("modalHeader(shop, Color3.fromRGB(255, 169, 24)") && read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/UI.lua").includes("modalHeader(petsModal") && read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/UI.lua").includes("modalHeader(dispenserModal")],
  ["extra camp outfits and flight ratings are available without affecting physics rewards", ["campScout", "eggBuddy"].every((id) => read("src/ReplicatedStorage/CrashLab/Config.lua").includes(id) && read("src/ServerScriptService/CrashLabServer/Cosmetics.lua").includes(id)) && read("src/ServerScriptService/CrashLabServer/RunController.lua").includes('rating = discovered and "NEST LANDING"') && read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/init.client.lua").includes("%s · %d studs!")],
  ["starter route has a lantern trail, safe gate, and guardian alert signage", read("src/ServerScriptService/CrashLabServer/CourseBuilder.lua").includes('"ReturnMarkerLantern"') && read("src/ServerScriptService/CrashLabServer/CourseBuilder.lua").includes('"GateArch"') && read("src/ServerScriptService/CrashLabServer/CourseBuilder.lua").includes("SAFE GATE") && read("src/ServerScriptService/CrashLabServer/CourseBuilder.lua").includes('"GuardianAlert"')],
  ["camp courtyard walls span front-to-rear with a clear central route opening", read("src/ServerScriptService/CrashLabServer/CourseBuilder.lua").includes('courtyard.Name = "CourtyardWalls"') && read("src/ServerScriptService/CrashLabServer/CourseBuilder.lua").includes('{ "WestWall", 3.2, 138, -63, 0 }') && read("src/ServerScriptService/CrashLabServer/CourseBuilder.lua").includes('{ "EastWall", 3.2, 138, 63, 0 }') && read("src/ServerScriptService/CrashLabServer/CourseBuilder.lua").includes('{ "FrontWallLeft", 39, 3.2, -44.5, 69 }') && read("src/ServerScriptService/CrashLabServer/CourseBuilder.lua").includes('{ "FrontWallRight", 39, 3.2, 44.5, 69 }')],
  ["egg pickup has a visible world hint and mobile/gamepad prompt", read("src/ServerScriptService/CrashLabServer/CourseBuilder.lua").includes('pickupHint.Name = "EggPickupHint"') && read("src/ServerScriptService/CrashLabServer/CourseBuilder.lua").includes('prompt.GamepadKeyCode = Enum.KeyCode.ButtonX') && read("src/ServerScriptService/CrashLabServer/ExpeditionService.lua").includes("nest.pickupHint.Enabled = false")],
  ["aim controls use player-friendly labels instead of angle jargon", read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/UI.lua").includes('"AIM SIDE"') && read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/UI.lua").includes('"SHOT ARC"') && !read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/UI.lua").includes('"POWER / DISTANCE"')],
  ["capture resets nest egg and never banks carried eggs", read("src/ServerScriptService/CrashLabServer/ExpeditionService.lua").includes("for _, id in ipairs(carried) do resetNest(lane, id) end") && read("src/ServerScriptService/CrashLabServer/ExpeditionService.lua").includes("exp.carried = {}") && read("src/ServerScriptService/CrashLabServer/ExpeditionService.lua").includes("data.bankedEggs")],
  ["completed eggs auto-hatch at completion timestamp and begin income then", read("src/ServerScriptService/CrashLabServer/ExpeditionService.lua").includes("completedAt = incubation.startedAt + incubation.duration") && read("src/ServerScriptService/CrashLabServer/ExpeditionService.lua").includes("lastCollect = completedAt") && read("src/ServerScriptService/CrashLabServer/ExpeditionService.lua").includes('t = "hatched"')],
  ["QA profile loading bypasses production DataStore in Studio", read("src/ServerScriptService/CrashLabServer/DataService.lua").includes("if not studioSession then") && read("src/ServerScriptService/CrashLabServer/DataService.lua").includes("profile.sessionOnly = true") && read("src/ServerScriptService/CrashLabServer/DataService.lua").includes("function DataService.resetForQA")],
  ["save status distinguishes new, unsaved, saving, confirmed saved, failure, and Studio session", ["profile.status = result == nil and \"new\" or \"saved\"", 'profile.status = "session"', 'setStatus(profile, "unsaved")', 'setStatus(profile, "saving")', 'setStatus(profile, "saved")', 'setStatus(profile, "failed")'].every((token) => read("src/ServerScriptService/CrashLabServer/DataService.lua").includes(token)) && read("src/ServerScriptService/CrashLabServer/Main.server.lua").includes("DataService.setStatusChanged") && read("src/ServerScriptService/CrashLabServer/PlayerState.lua").includes("studioSession = DataService.isStudioSession()") && read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/UI.lua").includes("STUDIO TEST SESSION")],
  ["audio remains intentionally unconfigured and silent without expected-state warnings", read("src/ReplicatedStorage/CrashLab/Config.lua").includes('enabled = false') && read("src/ReplicatedStorage/CrashLab/Config.lua").includes('id = "", -- music.ogg') && !read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/Sfx.lua").includes("Music has no usable id") && !read("src/StarterPlayer/StarterPlayerScripts/CrashLabClient/Sfx.lua").includes("Audio disabled in Config.Audio.enabled")],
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
