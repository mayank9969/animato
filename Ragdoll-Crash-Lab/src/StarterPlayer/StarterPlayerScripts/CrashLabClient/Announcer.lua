--!nocheck
-- Announcer.lua (ModuleScript, client) - the PA intercom voice queue.
--
-- Rules implemented from the production brief:
--   * priority 1 (milestones) plays immediately, 2 overrides idle chatter, 3 waits its turn
--   * a line never repeats if it is within the last 3 played ids
--   * 4.0 s global silence between cues
--   * Launch cancels any presentation audio immediately
--
-- HONEST LIMITATION: this build ships SILENT. Config.Audio.sounds is empty because no
-- permitted, project-owned voice or sound assets exist for this repository and inventing
-- Roblox asset ids is explicitly out of scope. Every line below is still fully authored and
-- wired: give a cue id a real SoundId and playback starts working with no code changes.
-- Never treat "no audio" as "audio verified".

local SoundService = game:GetService("SoundService")

local Announcer = {}

local MAX_HISTORY = 3
local COOLDOWN = 4.0

-- Injectable clock so the queue's cooldown/history rules are testable headlessly.
local function now()
	return Announcer.clock and Announcer.clock() or os.clock()
end

local sound = nil       -- a single Sound instance reused for every line
local busyUntil = 0     -- os.clock() when the current line finishes
local lastPlayed = -math.huge -- time of the last line start (never spoken yet)
local history = {}      -- last MAX_HISTORY ids

-- Lines: id -> { text = ..., priority = n, once = true? }
local LINES = {
	-- welcome
	["WEL-01"] = { text = "Welcome! Aim for a nest, collect its egg, and bring it home safely.", priority = 2, once = true },
	["WEL-02"] = { text = "Your expedition is ready. A safe return banks the eggs you carry.", priority = 3, once = true },
	-- launch
	["LCH-01"] = { text = "Off to the nest! Watch the wind and mind the guardians.", priority = 3 },
	["LCH-02"] = { text = "Pneumatics clear. Off he goes.", priority = 3 },
	["LCH-03"] = { text = "Hold your ears.", priority = 3 },
	["LCH-04"] = { text = "High-pressure release confirmed.", priority = 3 },
	-- crates
	["CRT-01"] = { text = "Structural integrity test... failed. Good job.", priority = 3, once = true },
	["CRT-02"] = { text = "Direct hit on timber supply.", priority = 3, once = true },
	["CRT-03"] = { text = "Those were brand new boxes.", priority = 3, once = true },
	-- pins
	["PIN-01"] = { text = "Strike. Pins scattered across testing lane.", priority = 2, once = true },
	["PIN-02"] = { text = "Clean hit on the pin deck.", priority = 3, once = true },
	["PIN-03"] = { text = "Rubber meets turf. Good trajectory.", priority = 3, once = true },
	-- rest / misses
	["MIS-01"] = { text = "Impact recorded. Pavement remains undefeated.", priority = 3 },
	["MIS-02"] = { text = "Deceleration complete. A valiant attempt.", priority = 3 },
	["MIS-03"] = { text = "Adjust your angle. Science needs data.", priority = 2 },
	-- bests
	["BST-01"] = { text = "New lab distance record established.", priority = 1 },
	["BST-02"] = { text = "Unprecedented yardage. Good data.", priority = 1 },
	["BST-03"] = { text = "New personal best. Buster is thrilled.", priority = 1 },
	-- upgrades
	["UPG-01"] = { text = "Upgrade installed. Your next expedition is ready.", priority = 2, once = true },
	["UPG-02"] = { text = "Hardware mounted. Let us see what breaks first.", priority = 2 },
	-- sign
	["SGN-01"] = { text = "Sign destroyed. Laboratory management denies it existed.", priority = 1 },
	["SGN-02"] = { text = "The sign was certified unbreakable. The certificate was wrong.", priority = 1 },
	-- reset
	["RST-01"] = { text = "Apparatus reset. Send another.", priority = 3 },
	["RST-02"] = { text = "Next trial ready. Adjust your angle.", priority = 3 },
}

