--!nocheck
-- CrashLabClient (LocalScript, StarterPlayerScripts/CrashLabClient)
-- Input (touch + keyboard), trajectory preview, camera mode switching, hit feedback.
-- The server stays authoritative: the client only requests SetAim / Launch / Reset / Buy.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
-- GuiService is needed for MenuOpened (gesture interruption). Roblox does not expose a bare
-- `GuiService` global inside a LocalScript, so it must be fetched like the rest.
local GuiService = game:GetService("GuiService")

local player = Players.LocalPlayer

local CrashLab = ReplicatedStorage:WaitForChild("CrashLab")
local Config = require(CrashLab:WaitForChild("Config"))
local LaunchMath = require(CrashLab:WaitForChild("LaunchMath"))
local remotes = require(CrashLab:WaitForChild("Remotes")).client()

local UI = require(script:WaitForChild("UI"))
local CameraRig = require(script:WaitForChild("CameraRig"))
local Effects = require(script:WaitForChild("Effects"))
local Announcer = require(script:WaitForChild("Announcer"))
local Cinematics = require(script:WaitForChild("Cinematics"))
local Sfx = require(script:WaitForChild("Sfx"))
local TouchInput = require(script:WaitForChild("TouchInput"))
local PowerSlider = require(script:WaitForChild("PowerSlider"))
local PetFollower = require(script:WaitForChild("PetFollower"))
local StudioQA = RunService:IsStudio() and require(script:WaitForChild("StudioQA")) or nil

Effects.init()
PetFollower.init()
Announcer.init(Config.Audio and Config.Audio.sounds or {})
Sfx.init()

-------------------------------------------------------------------------------------------------
-- MUSIC
--
-- One owner for the loop, started once and never restarted. Sfx.musicStart() is idempotent, but it
-- is still only ever called from here, so "one local music instance per client" holds by
-- construction rather than by everyone remembering to check first.
--
-- The per-frame tick is connected ONCE and only does work while a sound exists, so a client with
-- no music configured pays nothing at all.
-------------------------------------------------------------------------------------------------
local musicTicked = false
local function startMusic()
	if musicTicked then
		-- already running: do not start a second loop, do not connect a second heartbeat
		return
	end
	local handle = Sfx.musicStart()
	if not handle then
		return -- no id configured: stay silent, stay honest
	end
	musicTicked = true
	pcall(function()
		RunService.Heartbeat:Connect(function()
			Sfx.musicStep()
		end)
	end)
end

local S = {
	settings = { music = true, soundEffects = true, cameraShake = true, reducedMotion = false, showPets = true, showGuidance = true },
	cosmetic = nil, -- session-only outfit id; never saved, never a reward
	yaw = Config.Aim.defaultYaw,
	pitch = Config.Aim.defaultPitch,
	state = "Loading",
	snap = nil,
	laneFolder = nil,
	dirty = false,
	lastSent = 0,
	welcomed = false,      -- cinematic A plays once per session
	springSeen = 0,        -- highest spring tier already celebrated
	hitSinceLaunch = false, -- so CRT lines only fire once per run
	crashCounted = 0,
	power = Config.Power.default, -- operator power/distance setting, sent with every aim update
	launcherMode = false,  -- true while aiming at a reserved public cannon
	nearLauncher = false,  -- standing by a public cannon (drives the "Use Launcher" prompt)
	tutorialLandingPending = false,
	tutorialLandingNest = nil,
	selectedCannon = nil,
	cannonPending = false,
}

-- One reset request in flight at a time (the server also rejects duplicates).
local resetPending = false
local zoneConn, zonePart, zoneWarned, zoneDestroyConn = nil, nil, false, nil

-- The airborne whistle. One handle, created on launch, stopped on resolve/reset: a loop that
-- outlives its run is the classic audio bug this build refuses to ship.
local fallSfx = nil

local function stopFallSfx()
	if fallSfx then
		pcall(function()
			fallSfx:stop()
		end)
		fallSfx = nil
	end
end

local ui

---------------------------------------------------------------------
-- Aim + preview
---------------------------------------------------------------------
local function quantize(v)
	local q = Config.Aim.quantum
	return math.floor(v / q + 0.5) * q
end

local function findLaneFolder()
	-- A cached folder is only valid while it is still parented. When a lane is destroyed and rebuilt
	-- the old reference lingers, and trusting it would keep every downstream lookup (including the
	-- launcher zone) pointed at a dead model.
	if S.laneFolder and S.laneFolder.Parent then
		return S.laneFolder
	end
	S.laneFolder = nil
	local root = workspace:FindFirstChild("CrashLabLanes")
	local index = (S.snap and S.snap.lane) or player:GetAttribute("LaneIndex")
	if root and index then
		S.laneFolder = root:FindFirstChild("Lane" .. index)
	end
	if not S.laneFolder and root then
		for _, child in ipairs(root:GetChildren()) do
			if child:GetAttribute("OwnerUserId") == player.UserId then
				S.laneFolder = child
				break
			end
		end
	end
	return S.laneFolder
end

local function refreshPreview()
	local folder = findLaneFolder()
	if S.state ~= "Ready" or not folder or not S.snap then
		Effects.hidePreview()
		return
	end
	local origin = folder:GetAttribute("Origin")
	if not origin then
		return
	end
	local startPos, baseVelocity = LaunchMath.launchState(origin, S.yaw, S.pitch, S.snap.tiers.power or 0, S.power, 0)
	local windX = S.snap.windX or 0
	local velocity = LaunchMath.windAdjustedVelocity(baseVelocity, windX, origin)
	local groundY = origin.Position.Y + Config.Launch.hoverHeight
	local points, landed = LaunchMath.trajectory(startPos, velocity, groundY, 160, 0.05)
	local _, predictedD, predictedX = LaunchMath.predictedLanding(origin, startPos, baseVelocity, groundY, windX)
	local courseOrigin = folder:GetAttribute("CourseOrigin") or origin
	local predictedWorld = origin:PointToWorldSpace(Vector3.new(predictedX, 0, -predictedD))
	local courseD, courseX = LaunchMath.toLane(courseOrigin, predictedWorld)
	local petLuck = S.snap.effectivePetPerk and S.snap.effectivePetPerk.type == "luck" and S.snap.effectivePetPerk.value or 0
	local radius = LaunchMath.spreadRadius(predictedD, (S.snap.tiers and S.snap.tiers.luck) or 0, petLuck)
	local function targetStatus(nest)
		local dx, dd = courseX - nest.x, courseD - nest.d
		local centerHit = dx * dx + dd * dd <= nest.radius * nest.radius
		-- Spread is lateral only (LaunchMath.withSpread adds lane-right velocity), so edge reach
		-- must intersect the nest circle at this predicted downrange distance.
		if math.abs(dd) > nest.radius then return centerHit, false end
		local nestHalfWidthAtD = math.sqrt(math.max(0, nest.radius * nest.radius - dd * dd))
		local possibleHit = math.abs(dx) <= nestHalfWidthAtD + radius
		return centerHit, possibleHit
	end
	-- Reachability describes this exact aim/power setting, not the cannon's theoretical maximum.
	-- Mark center hits separately from options only touched by the spread band.
	local reachableNests = {}
	for _, nestId in ipairs(Config.Nests.order) do
		local centerHit, possibleHit = targetStatus(Config.Nests.items[nestId])
		if possibleHit then
			table.insert(reachableNests, { id = nestId, centerHit = centerHit })
		end
	end
	if ui and ui.setWindStatus then ui.setWindStatus(windX, radius, predictedD, reachableNests) end
	Effects.showPreview(points, landed, radius)
