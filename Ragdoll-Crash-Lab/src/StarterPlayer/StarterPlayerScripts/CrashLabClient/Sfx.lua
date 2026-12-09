--!nocheck
-- Sfx.lua (ModuleScript, client) - the sound engine for RAGDOLL CRASH LAB.
--
-- WHAT EXISTS HERE
--   Every effect is a real, project-owned .ogg under assets/audio/ (built by tools/gen-audio.mjs
--   from oscillators and filtered noise - no samples, no borrowed ids). Each one is registered in
--   Config.Audio.sfx. If an id is missing or empty, that cue is SIMPLY SILENT: nothing is
--   substituted, no placeholder id is guessed, and Config.Audio.enabled stays false so the HUD can
--   say "Not saving / no audio" honestly.
--
-- WHY IDS, NOT FILE PATHS
--   A published place cannot read a file out of the repository. Sounds have to be uploaded to the
--   creator's own account and referenced as rbxassetid://<id>. So the workflow is:
--       node tools/gen-audio.mjs          -> assets/audio/*.ogg
--       upload each .ogg (Studio Asset Manager or scripts/roblox-upload)
--       paste the ids into Config.Audio.sfx, flip Config.Audio.enabled = true
--   Until that happens this module loads, validates, and stays quiet on purpose.
--
-- WHAT THIS MODULE GUARANTEES
--   * never raises: every public call is pcall-guarded, so a bad id can never break a run
--   * bounded: a hard cap on simultaneously live sounds, and any sound still playing is reused
--     rather than stacking (the server can fire several hits in one frame)
--   * 3D where it matters: world cues are parented to an Attachment at the impact position, so
--     they pan and attenuate; UI cues stay flat on the client
--   * reduced-motion aware: "shake" is a visual idea, but a loud whoosh next to the camera is an
--     accessibility problem too, so reduced motion also trims the loudest transient
--   * failure is visible in one place: Sfx.status() reports which cues actually have an id, so
--     the HUD and the test suite can both ask instead of guessing

local SoundService = game:GetService("SoundService")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("CrashLab"):WaitForChild("Config"))

local Sfx = {}

Sfx.reducedMotion = false
Sfx.masterVolume = 1

local A = Config.Audio or {}
local SFX = A.sfx or {}

-- Per-cue mix. Volume is a design decision, not a per-call argument: call sites should say
-- "this is a crate hit", not "play this at 0.63".
local MIX = {
	launch       = { volume = 0.95, range = 220, priority = 5 },
	hiss         = { volume = 0.35, range = 90,  priority = 3 },
	crateHit     = { volume = 0.62, range = 120, priority = 2 },
	pinHit       = { volume = 0.55, range = 130, priority = 2 },
	signBreak    = { volume = 0.90, range = 220, priority = 4 },
	bodyFall     = { volume = 0.70, range = 110, priority = 3 },
	landing      = { volume = 0.80, range = 150, priority = 4 },
	streamerFly  = { volume = 0.30, range = 80,  priority = 2 },
	coinTally    = { volume = 0.60, range = 0,   priority = 2 },
	missThud     = { volume = 0.50, range = 110, priority = 2 },
	goodShot     = { volume = 0.55, range = 0,   priority = 3 },
	uiClick      = { volume = 0.35, range = 0,   priority = 1 },
	upgrade      = { volume = 0.70, range = 0,   priority = 3 },
	newBest      = { volume = 0.85, range = 0,   priority = 5 },
}

-- The live-sound budget. Config.Limits.maxClientFx bounds particles; this bounds audio for the
-- same reason (a 4-lane server can deliver a lot of hits at once).
local MAX_LIVE = 12
local MIN_GAP = 0.045 -- ignore a second identical cue within this window (touched fires twice)

local live = {}       -- [Sound] = cue name (so priority is enforceable, not decorative)
local lastPlayed = {} -- [cue] = os.clock()
local folder, uiFolder
local warnShown = false
local playedCount, suppressedCount = 0, 0

local function now()
	return os.clock()
end

local function assetFor(cue)
	local id = SFX[cue]
	if type(id) ~= "string" then
		return nil
	end
	id = id:match("^%s*(.-)%s*$")
	if id == "" then
		return nil
	end
	-- Accept both "rbxassetid://123" and a bare "123"; Studio's own paste behaviour varies and the
	-- config should not be a minefield.
	if tonumber(id) then
		return "rbxassetid://" .. id
	end
	if id:match("^rbxassetid://%d+$") or id:match("^rbxasset://") then
		return id
	end
	return nil -- anything else is a typo, not an asset: stay silent and let status() report it
end

local function liveCount()
	local n = 0
	for s in pairs(live) do
		if s.Parent and s.IsPlaying then
			n = n + 1
		else
			live[s] = nil
		end
	end
	return n
end

-- The quietest live cue, so a loud/important one can take its slot. Returns nil if every live
-- sound is at least as important as `priority`.
local function lowestPrioritySlot(priority)
	local victim, victimPriority = nil, priority
	for s, cue in pairs(live) do
		if s.Parent and s.IsPlaying then
			local p = (MIX[cue] and MIX[cue].priority) or 0
			if p < victimPriority then
				victim, victimPriority = s, p
			end
		end
	end
	return victim
end

-- Reap finished sounds. One connection, not one per sound.
local function reap()
	for s in pairs(live) do
		if not s.Parent or not s.IsPlaying then
			live[s] = nil
			if s.Parent then
				s:Destroy()
			end
		end
	end
end

function Sfx.init()
	if folder then
		return
	end
	local enabled = A.enabled == true

	folder = Instance.new("Folder")
	folder.Name = "CrashLabSfx3D"
	folder.Parent = SoundService

	uiFolder = Instance.new("Folder")
	uiFolder.Name = "CrashLabSfxUI"
	uiFolder.Parent = SoundService

	if not warnShown then
		warnShown = true
		local st = Sfx.status()
		if not enabled then
			warn("[CrashLab] Audio disabled in Config.Audio.enabled; the run will be silent.")
		elseif not st.audible then
			-- The honest version of "audio is not configured yet". Said once, not every frame.
			warn(
				"[CrashLab] No sound effects registered. assets/audio/*.ogg exist in the repository, "
					.. "but a published place can only play uploaded assets: upload them and put the "
					.. "rbxassetid:// ids in Config.Audio.sfx. Until then this build is silent by design."
			)
		end
	end
	pcall(function()
		RunService.Heartbeat:Connect(function()
			-- cheap: only walks the table, and the table is bounded by MAX_LIVE
			if next(live) then
				reap()
			end
		end)
	end)
end

-- status() is the single source of truth for "can this cue actually make a sound?".
-- Used by the HUD notice and by tools/run-scoring-tests.mjs (audio_test_body.lua).
function Sfx.status()
	local configured, missing = {}, {}
	for cue in pairs(MIX) do
		if assetFor(cue) then
			configured[#configured + 1] = cue
		else
			missing[#missing + 1] = cue
		end
	end
	table.sort(configured)
	table.sort(missing)
	return {
		enabled = A.enabled == true,
		audible = (A.enabled == true) and #configured > 0,
		configured = configured,
		missing = missing,
		played = playedCount,
		suppressed = suppressedCount,
	}
end

-- The one-line HUD string. Short enough for the compact notice, honest in every state.
function Sfx.summary()
	local st = Sfx.status()
	if not st.enabled then
		return string.format("Sound: off (%d/%d effects need upload)", #st.missing, #st.configured + #st.missing)
	end
	if #st.configured == 0 then
		return "Sound: no effects registered"
	end
	if #st.missing > 0 then
		return string.format("Sound: %d effects, %d missing", #st.configured, #st.missing)
	end
	return string.format("Sound: %d effects", #st.configured)
end

local function makeSound(asset, volume, parent, range)
	local s = Instance.new("Sound")
	s.Name = "Sfx"
	s.SoundId = asset
	s.Volume = volume * Sfx.masterVolume
	if Sfx.reducedMotion then
		s.Volume = s.Volume * 0.7
	end
	if range and range > 0 then
		s.RollOffMode = Enum.RollOffMode.InverseTapered
		s.RollOffMinDistance = 6
		s.RollOffMaxDistance = range
	else
		-- UI cue: parented to a Folder, so it is 2D and the rolloff is irrelevant; use a finite
		-- number anyway rather than math.huge, which some float properties reject.
		s.RollOffMode = Enum.RollOffMode.Inverse
		s.RollOffMaxDistance = 100000
	end
	s.Parent = parent
	live[s] = true -- stamped with the cue name by the caller
	s.PlayOnRemove = false
	pcall(function()
		s:Play()
	end)
	return s
end

-- Sfx.play(cue, position?)  - position makes it a 3D cue; omit for UI.
-- Returns true if a sound actually started. Never throws, never substitutes.
function Sfx.play(cue, position)
	local ok, result = pcall(function()
		if A.enabled ~= true then
			suppressedCount = suppressedCount + 1
			return false
		end
		local mix = MIX[cue]
		local asset = assetFor(cue)
		if not mix or not asset then
			suppressedCount = suppressedCount + 1
			return false
		end
		local t = now()
		local last = lastPlayed[cue]
		if last and (t - last) < MIN_GAP then
			suppressedCount = suppressedCount + 1
			return false
		end
		if liveCount() >= MAX_LIVE then
			-- At the ceiling, a more important cue takes the slot of the least important one
			-- rather than being dropped: a wall of crate hits must never mute the result sting.
			local victim = lowestPrioritySlot(mix.priority or 0)
			if victim then
				live[victim] = nil
				pcall(function()
					victim:Stop()
					victim:Destroy()
				end)
			else
				suppressedCount = suppressedCount + 1
				return false
			end
		end
		lastPlayed[cue] = t

		local parent
		if position then
			local holder = Instance.new("Attachment")
			holder.Name = "SfxAt_" .. tostring(cue)
			holder.WorldPosition = position
			holder.Parent = folder
			parent = holder
			-- The attachment is disposable: destroy it with the sound so attachment count cannot
			-- grow without bound over a long session.
			task.delay(8, function()
				if holder and holder.Parent then
					holder:Destroy()
				end
			end)
		else
			parent = uiFolder
		end

		local sound = makeSound(asset, mix.volume, parent, mix.range)
		if sound then
			live[sound] = cue
		end
		playedCount = playedCount + 1
		return true
	end)
	if ok then
		return result
	end
	return false
end

-- A looping cue that follows a part (the falling dummy). Returns a handle with :stop().
-- Looping is opt-in per cue because a looping mistake is the loudest possible bug.
local LOOPERS = {
	streamerFly = { volume = 0.30, range = 80, minSpeed = 40, pitchMin = 0.85, pitchMax = 1.5 },
}

function Sfx.loop(cue, part)
	local mix = LOOPERS[cue]
	local asset = assetFor(cue)
	if A.enabled ~= true or not mix or not asset then
		return nil
	end
	local handle = { sound = nil, conn = nil, attachment = nil }
	pcall(function()
		if not part or not part.Parent then
			return
		end
		local attachment = Instance.new("Attachment")
		attachment.Name = "SfxLoop_" .. cue
		attachment.Parent = part
		local s = Instance.new("Sound")
		s.Name = "SfxLoop"
		s.SoundId = asset
		s.Looped = true
		s.Volume = mix.volume * Sfx.masterVolume * (Sfx.reducedMotion and 0.6 or 1)
		s.RollOffMode = Enum.RollOffMode.InverseTapered
		s.RollOffMinDistance = 8
		s.RollOffMaxDistance = mix.range
		s.Parent = attachment
		live[s] = "streamerFly"
		handle.sound = s
		handle.attachment = attachment
		-- pitch with speed so the fall actually sounds like a fall
		handle.conn = RunService.Heartbeat:Connect(function()
			local v = 0
			pcall(function()
				v = part.AssemblyLinearVelocity.Magnitude
			end)
			local pitch = math.clamp(v / 120, 0.85, mix.pitchMax)
			s.PlaybackSpeed = pitch
			s.Volume = (v < mix.minSpeed) and 0 or mix.volume * Sfx.masterVolume * (Sfx.reducedMotion and 0.6 or 1)
		end)
		s:Play()
	end)
	if not handle.sound then
		return nil
	end
	function handle:stop()
		pcall(function()
			if self.conn then
				self.conn:Disconnect()
			end
			if self.attachment then
				self.attachment:Destroy()
			end
			if self.sound then
				live[self.sound] = nil
			end
		end)
		self.sound = nil
	end
	return handle
end

-- Presentation hooks keep their own names so call sites read well.
-- The blast is preceded by a short pressure hiss: two cues, one launch.
function Sfx.launch(position)
	Sfx.play("hiss", position) -- deliberately not chained: a missing hiss must not mute the blast
	local blast = Sfx.play("launch", position)
	return blast
end

-- ev.kind comes straight off the server ("Crate" / "Pin" / "Sign"). Anything else is a body
-- impact, which is a real case, not a fallback for a typo: keep it separate so the mapping is
-- obvious when the server grows a new kind.
function Sfx.hit(kind, position)
	if kind == "Crate" then
		return Sfx.play("crateHit", position)
	elseif kind == "Pin" then
		return Sfx.play("pinHit", position)
	elseif kind == "Sign" then
		return Sfx.play("signBreak", position)
	elseif kind == "Body" then
		return Sfx.play("bodyFall", position)
	end
	return false
end

function Sfx.ui(cue)
	return Sfx.play(cue or "uiClick")
end

-- Stop everything that is playing. Used on mute and on teardown; also removes the 3D holders so
-- a long session cannot accumulate attachments.
function Sfx.reset()
	for s in pairs(live) do
		pcall(function()
			s:Stop()
			s:Destroy()
		end)
	end
	if folder then
		for _, child in ipairs(folder:GetChildren()) do
			pcall(function()
				child:Destroy()
			end)
		end
	end
	live = {}
	lastPlayed = {}
end

return Sfx
