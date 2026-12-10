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
  TouchInput: client + "TouchInput.lua", PowerSlider: client + "PowerSlider.lua", PetFollower: client + "PetFollower.lua",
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
const source = `local env=(function()\nlocal API=${luau(api)}\nlocal CLIENT_SOURCE=[====[${read(client + "init.client.lua")}]====]\nlocal UI_SOURCE=[====[${read(client + "UI.lua")}]====]\nlocal MODULE_SOURCES={${moduleTable}}\nlocal MODULE_ORDER={${order.map(JSON.stringify).join(",")}}\n${boot}\nend)()\nlocal result=env.run()\nif not result.ok then error("CLIENT BOOT FAILED: "..tostring(result.error),0) end\nprint("CLIENT BOOT PASSED: actual init.client.lua executed")\n`;
const tmp = path.join(os.tmpdir(), `egg_client_boot_${process.pid}.luau`);
fs.writeFileSync(tmp, source);
const result = spawnSync(process.env.LUAU || "/tmp/luausrc/luau", [tmp], { encoding: "utf8" });
if (result.stdout) process.stdout.write(result.stdout);
if (result.stderr) process.stderr.write(result.stderr);
process.exit(result.status ?? 1);