end

local function setAim(yaw, pitch, power)
	yaw, pitch = LaunchMath.sanitizeAim(yaw, pitch, S.yaw, S.pitch)
	yaw, pitch = quantize(yaw), quantize(pitch)
	yaw = math.clamp(yaw, Config.Aim.yawMin, Config.Aim.yawMax)
	pitch = math.clamp(pitch, Config.Aim.pitchMin, Config.Aim.pitchMax)
	local newPower = S.power
	if type(power) == "number" then
		newPower = LaunchMath.sanitizePower(power, S.power)
		-- snap to the button step so a drag and a tap land on the same values
		local q = Config.Power.quantum
		newPower = math.clamp(math.floor(newPower / q + 0.5) * q, Config.Power.min, Config.Power.max)
	end
	local powerChanged = (newPower ~= S.power)
	if yaw ~= S.yaw or pitch ~= S.pitch or powerChanged then
		S.yaw, S.pitch, S.power = yaw, pitch, newPower
		S.dirty = true
		ui.setAim(yaw, pitch, S.power)
		refreshPreview()
		-- any aim input cancels cinematic A immediately (brief §4)
		Cinematics.cancelAll()
	end
end

---------------------------------------------------------------------
-- State handling
---------------------------------------------------------------------
local function onSnapshot(snap)
	-- Cinematic A: first time we are Ready this session
	if snap.ready and snap.state == "Ready" and not S.welcomed then
		S.welcomed = true
		if snap.discoveredNests and next(snap.discoveredNests) then
			Announcer.say("WEL-02")
		else
			Cinematics.welcome(Announcer, ui)
		end
		Announcer.resetQueue()
	end
end

local function applyState(state, yaw, pitch, power)
	S.state = state
	-- A gesture belongs to the mode it started in. Launching, resolving, resetting or respawning
	-- all land here, so clearing owners here is what stops a stale finger steering a dead run.
	if clearTouchGestures then
		clearTouchGestures()
	end
	ui.setState(state, S.snap ~= nil and S.snap.ready == true)
	if state == "Ready" then
		S.hitSinceLaunch = false
		resetPending = false
		stopFallSfx() -- Try Again / Reset must never leave the whistle running
		Announcer.say("RST-01")
		if yaw and pitch then
			S.yaw, S.pitch = yaw, pitch
			if type(power) == "number" then
				S.power = LaunchMath.sanitizePower(power, S.power)
			end
			ui.setAim(yaw, pitch, S.power)
		end
		-- A Ready snapshot means "the launcher can fire", not "the player is standing at it". If the
		-- player is exploring they keep the normal camera and controls; if they were aiming (Try Again)
		-- they stay aiming, with the aim they had. Camera ownership is decided by launcher mode.
		ui.setLauncherMode(S.launcherMode == true)
		if S.launcherMode then
			local lane = findLaneFolder()
			-- Aim view: re-applied every frame by CameraRig, not a one-shot CFrame.
			if lane then
				CameraRig.ready(lane)
			else
				CameraRig.explore()
			end
		else
			CameraRig.explore()
		end
		ui.setPhotoMode(false)
		refreshPreview()
	elseif state == "Flying" or state == "Resolved" then
		if state == "Resolved" then
			stopFallSfx()
		end
		Announcer.cancel()
		ui.setPhotoMode(state == "Flying")
		Effects.hidePreview()
		local folder = findLaneFolder()
		if folder then
			-- Resolved keeps the same chase camera so the landing stays framed while the result
			-- card is read (brief §2). It is only released when the player presses Try Again.
			CameraRig.follow(folder)
		end
	end
end

-- Where the cannon actually points. Used as the 3D origin for the launch cues; nil simply means
-- "play it flat", so a missing model degrades the mix, never the game.
local function muzzlePosition()
	local lanesRoot = workspace:FindFirstChild("CrashLabLanes")
	local world = lanesRoot and lanesRoot:FindFirstChild("SharedWorld")
	local static = world and world:FindFirstChild("Static")
	if not static then return nil end
	local stationId = S.selectedCannon or "center"
	local launcher = static:FindFirstChild("Launcher_" .. stationId)
	local barrel = launcher and launcher:FindFirstChild("Barrel")
	local muzzle = barrel and barrel:FindFirstChild("MuzzleHole")
	if muzzle and muzzle:IsA("BasePart") then
		return muzzle.Position
	end
	if barrel and barrel.PrimaryPart then
		return barrel.PrimaryPart.Position
	end
	return nil
end

-- The dummy's current position, for cues that belong to him rather than to a prop.
local function bodyPosition()
	local folder = findLaneFolder()
	local dummy = folder and folder:FindFirstChild("Dummy")
	local torso = dummy and dummy:FindFirstChild("Torso")
	if torso and torso:IsA("BasePart") then
		return torso.Position
	end
	return nil
end

-------------------------------------------------------------------------------------------------
-- Launcher mode: EXPLORING <-> AIMING
-------------------------------------------------------------------------------------------------
-- Entering is the only way to reach the aim camera, and exiting is the only way back to walking.
-- Both are idempotent and both are safe to call from any state, so the death/reset/error paths can
-- call leaveLauncher() unconditionally without risking a stuck camera or frozen controls.

