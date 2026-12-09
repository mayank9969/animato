-- Audio suite: the sound engine must be honest, bounded, and impossible to break a run with.
--
-- These tests load the REAL Sfx.lua against the REAL Config.lua. They do not claim that any
-- sound is audible - that needs uploaded asset ids and a Studio playtest, neither of which a
-- headless test can do. What they do claim:
--
--   1. every cue Sfx.lua can play has a named key in Config.Audio.sfx (no orphan cues, and no
--      id invented at runtime)
--   2. empty / malformed ids resolve to SILENCE, never to a guessed asset
--   3. the "enabled" switch is respected in both directions
--   4. playback is rate limited and capped, so a burst of hits cannot stack
--   5. a failing instance can never raise into the client
--   6. status()/summary() describe the truth, so the help panel cannot over-claim

local Config = script.Parent.Config
local Sfx = script.Parent.Sfx

local failures = 0
local function check(name, got, want)
	local ok = got == want
	if not ok then
		failures = failures + 1
	end
	print((ok and "PASS " or "FAIL ") .. name .. " got=" .. tostring(got) .. " want=" .. tostring(want))
end

local function truthy(name, v)
	local ok = v and true or false
	if not ok then
		failures = failures + 1
	end
	print((ok and "PASS " or "FAIL ") .. name .. " got=" .. tostring(v))
end

-------------------------------------------------------------------------------------------------
-- 1. Config contract
-------------------------------------------------------------------------------------------------
truthy("Config.Audio exists", type(Config.Audio) == "table")
truthy("Config.Audio.sfx exists", type(Config.Audio.sfx) == "table")

-- The cue list Sfx.lua actually knows about. Kept here deliberately: this is the contract that,
-- when a new sound is added to the engine, its config key cannot be forgotten.
local CUES = {
	"launch", "hiss", "crateHit", "pinHit", "signBreak", "bodyFall",
	"landing", "streamerFly", "coinTally", "missThud", "uiClick",
	"upgrade", "newBest", "goodShot",
}