-- Hinglish cues: authored, identical wiring, same asset situation (silent until real audio).
local HINGLISH = {
	["WEL-01"] = "Welcome! Nest par aim karo, egg uthao, aur safely ghar lao.",
	["WEL-02"] = "Expedition ready hai. Safe return par eggs bank honge.",
	["LCH-01"] = "Nest ki taraf! Wind aur guardians ka dhyan rakho.",
	["CRT-01"] = "Solid takkar. Boxes ka kaam khatam.",
	["PIN-01"] = "Kya strike hai! Pins poore yard mein phail gaye.",
	["MIS-01"] = "Shot thoda pehle hi ruk gaya. Road ko kuch nahi hua.",
	["BST-01"] = "Naya record ban gaya! Shandar shot.",
	["UPG-01"] = "Upgrade install ho gaya. Agli expedition ke liye ready!",
	["SGN-01"] = "Sign board toot gaya! Unbreakable toh bilkul nahi tha.",
	["RST-01"] = "Cannon ready hai. Agla dummy load ho chuka hai.",
}

Announcer.lines = LINES
Announcer.hinglish = HINGLISH
Announcer.language = "en" -- "en" | "hi-en"

local seenOnce = {}

local function inHistory(id)
	for i = 1, #history do
		if history[i] == id then
			return true
		end
	end
	return false
end

local function pushHistory(id)
	table.insert(history, 1, id)
	while #history > MAX_HISTORY do
		table.remove(history)
	end
end

function Announcer.init(sounds)
	Announcer.sounds = sounds or {}
	sound = Instance.new("Sound")
	sound.Name = "AnnouncerVoice"
	sound.Volume = 0.55
	sound.SoundGroup = SoundService:FindFirstChildOfClass("SoundGroup")
	sound.Parent = SoundService
end

-- Would this cue be allowed right now? Exposed for tests and for the guide.
function Announcer.can(id)
	local line = LINES[id]
	if not line then
		return false
	end
	if line.once and seenOnce[id] then
		return false
	end
	if inHistory(id) then
		return false
	end
	if Announcer.sounds and not Announcer.sounds[id] and Announcer.strictAudio then
		return false
	end
	local t = now()
	-- Priority 1 (milestones) and 2 (shop/instructions) override the silence window;
	-- only priority-3 idle chatter has to wait.
	if line.priority <= 2 then
		return true
	end
	-- priority 3 (idle chatter) only waits for the global silence window
	return (t - lastPlayed) >= COOLDOWN
end

-- Returns the id actually "played" (or nil if suppressed). Priority 1 interrupts.
function Announcer.say(id)
	if not Announcer.can(id) then
		return nil
	end
	local line = LINES[id]
	local t = now()
	-- Only priority-3 chatter waits for the silence window. Priority 1 (milestones) and
	-- priority 2 (shop/instructions) override it.
	if line.priority >= 3 and (t - lastPlayed) < COOLDOWN then
		return nil
	end
	local asset = Announcer.sounds and Announcer.sounds[id]
	local text = (Announcer.language == "hi-en" and HINGLISH[id]) or line.text
	if sound and asset then
		sound.SoundId = asset
		sound:Play()
		busyUntil = t + math.max(sound.TimeLength, 0.8)
	else
		-- silent build: still reserve the line so the queue, cooldown and history behave
		-- exactly as they will once real audio exists
		busyUntil = t + math.max(#text / 15, 0.8)
	end
	lastPlayed = t
	if line.once then
		seenOnce[id] = true
	end
	pushHistory(id)
	Announcer.lastLine = { id = id, text = text, at = t }
	return id
end

-- Launch cancels presentation audio immediately (brief §8.2)
function Announcer.cancel()
	if sound then
		sound:Stop()
	end
	busyUntil = 0
end

-- Reset per-session state (new lane / respawn). Does not clear "once" lines already heard.
function Announcer.resetQueue()
	history = {}
	busyUntil = 0
	lastPlayed = -math.huge
end

return Announcer