--- Take the player out of aiming, back to normal walking. Never awards anything.
local function leaveLauncher(quiet)
	if S.selectedCannon or S.cannonPending then
		remotes.CannonStation:FireServer("release")
	end
	S.selectedCannon = nil
	S.cannonPending = false
	if not S.launcherMode then
		-- Still re-assert the default camera: this is the recovery path for errors and respawns.
		CameraRig.explore()
		return
	end
	S.launcherMode = false
	S.fy, S.fp, S.fpw = nil, nil, nil
	ui.hold.yaw, ui.hold.pitch, ui.hold.power = 0, 0, 0
	-- Exiting aiming must drop the gesture, or the next mode inherits a half-finished drag.
	if clearTouchGestures then
		clearTouchGestures()
	end
	ui.setLauncherMode(false)
	CameraRig.explore()
	if not quiet then
		Sfx.play("uiClick")
	end
end

--- Request a nearby public station. The server grants the reservation before the aim camera opens.
local function enterLauncher()
	if S.launcherMode or S.cannonPending or S.state ~= "Ready" then return end
	local lane = findLaneFolder()
	local stationId = zonePart and zonePart:GetAttribute("CannonId")
	if not lane or type(stationId) ~= "string" then return end
	S.cannonPending = true
	remotes.CannonStation:FireServer(stationId)
end

local function acceptCannonSelection(stationId, stationOrigin)
	if not S.cannonPending or S.state ~= "Ready" then
		remotes.CannonStation:FireServer("release")
		return
	end
	S.cannonPending = false
	S.selectedCannon = stationId
	S.launcherMode = true
	if clearTouchGestures then clearTouchGestures() end
	ui.setLauncherMode(true)
	local lane = findLaneFolder()
	if lane and typeof(stationOrigin) == "CFrame" then lane:SetAttribute("Origin", stationOrigin) end
	if lane then CameraRig.ready(lane) else CameraRig.explore() end
	ui.setPhotoMode(false)
	refreshPreview()
	Sfx.play("uiClick")
end

local function launch()
	if S.state == "Ready" and ui.canLaunch then
		-- Launch overrides everything: cut presentation beats and the current PA line.
		Cinematics.cancelAll()
		Announcer.cancel()
		Announcer.say("LCH-01")
		CameraRig.impulse(0.09) -- short barrel recoil; independently disabled in Settings
		-- The blast originates at the launcher, not at the camera: it should feel like it is
		-- happening in the world ahead of you.
		Sfx.launch(muzzlePosition())
		remotes.Launch:FireServer(S.yaw, S.pitch, S.power)
		-- Whistle while he flies. Attached to the torso so it travels with him; Sfx.loop pitches
		-- it from his speed and silences it once he is slow.
		local laneNow = findLaneFolder()
		local dummy = laneNow and laneNow:FindFirstChild("Dummy")
		local torso = dummy and dummy:FindFirstChild("Torso")
		stopFallSfx()
		if torso and torso:IsA("BasePart") then
			fallSfx = Sfx.loop("streamerFly", torso)
		end
	end
end

-- Keeps the button honest if the player mashes it; the server guards it as well.
local function reset()
	if resetPending then
		return
	end
	resetPending = true
	remotes.Reset:FireServer()
	task.delay(2, function()
		resetPending = false
	end)
end


if StudioQA then
	StudioQA.init()
end

