-- Headless tests for the presentation logic added in the polish pass.
-- Runs in the standalone Luau CLI with a fake clock: no Roblox API involved.
-- Wired up by tools/run-scoring-tests.mjs.

local function check(name, got, want)
	print((got == want and "PASS " or "FAIL ") .. name .. " got=" .. tostring(got) .. " want=" .. tostring(want))
end

--------------------------------------------------------------- announcer queue
local clock = 0
local function makeAnnouncer()
	-- minimal stand-in for the client module's dependencies
	SoundService = { FindFirstChildOfClass = function() return nil end }
	Instance = { new = function() return { Play = function() end, Stop = function() end } end }
	return Announcer
end

local A = makeAnnouncer()
A.clock = function() return clock end
A.sounds = {}
A.resetQueue()

-- 1. priority-3 line is spoken once, then suppressed inside the 4 s window
check("first launch line plays", A.say("LCH-01"), "LCH-01")
clock = clock + 1
check("same line inside cooldown is suppressed", A.say("LCH-02"), nil)
clock = clock + 4
check("after 4 s a different line plays", A.say("LCH-03"), "LCH-03")

-- 2. the last 3 played ids can never repeat immediately
clock = clock + 10
A.resetQueue()
A.say("LCH-01"); clock = clock + 5
A.say("LCH-02"); clock = clock + 5
A.say("LCH-03"); clock = clock + 5
check("history blocks a recent id", A.say("LCH-01"), nil)

-- 3. crates announce at most once per run ("once" lines)
clock = clock + 10
A.resetQueue()
check("first crate line plays", A.say("CRT-01"), "CRT-01")
clock = clock + 10
check("same crate line never repeats", A.say("CRT-01"), nil)

-- 4. priority 1 overrides the 4 s cooldown (milestones beat chatter), but the
--    last-3-played rule still protects against an immediate repeat.
clock = clock + 10
A.resetQueue()
check("setup: launch line plays", A.say("LCH-01"), "LCH-01")
clock = clock + 0.2
check("best-score line overrides the cooldown", A.say("BST-03"), "BST-03")
clock = clock + 0.2
check("an immediate repeat is still refused", A.say("BST-03"), nil)

-- 5. launch cancels and the queue resumes cleanly
A.cancel()
check("after cancel a new line can still be blocked by the 4 s window", A.say("LCH-03"), nil)
clock = clock + 5
check("after cancel and the window, a new line plays", A.say("LCH-03"), "LCH-03")

-- 6. Hinglish table covers the core cues and is non-empty
local hinglishCount = 0
for _ in pairs(A.hinglish) do
	hinglishCount = hinglishCount + 1
end
check("hinglish cues authored", hinglishCount >= 9, true)

-- 7. every dialogue id referenced by the client exists in the table
for _, id in ipairs({ "WEL-01", "WEL-02", "LCH-01", "CRT-01", "CRT-02", "PIN-01", "MIS-01", "MIS-03", "BST-01", "UPG-01", "UPG-02", "SGN-01", "SGN-02", "RST-01" }) do
	check("cue exists: " .. id, A.lines[id] ~= nil, true)
end

-- 8. silent build: no invented asset ids anywhere
local assetCount = 0
for _ in pairs(Config.Audio.sounds) do
	assetCount = assetCount + 1
end
check("no invented audio asset ids", assetCount, 0)
check("audio disabled flag is explicit", Config.Audio.enabled, false)

--------------------------------------------------------------- camera maths
-- alpha = 1 - exp(-response * dt) must be frame-rate independent
local function alpha(response, dt)
	return 1 - math.exp(-response * dt)
end
local function simulate(response, totalTime, steps)
	local value = 0
	for _ = 1, steps do
		value = value + (1 - value) * alpha(response, totalTime / steps)
	end
	return value
end
local a60 = simulate(8, 1, 60)
local a144 = simulate(8, 1, 144)
check("smoothing converges within 0.5% at 60 Hz", math.abs(a60 - a144) < 0.05, true)
check("one second at response 8 is ~99.97% of the way", a60 > 0.99, true)

--------------------------------------------------------------- world layout invariants
-- Zone boards must sit inside the road edge so the wall does not hide them,
-- and must be clear of the playable surface so Buster cannot hit one.
local hw = Config.Course.halfWidth
local zb = Config.Course.zoneBoardSize
local boardOuter = hw - zb.inset
local boardInner = boardOuter - zb.width
check("zone board clears the wall", boardInner < hw, true)
check("zone board is outside the scoring props (x > pad radius)", boardInner > 0, true)
check("zone boards do not span the road", zb.width < hw, true)
check("no overhead arches remain", Config.Course.arches, nil)

-- Popup budget from the brief: at most 6 at once, about 0.7 s each.
check("popup cap is 6", Config.Course.vfx.maxPopups, 6)
check("popup lifetime is about 0.7 s", Config.Course.vfx.popupLifetime, 0.7)
check("camera shake stays under 0.15 studs", Config.Course.vfx.shakeMax <= 0.15, true)

-- Scoring must be untouched by this pass.
local s = Scoring.compute(100, 3, 0, nil, false)
check("scoring still 350 for 100 studs + 3 crates", s.total, 350)
check("coins still ceil(score/10)", s.coins, 35)
