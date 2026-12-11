// Executes the actual redesigned client entry point against the repository's API-indexed boot harness.
import fs from "node:fs";
import path from "node:path";
import os from "node:os";
import { spawnSync } from "node:child_process";
import { fileURLToPath } from "node:url";
const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..");
const read = (p) => fs.readFileSync(path.join(root, p), "utf8");
const shared = "src/ReplicatedStorage/CrashLab/";
const client = "src/StarterPlayer/StarterPlayerScripts/CrashLabClient/";
const api = JSON.parse(read("tools/roblox-api-index.json"));
function luau(v) {
  if (v === null) return "nil";
  if (Array.isArray(v)) return `{${v.map(luau).join(",")}}`;
  if (typeof v === "object") return `{${Object.entries(v).map(([k, x]) => `[${JSON.stringify(k)}]=${luau(x)}`).join(",")}}`;
  return typeof v === "string" ? JSON.stringify(v) : String(v);
}
const modules = {
  Config: shared + "Config.lua", Remotes: shared + "Remotes.lua", LaunchMath: shared + "LaunchMath.lua",
  TouchInput: client + "TouchInput.lua", PowerSlider: client + "PowerSlider.lua", PetFollower: client + "PetFollower.lua", TutorialState: client + "TutorialState.lua",
  Announcer: client + "Announcer.lua", Cinematics: client + "Cinematics.lua", Effects: client + "Effects.lua",
  Sfx: client + "Sfx.lua", CameraRig: client + "CameraRig.lua", UI: client + "UI.lua",
  StudioQA: client + "StudioQA.lua",
};
const order = Object.keys(modules);
const moduleTable = Object.entries(modules).map(([n, p]) => `[${JSON.stringify(n)}]=[====[${read(p)}]====]`).join(",\n");
const boot = read("tests/boot_env.lua")
  .replace(/^local API = __API_INDEX__\s*$/m, "")
  .replace(/^local CLIENT_SOURCE = __CLIENT_SOURCE__\s*$/m, "")
  .replace(/^local UI_SOURCE = __UI_SOURCE__\s*$/m, "");