ui = UI.create({
	onClick = function()
		Sfx.ui("uiClick")
	end,
	onLaunch = launch,
	onReset = reset,
	onRetry = reset,
	onEnterLauncher = enterLauncher,
	onExitLauncher = leaveLauncher,
	onCheer = function()
		remotes.Cheer:FireServer()
	end,
	onBuy = function(id)
		remotes.Buy:FireServer(id)
	end,
	onHatchPet = function(count)
		remotes.HatchPet:FireServer(count)
	end,
	onEquipPet = function(uid)
		remotes.EquipPet:FireServer(uid)
	end,
	onReducedMotion = function(on)
		CameraRig.reducedMotion = on
		Effects.reducedMotion = on
		Cinematics.setReducedMotion(on)
		-- Reduced motion covers the loudest transients too: a big blast right next to the camera
		-- is the audio equivalent of a camera shake.
		Sfx.reducedMotion = on
	end,
	onMuteAudio = function(muted)
		-- Two INDEPENDENT mutes, as the brief requires. The old single switch is kept as the
		-- effects mute so existing call sites and saved settings keep working, and the music is
		-- muted through its own path.
		Sfx.masterVolume = muted and 0 or 1
		Sfx.setEffectsMuted(muted)
		-- Muting must silence what is ALREADY playing, not just the next cue.
		if muted then
			Sfx.reset()
		end
	end,
	onMuteMusic = function(muted)
		Sfx.setMusicMuted(muted)
		return Sfx.isMusicMuted()
	end,
	onSettingsApplied = function(settings)
		S.settings = table.clone(settings)
		CameraRig.reducedMotion = settings.reducedMotion == true
		CameraRig.shakeEnabled = settings.cameraShake ~= false
		Effects.reducedMotion = settings.reducedMotion == true
		Cinematics.setReducedMotion(settings.reducedMotion == true)
		Sfx.reducedMotion = settings.reducedMotion == true
		Sfx.masterVolume = settings.soundEffects == false and 0 or 1
		Sfx.setEffectsMuted(settings.soundEffects == false)
		Sfx.setMusicMuted(settings.music == false)
		PetFollower.setReducedMotion(settings.reducedMotion == true)
		PetFollower.setShowPets(settings.showPets ~= false)
	end,
	onSettingsChanged = function(settings)
		remotes.UpdateSettings:FireServer(settings)
	end,
	onCycleCosmetic = function()
		-- Session-only cycling. The order comes from the server's Config so the client cannot
		-- invent a variant, and the server validates again on its side.
		local order = Config.Cosmetics and Config.Cosmetics.order or {}
		if #order == 0 then
			return
		end
		local at = nil
		for i, id in ipairs(order) do
			if id == S.cosmetic then
				at = i
				break
			end
		end
		local nextId = order[((at or 0) % #order) + 1]
		S.cosmetic = nextId
		remotes.Cosmetic:FireServer(nextId)
		local v = Config.Cosmetics.variants[nextId]
		local nextV = Config.Cosmetics.variants[order[(((at or 0) + 1) % #order) + 1]]
		if ui.setCosmetic then
			ui.setCosmetic(v and v.name, v and v.blurb, nextV and nextV.name)
		end
	end,
	onNudge = function(axis, amount)
		if S.state ~= "Ready" then
			return
		end
		if axis == "yaw" then
			setAim(S.yaw + amount, S.pitch)
		else
			setAim(S.yaw, S.pitch + amount)
		end
	end,
})
ui.setAim(S.yaw, S.pitch)
ui.setState("Loading", false)
-- The help panel shows what the audio system actually resolves to, not what we wish it did.
if ui.setAudioStatus then
	local audio = Sfx.status()
	local musicConfigured = Sfx.musicConfigured()
	ui.setAudioStatus(Sfx.summary() .. " | Music: " .. (musicConfigured and "configured" or "not configured"))
	if ui.setAudioAvailability then ui.setAudioAvailability(audio.audible, musicConfigured) end
end
-- One loop, started once, as soon as the HUD exists. Called behind the idempotent guard so a
-- reconnect or a re-entry cannot add a second.
startMusic()

-- The initial outfit label, before any server message.
if ui.setCosmetic then
	local order = Config.Cosmetics and Config.Cosmetics.order or {}
	local second = order[2] and Config.Cosmetics.variants[order[2]]
	ui.setCosmetic(nil, "", second and second.name)
end

remotes.State.OnClientEvent:Connect(function(snap)
	S.snap = snap
	ui.setSnapshot(snap)
	if S.tutorialLandingPending and snap.state == "Ready" then
		S.tutorialLandingPending = false
		if not ui.guideDismissed then
			local nest = S.tutorialLandingNest and Config.Nests.items[S.tutorialLandingNest]
			local instruction = nest
				and ("LANDED: go to " .. nest.name .. ", pick up its egg, then follow the warning to the safe gate.")
				or "SHOT MISSED: re-enter a cannon, center the aim on Mossy Nest, and launch again."
			ui.setTutorial({ id = nest and "pickup" or "aimRetry", instruction = instruction })
		end
		S.tutorialLandingNest = nil
	end
	local eqId = nil
	if snap.equippedPetUid and snap.petInventory then
		for _, entry in ipairs(snap.petInventory) do
			if entry.uid == snap.equippedPetUid then
				eqId = entry.id
				break
			end
		end
	end
	if eqId then
		pcall(PetFollower.syncForPlayer, player, eqId)
	else
		pcall(PetFollower.clearPlayer, player)
	end
	pcall(PetFollower.sync, snap.petTier)
	onSnapshot(snap)
	if S.state == "Loading" or snap.state ~= S.state then
		applyState(snap.state, snap.yaw, snap.pitch, snap.power)
	else
		ui.setState(S.state, snap.ready)
		refreshPreview()
	end
end)

remotes.HatchResult.OnClientEvent:Connect(function(res)
	if ui.onHatchResult then
		ui.onHatchResult(res)
	end
end)

remotes.ExpeditionEvent.OnClientEvent:Connect(function(event)
	if type(event) ~= "table" then return end
	if event.t == "dailyCompleted" then
		Sfx.play("goodShot")
		ui.toast(string.format("Daily challenge complete! +%d coins", event.reward or 0), Color3.fromRGB(255, 222, 120))
		return
	elseif event.t == "campMilestone" then
		Sfx.play("goodShot")
		ui.toast(string.format("Camp goal reached! The whole group earned %d coins!", event.reward or 0), Color3.fromRGB(150, 255, 180))
		return
	elseif event.t == "routeChoice" then
		local cue = event.route == "safe" and "Guardian slowed on the outer path. Keep to the green trail." or "Guardian gains speed on the red shortcut. Keep moving!"
		ui.toast(string.upper(event.label or "ROUTE") .. " | " .. cue, event.route == "safe" and Color3.fromRGB(165, 255, 190) or Color3.fromRGB(255, 184, 122))
		return
	end
	local eggLabel, creatureLabel = "egg", "creature"
	if event.eggs and event.eggs[1] and Config.Nests.items[event.eggs[1]] then
		local nest = Config.Nests.items[event.eggs[1]]
		eggLabel, creatureLabel = nest.eggName, nest.hatchlingName or "creature"
	elseif event.eggId and Config.Nests.items[event.eggId] then
		local nest = Config.Nests.items[event.eggId]
		eggLabel, creatureLabel = nest.eggName, nest.hatchlingName or "creature"
	end
	local bankedCount = event.banked or #(event.eggs or {})
	local returnMessage = bankedCount == 1
		and string.format("SAFE BANK | VALUE %d | PAID +%d COINS | %s", event.bankValue or 0, event.coins or 0, string.upper(eggLabel))
		or string.format("SAFE BANK | %d EGGS / VALUE %d | PAID +%d COINS", bankedCount, event.bankValue or 0, event.coins or 0)
	local failedNest = event.nestId and Config.Nests.items[event.nestId]
	local failureMessage
	if event.t == "captured" then
		failureMessage = string.format("CAUGHT BY GUARDIAN at %s. %d egg%s returned; no bank payout.", failedNest and failedNest.name or "the nest", #(event.eggs or {}), #(event.eggs or {}) == 1 and "" or "s")
	elseif event.t == "fell" then
		failureMessage = string.format("FELL OUT OF COURSE. %d egg%s returned; no bank payout.", #(event.eggs or {}), #(event.eggs or {}) == 1 and "" or "s")
	end
	local messages = {
		captured = failureMessage or "CAUGHT BY GUARDIAN. No egg-value payout; retry when ready.",
		fell = failureMessage or "FELL OUT OF COURSE. No egg-value payout; retry when ready.",
		collected = string.format("HATCHERY COLLECT +%d COINS", event.amount or 0),
		hatchery = "Incubator updated.",
		returned = returnMessage,
		returnedEmpty = "No egg to bank. Return to the cannon and retry Mossy Nest.",
		hatched = string.format("Your %s hatched from the %s! It is earning coins at your collector.", creatureLabel, eggLabel),
	}
	if event.t == "hatchery" then
		messages.hatchery = event.started and "Incubation started! It will hatch automatically when the timer ends." or (event.hatched and "Egg hatched! Your creature is earning coins now." or string.format("Incubator ready in %d seconds.", event.remaining or 0))
	end
	if event.t == "pickup" or event.t == "captured" or event.t == "fell" or event.t == "returned" or event.t == "hatched" then
		Sfx.ui("uiClick")
	end
	if event.t == "captured" or event.t == "fell" then CameraRig.impulse(0.12) end
	if event.t == "pickup" then
		CameraRig.impulse(0.07)
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root then
			Effects.popup(root.Position + Vector3.new(0, 2, 0), event.newDiscovery and "NEW NEST! EGG SECURED" or "EGG SECURED!", Color3.fromRGB(171, 255, 152))
			Effects.stars(root.Position)
		end
		local routeCue = event.nestId == "starter" and "FOLLOW GREEN LIGHTS" or "RUN TO SAFE GATE"
		ui.toast(string.format("GUARDIAN ALERT | %.1fs HEAD START | %s", event.alertDelay or 0, routeCue))
	elseif event.t == "returned" then
		PetFollower.celebrate(1.4, "PerkReaction")
		Sfx.play("goodShot")
		if ui.showExpeditionResult then ui.showExpeditionResult(event) end
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root then
			Effects.popup(root.Position + Vector3.new(0, 2, 0), string.format("+%d BANK COINS", event.coins or 0), Color3.fromRGB(255, 226, 110))
			Effects.stars(root.Position)
		end
	elseif messages[event.t] then
		if event.t == "captured" or event.t == "fell" then
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			if root then Effects.popup(root.Position + Vector3.new(0, 2, 0), event.t == "captured" and "CAUGHT! NO BANK" or "FELL! NO BANK", Color3.fromRGB(255, 125, 98)) end
		elseif event.t == "hatched" then
			PetFollower.celebrate(1.2, "Happy")
			Sfx.play("goodShot")
		end
		ui.toast(messages[event.t])
	end
end)

local ProximityPromptService = game:GetService("ProximityPromptService")
ProximityPromptService.PromptTriggered:Connect(function(prompt, triggerPlayer)
	if triggerPlayer == player and prompt.Name == "DispenserPrompt" then
		if ui.openDispenser then
			ui.openDispenser()
		end
	end
end)

remotes.RunEvent.OnClientEvent:Connect(function(ev)
	if type(ev) ~= "table" then
		return
	end
	if ev.t == "cheer" then
		local sender = tostring(ev.displayName or "A camper")
		ui.toast(sender == player.DisplayName and "You sent a camp cheer!" or (sender .. " is cheering you on!"))
	elseif ev.t == "cannonSelected" then
		acceptCannonSelection(ev.stationId, ev.stationOrigin)
	elseif ev.t == "cannonQueued" then
		S.cannonPending = true
		ui.toast(string.format("You’re in line for the cannon · place %d. Step away to leave the line.", ev.queuePosition or 1))
	elseif ev.t == "cannonDenied" then
		S.cannonPending = false
		ui.toast(ev.reason or "That cannon is busy. Try another one!")
	elseif ev.t == "state" then
		if typeof(ev.origin) == "CFrame" then
			local lane = findLaneFolder()
			if lane then lane:SetAttribute("Origin", ev.origin) end
		end
		-- A server-flagged respawn means the character is being rebuilt: drop aiming first so the new
		-- character gets the default camera and controls instead of a Scriptable camera nobody owns.
		if ev.respawn then
			leaveLauncher(true)
		end
		applyState(ev.state, ev.yaw, ev.pitch, ev.power)
		if ev.respawn and ev.state == "Ready" then
			CameraRig.explore()
		end
		if ev.phrase and ev.state == "Ready" and not ev.respawn then
			ui.toast(ev.phrase, Color3.fromRGB(255, 255, 255))
		end
	elseif ev.t == "expeditionLanding" then
		CameraRig.impulse(0.12)
		leaveLauncher(true)
		S.tutorialLandingPending = true
		S.tutorialLandingNest = ev.nestId
		local rating = ev.rating or "NICE FLIGHT"
		local distance = math.floor(ev.distance or 0)
		local nest = ev.nestId and Config.Nests.items[ev.nestId]
		local landing = nest and ((ev.newDiscovery and "NEW NEST! " or "") .. "Landed at " .. nest.name .. "! Grab the egg!") or "Landed! Find the nearest egg nest."
		ui.toast(string.format("%s · %d studs! %s", rating, distance, landing))
	elseif ev.t == "upgraded" then
		-- server-confirmed purchase: play the "(installed)" presentation beat
		Sfx.duck("upgrade")
		Announcer.say("UPG-01")
		Sfx.play("upgrade")
		ui.toast("Upgrade installed!", Color3.fromRGB(140, 255, 170))
	elseif ev.t == "cosmetic" then
		-- server-confirmed: adopt its value, so a rejected request cannot leave the client showing
		-- an outfit the server is not building
		S.cosmetic = ev.id
	elseif ev.t == "toast" then
		ui.toast(ev.text, Color3.fromRGB(255, 255, 255))
	end
end)

-- Interruption safety: a new character always gets the normal camera and controls back, unless the
-- player is mid-run (the chase camera owns it) or was deliberately aiming (re-assert the aim view
-- once the spawn camera has settled). Everything else is left to the default Roblox camera.
player.CharacterAdded:Connect(function()
	-- A new character always means "walking again". Try Again rebuilds the dummy, not the player, so
	-- the aimed camera survives a retry; only a real death lands here.
	if S.state == "Flying" or S.state == "Resolved" then
		return
	end
	leaveLauncher(true)
end)

---------------------------------------------------------------------
-- Held buttons + keyboard
---------------------------------------------------------------------
RunService.Heartbeat:Connect(function(dt)
	if ui.dispenserIsOpen and ui.dispenserIsOpen() then
		local laneFolder = findLaneFolder()
		local dispenser = laneFolder and laneFolder:FindFirstChild("PetDispenser", true)
		local body = dispenser and dispenser:FindFirstChild("Body")
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if not body or not root or (root.Position - body.Position).Magnitude > (Config.PetDispenser.rangeStuds or 22) then
			if ui.closeDispenser then ui.closeDispenser() end
		end
	end
	-- Aim input only exists while aiming. While exploring, Q/E/Z/X are free for normal walking, and a
	-- held aim button cannot leak an aim change after the panel has been closed.
	if S.state == "Ready" and S.launcherMode then
		local rate = Config.Aim.holdRate
		local now = os.clock()
		local dy, dp = 0, 0
		if ui.hold.yaw ~= 0 and now - ui.holdSince.yaw > 0.25 then
			dy = ui.hold.yaw * rate * dt
		end
		if ui.hold.pitch ~= 0 and now - ui.holdSince.pitch > 0.25 then
			dp = ui.hold.pitch * rate * dt
		end
		if not UserInputService:GetFocusedTextBox() then
			if UserInputService:IsKeyDown(Enum.KeyCode.Q) then
				dy = dy - rate * dt
			end
			if UserInputService:IsKeyDown(Enum.KeyCode.E) then
				dy = dy + rate * dt
			end
			if UserInputService:IsKeyDown(Enum.KeyCode.Z) then
				dp = dp - rate * dt
			end
			if UserInputService:IsKeyDown(Enum.KeyCode.X) then
				dp = dp + rate * dt
			end
		end
		-- POWER / DISTANCE: held -/+ button, or [ and ] on a keyboard.
		local dpw = 0
		local powerRate = Config.Power.holdRate
		if ui.hold.power ~= 0 and now - ui.holdSince.power > 0.25 then
			dpw = ui.hold.power * powerRate * dt
		end
		if not UserInputService:GetFocusedTextBox() then
			if UserInputService:IsKeyDown(Enum.KeyCode.LeftBracket) then
				dpw = dpw - powerRate * dt
			end
			if UserInputService:IsKeyDown(Enum.KeyCode.RightBracket) then
				dpw = dpw + powerRate * dt
			end
		end
		if dy ~= 0 or dp ~= 0 or dpw ~= 0 then
			-- accumulate unquantized so slow frame deltas still add up
			S.fy = (S.fy or S.yaw) + dy
			S.fp = (S.fp or S.pitch) + dp
			S.fpw = (S.fpw or S.power) + dpw
			setAim(S.fy, S.fp, S.fpw)
		else
			S.fy, S.fp, S.fpw = nil, nil, nil
		end
		if S.dirty and now - S.lastSent >= Config.Aim.sendInterval then
			S.dirty = false
			S.lastSent = now
			remotes.SetAim:FireServer(S.yaw, S.pitch, S.power)
		end
	end
end)

UserInputService.InputBegan:Connect(function(input, processed)
	if processed or UserInputService:GetFocusedTextBox() then
		return
	end
	local key = input.KeyCode
	-- E enters the launcher while walking (and is the aim-right key once aiming, so the two
	-- uses never collide: they are gated on the mode the player is actually in).
	if key == Enum.KeyCode.E and not S.launcherMode then
		if S.state == "Ready" and S.nearLauncher then
			enterLauncher()
		end
		return
	end
	if key == Enum.KeyCode.F or key == Enum.KeyCode.Return then
		launch()
	elseif key == Enum.KeyCode.R then
		reset()
	elseif key == Enum.KeyCode.Escape or key == Enum.KeyCode.Backspace then
		-- Escape/Backspace backs out of aiming, matching the on-screen Exit Launcher button.
		if S.launcherMode then
			leaveLauncher()
		end
	end
end)

-------------------------------------------------------------------------------------------------
-- Drag to aim: in the launcher, the pointer / stick IS the aim
-------------------------------------------------------------------------------------------------
-- While aiming, dragging moves the barrel: horizontal drag = DIRECTION, vertical = ANGLE, and the
-- drag speed is scaled by how far you drag so a small movement is a fine adjustment. On touch and
-- gamepad the same signal comes from the camera/thumb stick, which is why this reads the raw input
-- delta rather than the camera's own CFrame -- the camera here is Scriptable and would not produce
-- a usable delta.
local drag = {
	active = false,
	lastX = 0,
	lastY = 0,
	accumX = 0,
	accumY = 0,
}
local DRAG_SENS = 0.22 -- degrees per pixel of drag
local DRAG_SENS_POWER = 0.12 -- power units per pixel of vertical drag past the angle limit

local function dragBegin(x, y)
	drag.active = true
	drag.lastX, drag.lastY = x, y
	drag.accumX, drag.accumY = 0, 0
end

local function dragEnd()
	drag.active = false
	drag.accumX, drag.accumY = 0, 0
end

local function dragMove(x, y)
	if not drag.active then
		return
	end
	local dx = x - drag.lastX
	local dy = y - drag.lastY
	drag.lastX, drag.lastY = x, y
	if not (S.state == "Ready" and S.launcherMode) then
		return
	end
	if dx == 0 and dy == 0 then
		return
	end
	drag.accumX = drag.accumX + dx * DRAG_SENS
	drag.accumY = drag.accumY + dy * DRAG_SENS
	-- Drain in whole quantum steps so the displayed value and the sent value agree.
	local q = Config.Aim.quantum
	local stepX = 0
	local stepY = 0
	if math.abs(drag.accumX) >= q then
		stepX = math.floor(drag.accumX / q) * q
		drag.accumX = drag.accumX - stepX
	end
	if math.abs(drag.accumY) >= q then
		stepY = math.floor(drag.accumY / q) * q
		drag.accumY = drag.accumY - stepY
	end
	local newPower = S.power
	if stepY ~= 0 then
		local wantedPitch = math.clamp(S.pitch - stepY, Config.Aim.pitchMin, Config.Aim.pitchMax)
		local wantedStep = S.pitch - wantedPitch -- negative of stepY once clamped
		local leftOver = math.abs(stepY) - math.abs(wantedStep)
		if leftOver > 0 then
			-- The barrel is already at its angle limit, so the rest of the vertical drag becomes
			-- power. Pushing further up = stronger, pulling down = softer. This is what makes
			-- "drag length" also mean "drag power".
			local direction = (stepY < 0) and 1 or -1
			newPower = S.power + direction * leftOver * DRAG_SENS_POWER
		end
		stepY = -wantedStep
	end
	if stepX ~= 0 or stepY ~= 0 or newPower ~= S.power then
		-- dragging right aims right; dragging up raises the barrel
		setAim(S.yaw + stepX, S.pitch - stepY, newPower)
	end
end

-- Holding a drag with the barrel already at its angle limit converts the leftover vertical drag into
-- POWER instead, so "drag length" and "drag power" are the same gesture: aim first, then push.
--
-- TOUCH OWNERSHIP. The old code began an aim drag from InputChanged for ANY moving touch whenever no
-- drag was active. InputBegan reports `gameProcessed` (so a press that started on a button was
-- skipped), but InputChanged does NOT -- so a finger that landed on the Power button and slid drove
-- the barrel, and a second finger could take over an aim drag mid-gesture. TouchInput.lua owns that
-- arbitration now: a touch is claimed exactly once, in the region it STARTED in, and only the
-- claiming touch ever produces a delta.
local touchArbiter = TouchInput.new()
local powerSlider = PowerSlider.new(Config.Power.min, Config.Power.max, Config.Power.quantum)
local powerDrag = { startValue = nil, accumX = 0 }
local touchAimAccum = { x = 0, y = 0 }

local function touchRegions()
	-- ui.touchRegions() returns the rects that were ACTUALLY laid out, so hit-testing can never
	-- drift away from what the player sees.
	if ui and ui.touchRegions then
		return ui.touchRegions()
	end
	return nil
end

local function applySliderAt(x)
	local rect = ui and ui.touchSliderRect
	if not rect then
		return
	end
	local metrics = ui.powerSliderMetrics
	local pad = (metrics and metrics.pad) or 0
	local trackW = (metrics and metrics.trackW) or rect.w
	local value = powerSlider:valueAtX(x - rect.x - pad, trackW)
	if value ~= S.power then
		setAim(S.yaw, S.pitch, value)
	end
end

--- Accumulate a touch aim delta and drain it in whole quantum steps, exactly as the mouse path does,
--- so a finger and a mouse produce identical aim values.
local function touchAimDelta(dx, dy)
	touchAimAccum.x = touchAimAccum.x + dx * DRAG_SENS
	touchAimAccum.y = touchAimAccum.y + dy * DRAG_SENS
	local q = Config.Aim.quantum
	local stepX, stepY = 0, 0
	if math.abs(touchAimAccum.x) >= q then
		stepX = math.floor(touchAimAccum.x / q) * q
		touchAimAccum.x = touchAimAccum.x - stepX
	end
	if math.abs(touchAimAccum.y) >= q then
		stepY = math.floor(touchAimAccum.y / q) * q
		touchAimAccum.y = touchAimAccum.y - stepY
	end
	if stepX ~= 0 or stepY ~= 0 then
		-- dragging right aims right; dragging up raises the barrel
		setAim(S.yaw + stepX, S.pitch - stepY, S.power)
	end
end

--- Clear every active gesture. Called on menu open, exit, respawn and every state change, so a
--- gesture can never outlive the mode it belonged to.
function clearTouchGestures()
	touchArbiter:cancelAll()
	powerDrag.startValue = nil
	powerDrag.accumX = 0
	touchAimAccum.x, touchAimAccum.y = 0, 0
	dragEnd()
end

-- Opening the shop or info panel drops any gesture in flight, so a finger that was steering the
-- aim cannot keep owning it underneath the panel and yank the barrel when the panel closes.
ui.onModalOpened = function()
	clearTouchGestures()
	if S.launcherMode then leaveLauncher(true) end
end

UserInputService.InputChanged:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseMovement then
		if drag.active then
			dragMove(input.Position.X, input.Position.Y)
		end
		return
	end
	if input.UserInputType ~= Enum.UserInputType.Touch then
		return
	end
	local region, dx, dy = touchArbiter:move(input, input.Position.X, input.Position.Y)
	if region == TouchInput.AIM then
		touchAimDelta(dx, dy)
	elseif region == TouchInput.POWER and powerDrag.startValue then
		local rect = ui and ui.touchSliderRect
		if rect then
			local metrics = ui.powerSliderMetrics
			local trackW = (metrics and metrics.trackW) or rect.w
			-- Relative to where the thumb grabbed, so the value never jumps to the finger's
			-- absolute position on the first move.
			local value = powerSlider:valueForDrag(powerDrag.startValue, powerDrag.accumX, trackW)
			powerDrag.accumX = powerDrag.accumX + dx
			if value ~= S.power then
				setAim(S.yaw, S.pitch, value)
			end
		end
	end
end)

UserInputService.InputBegan:Connect(function(input, processed)
	-- A press Roblox already consumed (a button, the thumbstick, the top bar) must never become an
	-- aim gesture. That half always worked; the InputChanged handler above is the half that did not.
	if processed then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		if S.state == "Ready" and S.launcherMode then
			dragBegin(input.Position.X, input.Position.Y)
		end
		return
	end
	if input.UserInputType ~= Enum.UserInputType.Touch then
		return
	end
	if not (S.state == "Ready" and S.launcherMode) then
		return
	end
	-- Claim the touch in whatever region it STARTED in. A press on the UI is refused outright, so
	-- sliding off a button later cannot become an aim drag.
	local x, y = input.Position.X, input.Position.Y
	local region = TouchInput.regionAt(touchRegions(), x, y)
	local granted = touchArbiter:begin(input, x, y, region)
	if granted == TouchInput.POWER then
		-- A tap on the track jumps straight to that value; the drag then continues from there.
		applySliderAt(x)
		powerDrag.startValue = S.power
		powerDrag.accumX = 0
	end
end)

UserInputService.InputEnded:Connect(function(input)
	-- UserInputState.Cancel is how Roblox reports an INTERRUPTED input: the touch was taken away by
	-- the system (a gesture, the notification shade, the app backgrounding) rather than released.
	-- There is no TouchCancelled event to listen for -- verifying this against the API dump is what
	-- exposed the original crash -- so the cancel case is detected here, on the same InputObject.
	if input.UserInputState == Enum.UserInputState.Cancel then
		clearTouchGestures()
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseButton1
		or input.UserInputType == Enum.UserInputType.MouseMovement then
		dragEnd()
		return
	end
	if input.UserInputType == Enum.UserInputType.Touch then
		touchArbiter:endTouch(input)
		if not touchArbiter:ownsPower() then
			powerDrag.startValue = nil
		end
	end
end)

-- A lost touchend must not leave the barrel owned by a finger that no longer exists.
--
-- NOTE ON THE REMOVED LINE: this used to be
--     UserInputService.TouchCancelled:Connect(clearTouchGestures)
-- which does not exist. It is not a deprecated alias, it is simply not a member of
-- UserInputService (verified against the Roblox API dump), so indexing it threw
--   "TouchCancelled is not a valid member of UserInputService"
-- at load time. Everything after that line -- the launcher-zone watcher, the E key handler and the
-- ClientReady handshake -- never ran, which is exactly why "Use Launcher" never appeared and E did
-- nothing.
--
-- There is no cancellation EVENT in Roblox. An interrupted touch is reported through the NORMAL
-- InputEnded event with UserInputState.Cancel, which is the documented way to detect it. So the
-- cancel path is handled inside InputEnded by inspecting the InputObject's state, rather than by
-- listening for an event that does not exist.
UserInputService.TouchEnded:Connect(function(input)
	touchArbiter:endTouch(input)
	if not touchArbiter:ownsPower() then
		powerDrag.startValue = nil
	end
end)

UserInputService.WindowFocusReleased:Connect(function()
	-- The app lost focus. No further touch events are guaranteed, so release everything now.
	clearTouchGestures()
end)

-- The notification shade or the Roblox menu opening is the other reliable interruption signal.
-- GuiService.MenuOpened is a documented event (checked against the API dump), so it is connected
-- directly. No pcall: if this ever raises, that is a real bug and it should be visible.
GuiService.MenuOpened:Connect(function()
	clearTouchGestures()
end)

-------------------------------------------------------------------------------------------------
-- Operator-deck proximity: drives the "Use Launcher" prompt
-------------------------------------------------------------------------------------------------
-- The server builds an invisible trigger volume over the deck. Standing in it (or very near it) is
-- what makes the prompt appear, so the player is never invited to press a key that does nothing.
--- Pure proximity test: is this character inside (or just at the edge of) the trigger volume?
--- Extracted from the Heartbeat callback so it can be tested directly rather than only inferred
--- from a running game. A nil root or part is NOT near -- that is the "no character / zone
--- destroyed" case and it must read as false, not error.
local NEAR_PAD_XZ = 2
local NEAR_PAD_Y = 6
local function isInsideZone(zone, root)
	if not (zone and zone.Parent and zone:IsA("BasePart")) then
		return false
	end
	if not (root and root:IsA("BasePart")) then
		return false
	end
	local rel = zone.CFrame:PointToObjectSpace(root.Position)
	return math.abs(rel.X) <= zone.Size.X / 2 + NEAR_PAD_XZ
		and math.abs(rel.Z) <= zone.Size.Z / 2 + NEAR_PAD_XZ
		and math.abs(rel.Y) <= zone.Size.Y / 2 + NEAR_PAD_Y
end

-- Resolve the nearest of the three server-built public cannon zones. The player still has a small
-- personal data/run folder, but the camp and stations are shared by everyone in the server.
local function findZone()
	local lanesRoot = workspace:FindFirstChild("CrashLabLanes")
	local world = lanesRoot and lanesRoot:FindFirstChild("SharedWorld")
	local static = world and world:FindFirstChild("Static")
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not static or not root then return nil end
	local nearest, nearestDistance = nil, math.huge
	for _, station in ipairs(Config.Cannons.stations) do
		local deck = static:FindFirstChild("ControlDeck_" .. station.id)
		local zone = deck and deck:FindFirstChild("LauncherZone")
		if zone and zone:IsA("BasePart") then
			local distance = (zone.Position - root.Position).Magnitude
			if distance < nearestDistance then
				nearest, nearestDistance = zone, distance
			end
		end
	end
	return nearest
end

local function clearZoneState()
	S.nearLauncher = false
	S.offDeckSince = nil
	ui.setNearLauncher(false)
end

local function watchZone()
	local zone = findZone()
	-- A nil-vs-nil comparison used to look like "unchanged" and returned early, so the very first
	-- call (before the lane replicated) skipped setup and never retried constructively. Only treat
	-- it as unchanged when there is a real part to compare, AND that part is still alive.
	local unchanged = (zone ~= nil) and (zone == zonePart) and zone.Parent ~= nil
	if unchanged then
		return
	end
	-- Tear down the old binding FIRST, so a replaced or destroyed zone can never leave a stale
	-- Heartbeat running against a dead instance.
	if zoneConn then
		zoneConn:Disconnect()
		zoneConn = nil
	end
	-- the previous zone's Destroying listener must go too, or every replacement leaks one
	if zoneDestroyConn then
		zoneDestroyConn:Disconnect()
		zoneDestroyConn = nil
	end
	zonePart = zone
	if not zone then
		clearZoneState()
		-- Say so once, not every retry: a missing zone means the launcher interaction silently
		-- cannot work, and that is worth seeing in Output rather than debugging a dead E key.
		if not zoneWarned then
			zoneWarned = true
			local lane = findLaneFolder()
			if lane then
				warn("[CrashLab] No shared CannonId zone found under Workspace.CrashLabLanes.SharedWorld.Static")
			end
		end
		return
	end
	zoneWarned = false
	-- The zone can be destroyed or replaced; drop the binding rather than polling a dead reference.
	zoneDestroyConn = zone.Destroying:Connect(function()
		if zoneConn then
			zoneConn:Disconnect()
			zoneConn = nil
		end
		if zonePart == zone then
			zonePart = nil
		end
		clearZoneState()
	end)
	local function refresh()
		-- If this part has been removed, this binding is obsolete: clean up and let the retry loop
		-- rebind to whatever replaced it.
		if zone.Parent == nil then
			if zoneConn then
				zoneConn:Disconnect()
				zoneConn = nil
			end
			if zonePart == zone then
				zonePart = nil
			end
			if zoneDestroyConn then
				zoneDestroyConn:Disconnect()
				zoneDestroyConn = nil
			end
			clearZoneState()
			return
		end
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		S.nearLauncher = isInsideZone(zone, root)
		ui.setNearLauncher(S.nearLauncher)
		-- Free movement while aiming means the player can walk off the deck. The framed camera is
		-- pinned to the launcher, so once they are clear of it we drop back to walking rather than
		-- leave them behind a camera that no longer follows them. A short grace period avoids
		-- exiting on the boundary jitter.
		if (S.launcherMode or S.cannonPending) and not S.nearLauncher then
			S.offDeckSince = S.offDeckSince or os.clock()
			if os.clock() - S.offDeckSince > 1.2 then
				S.offDeckSince = nil
				if S.launcherMode then
					leaveLauncher()
				else
					remotes.CannonStation:FireServer("release")
					S.cannonPending = false
					ui.toast("You left the line. Head back to a cannon when you’re ready!")
				end
			end
		else
			S.offDeckSince = nil
		end
	end
	zoneConn = RunService.Heartbeat:Connect(refresh)
	refresh()
end
-- Bind immediately if the lane already exists, then keep watching. The lane is streamed in after
-- the client starts and is destroyed and rebuilt when a player is re-laned, so this cannot be a
-- one-shot: it retries until the zone exists AND keeps checking afterwards so a replaced zone is
-- picked up. The interval backs off while there is nothing to bind, so an idle client on a dead
-- lane is not spinning every frame.
watchZone()
task.spawn(function()
	local interval = 0.25
	while player.Parent do
		local zone = findZone()
		local needRebind = (zone ~= nil and zone ~= zonePart) or (zone == nil and zonePart ~= nil)
		if needRebind then
			watchZone()
			interval = 0.25
		elseif zone == nil then
			-- nothing to bind yet: slow down, but never stop looking
			interval = math.min(interval * 1.5, 2)
		else
			interval = 0.5
		end
		task.wait(interval)
	end
end)

remotes.ClientReady:FireServer()
