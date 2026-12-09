--!nocheck
-- studio-audio-check.luau - run this from the Studio COMMAND BAR with the place open.
--
-- It answers the only question that matters after an audio change: "which cues can this place
-- actually play right now, and where would I hear them?" It does not upload anything, does not
-- change Config, and does not touch the account or save data.
--
-- HOW TO USE
--   1. Open RagdollCrashLab.rbxlx in Studio.
--   2. View > Command Bar, paste this whole file, press Enter.
--   3. Read the output. It prints one line per cue:
--        OK      launch -> rbxassetid://123456  (blast.ogg)
--        MISSING launch -> ""                            (blast.ogg)
--   4. If everything says MISSING, that is the expected state today: the .ogg files exist in
--      the repository but have not been uploaded. Upload them and fill Config.Audio.sfx.
--
-- WHAT IT CANNOT TELL YOU
--   Whether a sound is *audible*. That needs a playtest (F5 / Test > Play). This script only
--   reports configuration, and it says so rather than pretending.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local crashLab = ReplicatedStorage:FindFirstChild("CrashLab")
local config = crashLab and crashLab:FindFirstChild("Config")
if not config then
	warn("[audio-check] ReplicatedStorage.CrashLab.Config not found. Is the place built?")
	return
end

local Config = require(config)
local A = Config.Audio
if type(A) ~= "table" then
	warn("[audio-check] Config.Audio is missing or not a table.")
	return
end

-- key -> the file in assets/audio/ that is supposed to fill it
local EXPECTED = {
	{ "launch", "blast.ogg" },
	{ "hiss", "hiss.ogg" },
	{ "crateHit", "crate.ogg" },
	{ "pinHit", "pin.ogg" },
	{ "signBreak", "sign.ogg" },
	{ "bodyFall", "thud.ogg" },
	{ "landing", "thud.ogg" },
	{ "streamerFly", "whistle.ogg" },
	{ "coinTally", "coins.ogg" },
	{ "missThud", "thud.ogg" },
	{ "uiClick", "click.ogg" },
	{ "upgrade", "upgrade.ogg" },
	{ "newBest", "best.ogg" },
	{ "goodShot", "good.ogg" },
}

print("== CRASHLAB AUDIO CHECK ==")
print(string.format("Config.Audio.enabled = %s", tostring(A.enabled)))
local voiceCount = 0
for _ in pairs(A.sounds or {}) do
	voiceCount = voiceCount + 1
end
print(string.format("PA voice lines configured: %d", voiceCount))

local sfx = A.sfx or {}
local ok, missing = 0, 0
for _, row in ipairs(EXPECTED) do
	local key, file = row[1], row[2]
	local value = sfx[key]
	local state
	if value == nil then
		state = string.format("NO KEY  %-12s            (%s)", key, file)
		missing = missing + 1
	elseif type(value) == "string" and not value:match("^%s*$") then
		state = string.format("OK      %-12s -> %s", key, value)
		ok = ok + 1
	else
		state = string.format("MISSING %-12s -> (empty)  (%s)", key, file)
		missing = missing + 1
	end
	print("  " .. state)
end

print(string.format("\n%d configured, %d missing, out of %d cues", ok, missing, #EXPECTED))

if ok == 0 then
	print("\nNothing will play. That is honest, not broken: a published place can only play")
	print("UPLOADED assets. Upload assets/audio/*.ogg (Asset Manager > Audio), then put each")
	print("rbxassetid:// id into Config.Audio.sfx and set Config.Audio.enabled = true.")
	print("Full steps: TESTING.md section 9.")
elseif not A.enabled then
	print("\nIds exist but Config.Audio.enabled is false: still silent. Flip it to true.")
else
	print("\nConfiguration looks complete. This does NOT prove you can hear it -")
	print("press Play and check TESTING.md section 9 by ear.")
end

-- Where would the sounds live at runtime? Sfx.lua creates these two on the client.
print("\nRuntime folders (created by Sfx.lua on the client, so absent until you press Play):")
for _, name in ipairs({ "CrashLabSfx3D", "CrashLabSfxUI" }) do
	local found = SoundService:FindFirstChild(name)
	print(string.format("  %-16s %s", name, found and "present" or "not created yet"))
end

print("\nReminder: no asset id in this project was invented. If a key is empty, that sound")
print("is silent by design until you supply an id from your own upload.")