const source = `local env=(function()\nlocal API=${luau(api)}\nlocal CLIENT_SOURCE=[====[${read(client + "init.client.lua")}]====]\nlocal UI_SOURCE=[====[${read(client + "UI.lua")}]====]\nlocal MODULE_SOURCES={${moduleTable}}\nlocal MODULE_ORDER={${order.map(JSON.stringify).join(",")}}\n${boot}\nend)()\nlocal result=env.run({touchOnly=true})\nif not result.ok then error("CLIENT BOOT FAILED: "..tostring(result.error),0) end\nlocal UI=env.loadedModules.UI\nassert(UI and type(UI.computeLayout)=="function", "UI layout module did not load")\nlocal TutorialState=env.loadedModules.TutorialState\nlocal tutorialUI=UI.create({})\nlocal caught=TutorialState.fromSnapshot({ready=true,state="Ready",expeditionState="Hub",carriedEggs={},bankedEggs={},hatchedCreatures={},lastTrip={outcome="Captured",eggs={}}},100)\ntutorialUI.setTutorial(caught)\nassert(tutorialUI.tutorialControls.objective.Text==caught.instruction, "rendered UI must show exactly the current caught/retry instruction")\nlocal returned=TutorialState.fromSnapshot({ready=true,state="Ready",expeditionState="Returned",carriedEggs={"starter"},bankedEggs={},hatchedCreatures={}},100)\ntutorialUI.setTutorial(returned)\nassert(tutorialUI.tutorialControls.objective.Text==returned.instruction, "safe-return instruction must replace, not stack with, the prior step")\nassert(not string.find(tutorialUI.tutorialControls.objective.Text,caught.instruction,1,true), "stale retry instruction remained rendered")\ntutorialUI.updateSaveStatus("session",true,false)\nassert(tutorialUI.saveControls.badge.Text=="STUDIO TEST" and string.find(tutorialUI.saveControls.notice.Text,"STUDIO TEST SESSION",1,true), "Studio disposable profile must be labeled clearly")\ntutorialUI.updateSaveStatus("saving",false,true)\nassert(tutorialUI.saveControls.badge.Text=="SAVING" and string.find(tutorialUI.saveControls.notice.Text,"Saving progress",1,true), "saving status must be shown")\ntutorialUI.updateSaveStatus("saved",false,false)\nassert(tutorialUI.saveControls.badge.Text=="SAVED", "saved status must be explicit")\ntutorialUI.updateSaveStatus("failed",false,true)\nassert(tutorialUI.saveControls.badge.Text=="SAVE FAILED" and string.find(tutorialUI.saveControls.notice.Text,"Save failed",1,true), "failed status must never appear as saved")\nprint("PASS rendered tutorial replacement and truthful QA/save status labels")\nlocal function overlaps(a,b) return a.x < b.x+b.w and b.x < a.x+a.w and a.y < b.y+b.h and b.y < a.y+a.h end\nfor _,v in ipairs({{390,844,"phone portrait 390x844"},{800,360,"Galaxy A06 landscape"},{844,390,"iPhone landscape 844x390"},{852,393,"iPhone landscape 852x393"}}) do\n  local w,h,name=v[1],v[2],v[3]\n  local r=UI.computeLayout(w,h,0,16)\n  assert(r.touchOnly==true, name.." must use touch layout")\n  assert(r.menu.h>=42, name.." menu tap row fell below 42px")
  assert(r.menuVertical==false, name.." touch navigation should stay in the compact dock")\n  assert(r.minTap>=42 and r.actH>=40, name.." essential touch targets fell below minimum")\n  assert(r.goal.h>0 and r.goal.y+r.goal.h<=r.aim.y, name.." objective must remain visible and clear the aim panel")\n  assert(not overlaps(r.goal,r.aim), name.." objective overlaps launcher controls")\n  assert(not overlaps(r.aim,r.actions), name.." aim panel overlaps action controls")\n  if r.touchPad then assert(not overlaps(r.touchPad,r.aim) and not overlaps(r.touchPad,r.actions), name.." drag pad overlaps an essential control") end\n  if r.touchSlider then assert(not overlaps(r.touchSlider,r.aim) and not overlaps(r.touchSlider,r.actions), name.." power slider overlaps an essential control") end\n  print("PASS responsive touch layout: "..name.." "..w.."x"..h)\nend\nlocal UIS=env.userInputService\nassert(UIS, "boot harness must expose UserInputService for layout checks")\nUIS.TouchEnabled, UIS.KeyboardEnabled = false, true\nfor _,v in ipairs({{1024,768,"tablet"},{1366,768,"desktop"},{1920,1080,"large desktop"}}) do\n  local w,h,name=v[1],v[2],v[3]\n  local r=UI.computeLayout(w,h,0,58)\n  assert(not r.touchOnly, name.." must retain pointer/keyboard layout")\n  assert(r.goal.h>0 and r.goal.y+r.goal.h<=r.aim.y, name.." objective overlaps launcher controls")\n  assert(not overlaps(r.aim,r.actions), name.." aim panel overlaps action controls")\n  assert(r.menu.h>0 and r.actions.w>0, name.." primary controls must remain present")
  assert(r.menuVertical==true and r.menu.x<r.stats.x, name.." desktop navigation should be a separate left dock")
  assert(math.abs((r.actions.x+r.actions.w/2)-w/2)<=2, name.." desktop actions should be grouped at bottom center")
  assert(math.abs((r.aim.x+r.aim.w/2)-w/2)<=2, name.." desktop aim controls should sit over the action dock")\n  print("PASS responsive desktop/tablet layout: "..name.." "..w.."x"..h)\nend\nprint("CLIENT BOOT PASSED: actual init.client.lua executed")\n`;
const tmp = path.join(os.tmpdir(), `egg_client_boot_${process.pid}.luau`);
fs.writeFileSync(tmp, source);
const result = spawnSync(process.env.LUAU || "/tmp/luausrc/luau", [tmp], { encoding: "utf8" });
if (result.stdout) process.stdout.write(result.stdout);
if (result.stderr) process.stderr.write(result.stderr);
process.exit(result.status ?? 1);