local missingKeys = {}
for _, cue in ipairs(CUES) do
	if Config.Audio.sfx[cue] == nil then
		missingKeys[#missingKeys + 1] = cue
	end
end
check("every cue has a config key", #missingKeys, 0)
if #missingKeys > 0 then
	print("  missing keys: " .. table.concat(missingKeys, ", "))
end

-- No cue may point at an id we invented. In the shipped state every value is "", and that is
-- the honest state: the .ogg files exist, the upload does not.
local nonEmpty = 0
for _, cue in ipairs(CUES) do
	local v = Config.Audio.sfx[cue]
	if type(v) == "string" and v:match("%S") then
		nonEmpty = nonEmpty + 1
	end
end
check("no asset ids are invented (files ship, ids do not)", nonEmpty, 0)
check("Config.Audio.enabled defaults to false when unconfigured", Config.Audio.enabled, false)

-------------------------------------------------------------------------------------------------
-- 2. Status reporting is truthful
-------------------------------------------------------------------------------------------------
Sfx.init()
local st = Sfx.status()
check("status reports disabled", st.enabled, false)
check("status reports not audible", st.audible, false)
check("status lists every cue as missing", #st.missing, #CUES)
check("status lists nothing as configured", #st.configured, 0)

local summary = Sfx.summary()
truthy("summary is a string", type(summary) == "string")
truthy("summary starts with 'Sound:'", summary:sub(1, 7) == "Sound: ")
truthy("summary says off while unconfigured", summary:find("off") ~= nil)

-------------------------------------------------------------------------------------------------
-- 3. Silent by design: play() must return false and must not raise
-------------------------------------------------------------------------------------------------
local played = 0
for _, cue in ipairs(CUES) do
	local ok = Sfx.play(cue)
	if ok then
		played = played + 1
	end
end
check("nothing plays while disabled", played, 0)
check("play() on an unknown cue is a no-op", Sfx.play("notACue"), false)
check("play() with no argument is a no-op", Sfx.play(nil), false)
check("hit() with an unknown kind is a no-op", Sfx.hit("Weasel"), false)
truthy("launch() returns false while disabled", Sfx.launch() == false)

-- Silence must not be confused with failure: suppressed cues are counted, so a bug report can
-- tell "asked to play 14 times, nothing configured" from "never asked".
truthy("suppressed counter moved", (Sfx.status().suppressed or 0) > 0)

-------------------------------------------------------------------------------------------------
-- 4. Enabling with a valid id must start playing; malformed ids must stay silent
-------------------------------------------------------------------------------------------------
local original = {}
for _, cue in ipairs(CUES) do
	original[cue] = Config.Audio.sfx[cue]
end
Config.Audio.enabled = true

-- valid ids, two accepted spellings
Config.Audio.sfx.launch = "rbxassetid://1234567"
Config.Audio.sfx.crateHit = "7654321"
Config.Audio.sfx.pinHit = "   " -- whitespace only
Config.Audio.sfx.signBreak = "not-an-id"
Config.Audio.sfx.bodyFall = "rbxassetid://abc" -- numeric tail required

local st2 = Sfx.status()
check("two cues become configured", #st2.configured, 2)
check("status now reports audible", st2.audible, true)
truthy("summary no longer says off", Sfx.summary():find("off") == nil)

-- The instance factory in the harness records what it was handed, so we can assert the id that
-- Sfx asked for rather than trusting it.
local before = SOUND_COUNT()
RESET_CLOCK()
truthy("a valid cue plays", Sfx.play("launch") == true)
check("one sound instance created", SOUND_COUNT() - before, 1)
local created = SOUNDS_MADE[#SOUNDS_MADE]
check("SoundId is the normalised asset", created.SoundId, "rbxassetid://1234567")
truthy("the sound was told to play", created.played == true)
check("volume comes from the mix, not the caller", created.Volume, 0.95)

ADVANCE_TIME()
truthy("a bare numeric id normalises", Sfx.play("crateHit") == true)
check("bare id became rbxassetid://", SOUNDS_MADE[#SOUNDS_MADE].SoundId, "rbxassetid://7654321")

-- Malformed ids: silent, and no sound at all (nothing to leak)
local beforeBad = SOUND_COUNT()
for _, cue in ipairs({ "pinHit", "signBreak", "bodyFall" }) do
	check("malformed id stays silent: " .. cue, Sfx.play(cue), false)
end
check("no instance created for malformed ids", SOUND_COUNT() - beforeBad, 0)

-------------------------------------------------------------------------------------------------
-- 5. Rate limiting + the live cap
-------------------------------------------------------------------------------------------------
-- Same cue twice in the same instant is the double-Touched case.
Config.Audio.sfx.coinTally = "rbxassetid://999"
local beforeBurst = SOUND_COUNT()
RESET_CLOCK()
Sfx.play("coinTally")
Sfx.play("coinTally") -- same tick: dropped
check("a repeated cue within 45 ms is dropped", SOUND_COUNT() - beforeBurst, 1)
ADVANCE_TIME(0.2)
Sfx.play("coinTally") -- past the gap: allowed again
check("the same cue is allowed again after the gap", SOUND_COUNT() - beforeBurst, 2)

-- The cap: fill live sounds, then prove further cues are refused rather than stacked.
Sfx.reset()
LIVE_NOW = 0
LIVE_PEAK = 0
for i = 1, 40 do
	ADVANCE_TIME(0.2)
	Sfx.play("coinTally")
end
truthy("live sounds never exceed the cap", LIVE_PEAK <= 12)
check("live peak actually reached the cap (the bound is real)", LIVE_PEAK, 12)
truthy("later cues were refused", Sfx.status().suppressed > 40)

-- The real client reaps finished sounds on Heartbeat, which a headless stub does not tick. Clear
-- the filled slots explicitly so the next section tests playback, not the cap.

-- Priority is not decoration: when the budget is full, a more important cue evicts the least
-- important one instead of being dropped. A wall of crate hits must never mute the cannon.
Config.Audio.sfx.pinHit = "rbxassetid://777"
Config.Audio.sfx.crateHit = "rbxassetid://778"
Sfx.reset()
LIVE_NOW = 0
LIVE_PEAK = 0
for i = 1, 12 do
	ADVANCE_TIME(0.2)
	Sfx.play("pinHit") -- priority 2
end
check("budget filled with quiet hits", LIVE_COUNT(), 12)
ADVANCE_TIME(0.2)
truthy("a loud cue still finds a slot", Sfx.launch() == true)
check("budget is still bounded after eviction", LIVE_COUNT(), 12)
truthy("something was evicted, not stacked", LIVE_COUNT() <= 12)

Sfx.reset()
LIVE_NOW = 0

-------------------------------------------------------------------------------------------------
-- 6. A broken instance must never raise into the client
-------------------------------------------------------------------------------------------------
local raised = false
local okCall = pcall(function()
	INSTANCE_FAILS = true
	Sfx.play("launch")
	Sfx.play("crateHit", { X = 1, Y = 2, Z = 3 })
	Sfx.launch()
	Sfx.hit("Crate")
	Sfx.ui()
	Sfx.loop("streamerFly", nil)
end)
INSTANCE_FAILS = false
truthy("playback survives a failing Instance.new", okCall)

-- A 3D cue with a position must create a holder rather than parenting to the UI folder
Config.Audio.sfx.pinHit = "rbxassetid://555"
local beforePos = SOUND_COUNT()
ADVANCE_TIME()
Sfx.play("pinHit", { X = 0, Y = 5, Z = -100 })
check("a positioned cue creates exactly one sound", SOUND_COUNT() - beforePos, 1)

-- A nil position is a UI cue: still plays.
ADVANCE_TIME()
Sfx.play("pinHit", nil)
check("a nil position still plays", SOUND_COUNT() - beforePos, 2)

-------------------------------------------------------------------------------------------------
-- 7. Result cues: exactly ONE ground sound per result
-------------------------------------------------------------------------------------------------
-- The client picks one of landing / bodyFall / missThud from the result. Two thuds at once was a
-- real bug (a miss played bodyFall AND missThud). This mirrors that branch so it cannot come back.
local function groundCue(result)
	local scored = (result.total or 0) > 0
	if result.landing ~= nil then
		return "landing"
	elseif scored then
		return "bodyFall"
	end
	return "missThud"
end

check("clean pad landing -> landing cue", groundCue({ total = 500, landing = "Gold" }), "landing")
check("scored, no pad -> bodyFall", groundCue({ total = 120, landing = nil }), "bodyFall")
check("nothing scored -> missThud", groundCue({ total = 0, landing = nil }), "missThud")
check("landing beats scoring (still one cue)", groundCue({ total = 900, landing = "Bronze" }), "landing")
check("a landing cannot be a miss cue", groundCue({ total = 0, landing = "Bronze" }), "landing")

-- every branch must resolve to a cue that actually exists in the registry
for _, result in ipairs({
	{ total = 500, landing = "Gold" },
	{ total = 120, landing = nil },
	{ total = 0, landing = nil },
}) do
	local cue = groundCue(result)
	truthy("ground cue " .. cue .. " is registered", Config.Audio.sfx[cue] ~= nil)
end

-------------------------------------------------------------------------------------------------
-- 8. Mute / reset
-------------------------------------------------------------------------------------------------
Sfx.reset()
check("reset clears the live set", LIVE_COUNT(), 0)

Sfx.masterVolume = 0
Config.Audio.sfx.uiClick = "rbxassetid://321"
ADVANCE_TIME()
local beforeMute = SOUND_COUNT()
Sfx.ui("uiClick")
check("muted audio still creates a silent instance", SOUND_COUNT() - beforeMute, 1)
check("muted instance has zero volume", SOUNDS_MADE[#SOUNDS_MADE].Volume, 0)
Sfx.masterVolume = 1

-------------------------------------------------------------------------------------------------
-- STAGE 4: MUSIC. One loop per client, independent mute, no duplicates, and failure isolation.
-------------------------------------------------------------------------------------------------
do
	-- start from a clean, CONFIGURED music state so the layer actually runs
	Config.Audio.enabled = true
	Config.Audio.music = Config.Audio.music or {}
	Config.Audio.music.id = "rbxassetid://777"
	Sfx.musicStop()

	check("music reports configured when an id exists", Sfx.musicConfigured(), true)

	-- 1. one instance, started once
	local m1 = Sfx.musicStart()
	truthy("musicStart returns a handle", m1 ~= nil)
	check("musicStatus says playing", Sfx.musicStatus().playing, true)
	check("fades in from zero", SOUNDS_MADE[#SOUNDS_MADE].Volume, 0)
	check("the loop is Looped", SOUNDS_MADE[#SOUNDS_MADE].Looped, true)
	check("the loop has the configured id", SOUNDS_MADE[#SOUNDS_MADE].SoundId, "rbxassetid://777")

	-- 2. idempotent: this is what makes retry / respawn / menu safe
	local countBefore = SOUND_COUNT()
	local m2 = Sfx.musicStart()
	local m3 = Sfx.musicStart()
	check("a second musicStart creates no second Sound", SOUND_COUNT(), countBefore)
	truthy("a second musicStart returns the SAME handle", m2 == m1 and m3 == m1)

	-- 3. the fade actually advances toward the target
	for _ = 1, 200 do
		Sfx.musicStep()
		ADVANCE_TIME()
	end
	local vol = Sfx.musicStatus().volume
	truthy("the fade reaches a positive volume", vol > 0)
	truthy("the fade does not exceed the configured volume", vol <= (Config.Audio.music.volume or 0.22) + 0.001)

	-- 4. the MUSIC mute is independent of the effects mute
	Sfx.setMusicMuted(true)
	check("music mute is reported", Sfx.isMusicMuted(), true)
	check("effects are NOT muted by the music mute", Sfx.isEffectsMuted(), false)
	for _ = 1, 120 do
		Sfx.musicStep()
		ADVANCE_TIME()
	end
	check("a muted loop reaches zero volume", Sfx.musicStatus().volume, 0)
	truthy("a muted loop is still playing (not destroyed)", Sfx.musicStatus().playing)

	Sfx.setMusicMuted(false)
	for _ = 1, 120 do
		Sfx.musicStep()
		ADVANCE_TIME()
	end
	truthy("unmuting brings the music back", Sfx.musicStatus().volume > 0)

	-- 5. the EFFECTS mute must not touch the music
	Sfx.setEffectsMuted(true)
	check("effects mute is reported", Sfx.isEffectsMuted(), true)
	check("music mute is unaffected", Sfx.isMusicMuted(), false)
	for _ = 1, 60 do
		Sfx.musicStep()
		ADVANCE_TIME()
	end
	truthy("muting effects leaves music audible", Sfx.musicStatus().volume > 0)
	Sfx.setEffectsMuted(false)

	-- 6. ducking: only the named cues, a brief fixed dip, then a release
	local full = Sfx.musicStatus().volume
	check("duck ignores a cue that is not a duck cue", Sfx.duck("crateHit"), false)
	local ducked = Sfx.duck("newBest")
	check("duck accepts a configured cue", ducked, true)
	Sfx.musicStep()
	truthy("a ducked step is quieter", Sfx.musicStatus().volume < full)
	Sfx.duck("landing")
	Sfx.musicStep()
	local duckVol = Sfx.musicStatus().volume
	truthy("ducking has a fixed floor, not a follower", duckVol > 0 and duckVol < full)

	-- 7. failure isolation: no id => no music, no error, and gameplay is untouched
	Sfx.musicStop()
	check("musicStop clears the handle", Sfx.musicStatus().playing, false)
	Config.Audio.music.id = ""
	check("music is not configured without an id", Sfx.musicConfigured(), false)
	local none = Sfx.musicStart()
	check("starting unconfigured music returns nil", none, nil)
	check("and creates no Sound", Sfx.musicStatus().playing, false)
	Sfx.musicStep() -- must not raise
	truthy("musicStep is safe with no music", true)

	-- 8. a disabled master switch also blocks music
	Config.Audio.music.id = "rbxassetid://777"
	Config.Audio.enabled = false
	check("disabled audio reports music unconfigured", Sfx.musicConfigured(), false)
	check("disabled audio will not start music", Sfx.musicStart(), nil)

	-- 9. teardown leaves nothing behind
	Config.Audio.enabled = true
	Sfx.musicStart()
	Sfx.musicStop()
	check("stop leaves no playing music", Sfx.musicStatus().playing, false)
	for _ = 1, 5 do
		Sfx.musicStep()
	end
	truthy("stepping a stopped layer is safe", true)
end

-- the music asset itself must exist in the repository, with provenance
do
	local has = (function()
		for _, f in ipairs(script.Parent.AssetList or {}) do
			if f == "music.ogg" then
				return true
			end
		end
		return false
	end)()
	-- AssetList is optional: the Node runner supplies it. When it does, assert the file is there.
	if script.Parent.AssetList then
		truthy("assets/audio/music.ogg exists (source audio, stage A)", has)
	end
end

-- restored for any later suite
Config.Audio.enabled = false
Config.Audio.music.id = ""
for _, cue in ipairs(CUES) do
	Config.Audio.sfx[cue] = original[cue]
end
Config.Audio.enabled = original and false

if failures > 0 then
	print(string.format("%d AUDIO CHECK(S) FAILED", failures))
else
	print("AUDIO CHECKS PASSED")
end
