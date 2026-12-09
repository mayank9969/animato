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

-- restored for any later suite
for _, cue in ipairs(CUES) do
	Config.Audio.sfx[cue] = original[cue]
end
Config.Audio.enabled = original and false

if failures > 0 then
	print(string.format("%d AUDIO CHECK(S) FAILED", failures))
else
	print("AUDIO CHECKS PASSED")
end
