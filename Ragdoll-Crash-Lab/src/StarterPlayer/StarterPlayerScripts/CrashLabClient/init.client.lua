--!nocheck
-- CrashLabClient (LocalScript, StarterPlayerScripts/CrashLabClient)
-- Input (touch + keyboard), trajectory preview, camera mode switching, hit feedback.
-- The server stays authoritative: the client only requests SetAim / Launch / Reset / Buy.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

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

Effects.init()
Announcer.init(Config.Audio and Config.Audio.sounds or {})
Sfx.init()

local S = {
	yaw = Config.Aim.defaultYaw,
	pitch = Config.Aim.defaultPitch,
	state = "Loading",
	snap = nil,
	laneFolder = nil,
	dirty = false,
	lastSent = 0,
	welcomed = false,      -- cinematic A plays once per session
	springSeen = 0,        -- highest spring tier already celebrated
	guideAim = false,
	guideLaunched = false,
	hitSinceLaunch = false, -- so CRT lines only fire once per run
	crashCounted = 0,
	launcherMode = false,  -- true while aiming at the launcher, false while walking around
	nearLauncher = false,  -- standing on the operator deck (drives the "Use Launcher" prompt)
}

-- One reset request in flight at a time (the server also rejects duplicates).
local resetPending = false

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
	if S.laneFolder and S.laneFolder.Parent then
		return S.laneFolder
	end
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
	local startPos, velocity = LaunchMath.launchState(origin, S.yaw, S.pitch, S.snap.tiers.spring)
	local groundY = origin.Position.Y + Config.Launch.hoverHeight
	local points, landed = LaunchMath.trajectory(startPos, velocity, groundY, 69, 0.06)
	Effects.showPreview(points, landed)
end

local function setAim(yaw, pitch)
	yaw, pitch = LaunchMath.sanitizeAim(yaw, pitch, S.yaw, S.pitch)
	yaw, pitch = quantize(yaw), quantize(pitch)
	yaw = math.clamp(yaw, Config.Aim.yawMin, Config.Aim.yawMax)
	pitch = math.clamp(pitch, Config.Aim.pitchMin, Config.Aim.pitchMax)
	if yaw ~= S.yaw or pitch ~= S.pitch then
		S.yaw, S.pitch = yaw, pitch
		S.dirty = true
		ui.setAim(yaw, pitch)
		refreshPreview()
		if not S.guideAim then
			S.guideAim = true
			ui.guideAdvance(1)
		end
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
		if snap.best and snap.best.score and snap.best.score > 0 then
			Announcer.say("WEL-02")
		else
			Cinematics.welcome(Announcer, ui)
		end
		Announcer.resetQueue()
	end
	-- Cinematic B: first time the spring tier actually goes up
	local springTier = snap.tiers and snap.tiers.spring or 0
	if springTier > (S.springSeen or 0) then
		local first = (S.springSeen or 0) == 0
		S.springSeen = springTier
		Cinematics.springFitted(Announcer, ui)
		if not first then
			Announcer.say("UPG-02")
		end
		if not S.guideLaunched then
			S.guideLaunched = true
			ui.guideAdvance(2)
		end
		ui.guideAdvance(3)
	end
	-- Guide step 3 only unlocks once the wallet can afford tier 1
	if springTier < 1 and snap.coins and snap.coins >= Config.Upgrades.items.spring.costs[1] then
		ui.guideOfferUpgrade(true)
	end
end

local function applyState(state, yaw, pitch)
	S.state = state
	ui.setState(state, S.snap ~= nil and S.snap.ready == true)
	if state == "Ready" then
		S.hitSinceLaunch = false
		resetPending = false
		stopFallSfx() -- Try Again / Reset must never leave the whistle running
		Announcer.say("RST-01")
		if yaw and pitch then
			S.yaw, S.pitch = yaw, pitch
			ui.setAim(yaw, pitch)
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
	local folder = findLaneFolder()
	if not folder then
		return nil
	end
	local launcher = folder:FindFirstChild("Launcher")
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
	if not S.launcherMode then
		-- Still re-assert the default camera: this is the recovery path for errors and respawns.
		CameraRig.explore()
		return
	end
	S.launcherMode = false
	S.fy, S.fp = nil, nil
	ui.hold.yaw, ui.hold.pitch = 0, 0
	ui.setLauncherMode(false)
	CameraRig.explore()
	if not quiet then
		Sfx.play("uiClick")
	end
end

--- Put the player into the framed aiming view. Refuses outside a launchable Ready state.
local function enterLauncher()
	if S.launcherMode then
		return
	end
	if S.state ~= "Ready" then
		return
	end
	local lane = findLaneFolder()
	if not lane then
		return -- nothing to aim at yet; stay walking rather than freeze in a dead camera
	end
	S.launcherMode = true
	ui.setLauncherMode(true)
	CameraRig.ready(lane)
	ui.setPhotoMode(false)
	Sfx.play("uiClick")
end

local function launch()
	if S.state == "Ready" and ui.canLaunch then
		-- Launch overrides everything: cut presentation beats and the current PA line.
		Cinematics.cancelAll()
		Announcer.cancel()
		Announcer.say("LCH-01")
		-- The blast originates at the launcher, not at the camera: it should feel like it is
		-- happening in the world ahead of you.
		Sfx.launch(muzzlePosition())
		remotes.Launch:FireServer(S.yaw, S.pitch)
		-- Whistle while he flies. Attached to the torso so it travels with him; Sfx.loop pitches
		-- it from his speed and silences it once he is slow.
		local laneNow = findLaneFolder()
		local dummy = laneNow and laneNow:FindFirstChild("Dummy")
		local torso = dummy and dummy:FindFirstChild("Torso")
		stopFallSfx()
		if torso and torso:IsA("BasePart") then
			fallSfx = Sfx.loop("streamerFly", torso)
		end
		if not S.guideLaunched then
			S.guideLaunched = true
			ui.guideAdvance(2)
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

ui = UI.create({
	onClick = function()
		Sfx.ui("uiClick")
	end,
	onLaunch = launch,
	onReset = reset,
	onEnterLauncher = enterLauncher,
	onExitLauncher = leaveLauncher,
	onBuy = function(id)
		remotes.Buy:FireServer(id)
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
		Sfx.masterVolume = muted and 0 or 1
		-- Muting must silence what is ALREADY playing, not just the next cue.
		if muted then
			Sfx.reset()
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
	ui.setAudioStatus(Sfx.summary())
end

remotes.State.OnClientEvent:Connect(function(snap)
	S.snap = snap
	ui.setSnapshot(snap)
	onSnapshot(snap)
	if S.state == "Loading" or snap.state ~= S.state then
		applyState(snap.state, snap.yaw, snap.pitch)
	else
		ui.setState(S.state, snap.ready)
		refreshPreview()
	end
end)

remotes.RunEvent.OnClientEvent:Connect(function(ev)
	if type(ev) ~= "table" then
		return
	end
	if ev.t == "state" then
		-- A server-flagged respawn means the character is being rebuilt: drop aiming first so the new
		-- character gets the default camera and controls instead of a Scriptable camera nobody owns.
		if ev.respawn then
			leaveLauncher(true)
		end
		applyState(ev.state, ev.yaw, ev.pitch)
		if ev.respawn and ev.state == "Ready" then
			CameraRig.explore()
		end
		if ev.phrase and ev.state == "Ready" and not ev.respawn then
			ui.toast(ev.phrase, Color3.fromRGB(255, 255, 255))
		end
	elseif ev.t == "progress" then
		ui.setLiveRun(ev.distance, ev.score)
	elseif ev.t == "hit" then
		local color = (ev.kind == "Sign") and Color3.fromRGB(255, 90, 60) or Color3.fromRGB(255, 220, 40)
		local tag = (ev.kind == "Sign") and "SIGN" or string.upper(ev.kind or "")
		Effects.popup(ev.pos, "+" .. ev.points .. " " .. tag, color)
		-- Every confirmed impact gets its own material sound at the contact point. Sfx bounds the
		-- rate itself (12 live sounds, 45 ms per-cue gap), so a frame with several hits cannot
		-- turn into a pile-up.
		Sfx.hit(ev.kind, ev.pos)
		if not S.hitSinceLaunch then
			S.hitSinceLaunch = true
			Effects.dust(ev.pos)
			CameraRig.impulse(0.1)
			-- The "that connected" confirmation: once per run, on the first scoring impact. The
			-- per-prop material sound already fired above, so this is a reaction, not a repeat.
			if (ev.points or 0) > 0 then
				Sfx.play("goodShot")
			end
		end
		if ev.kind == "Crate" then
			S.crashCounted = (S.crashCounted or 0) + 1
			Announcer.say(S.crashCounted >= 3 and "CRT-02" or "CRT-01")
		elseif ev.kind == "Pin" then
			Announcer.say("PIN-01")
		elseif ev.kind == "Sign" then
			Cinematics.signShattered(Announcer, ui)
		else
			Announcer.say("MIS-02")
		end
	elseif ev.t == "result" then
		if ev.reason == "abort" and ev.manualResult ~= true then
			ui.toast(string.format("Run ended: %d pts, +%d coins", ev.result.total, ev.result.coins), Color3.fromRGB(255, 255, 255))
		else
			ui.showResult(ev)
			-- The "good" confirmation. newBest is the loud one; a run that scored anything gets the
			-- coin tally; a wiped-out run gets nothing triumphant at all.
			local scored = (ev.result.total or 0) > 0
			local landed = ev.result.landing ~= nil
			local resultPos = bodyPosition()
			-- The dummy meeting the ground is its own event, separate from the score, and it plays
			-- FIRST so the landing reads before any reward. Exactly one ground cue fires: a clean
			-- landing on a pad is the same recording at a different mix, not a second thud, and a
			-- run that scored nothing gets the deliberately softer miss cue instead.
			if landed then
				Sfx.play("landing", resultPos)
			elseif scored then
				Sfx.play("bodyFall", resultPos)
			else
				Sfx.play("missThud", resultPos)
			end
			if ev.newBest and (ev.newBest.distance or ev.newBest.score) then
				Announcer.say("BST-01")
				Sfx.play("newBest")
				Sfx.play("coinTally")
			elseif ev.hatUnlocked then
				Announcer.say("SGN-02")
				Sfx.play("newBest")
				Sfx.play("coinTally")
			elseif scored then
				Announcer.say(ev.result.distance < 60 and "MIS-03" or "MIS-01")
				Sfx.play("goodShot")
				Sfx.play("coinTally")
			else
				Announcer.say("MIS-01")
			end
		end
	elseif ev.t == "upgraded" then
		-- server-confirmed purchase: play the "(installed)" presentation beat
		Announcer.say("UPG-01")
		Sfx.play("upgrade")
		ui.toast("Upgrade installed!", Color3.fromRGB(140, 255, 170))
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
		if dy ~= 0 or dp ~= 0 then
			-- accumulate unquantized so slow frame deltas still add up
			S.fy = (S.fy or S.yaw) + dy
			S.fp = (S.fp or S.pitch) + dp
			setAim(S.fy, S.fp)
		else
			S.fy, S.fp = nil, nil
		end
		if S.dirty and now - S.lastSent >= Config.Aim.sendInterval then
			S.dirty = false
			S.lastSent = now
			remotes.SetAim:FireServer(S.yaw, S.pitch)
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
-- Operator-deck proximity: drives the "Use Launcher" prompt
-------------------------------------------------------------------------------------------------
-- The server builds an invisible trigger volume over the deck. Standing in it (or very near it) is
-- what makes the prompt appear, so the player is never invited to press a key that does nothing.
local zoneConn, zonePart = nil, nil
local function watchZone()
	local lane = findLaneFolder()
	local deck = lane and lane:FindFirstChild("ControlDeck")
	local zone = deck and deck:FindFirstChild("LauncherZone")
	if zone == zonePart then
		return
	end
	if zoneConn then
		zoneConn:Disconnect()
		zoneConn = nil
	end
	zonePart = zone
	if not (zone and zone:IsA("BasePart")) then
		S.nearLauncher = false
		ui.setNearLauncher(false)
		return
	end
	local function refresh()
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if not (root and root:IsA("BasePart")) then
			S.nearLauncher = false
		else
			-- Local-space test against the trigger volume, padded slightly so the prompt does not
			-- flicker as the player walks along its edge.
			local rel = zone.CFrame:PointToObjectSpace(root.Position)
			S.nearLauncher = math.abs(rel.X) <= zone.Size.X / 2 + 2
				and math.abs(rel.Z) <= zone.Size.Z / 2 + 2
				and math.abs(rel.Y) <= zone.Size.Y / 2 + 6
		end
		ui.setNearLauncher(S.nearLauncher)
	end
	zoneConn = RunService.Heartbeat:Connect(refresh)
	refresh()
end
watchZone()
-- The lane is streamed in after the client starts; re-check occasionally until it is there.
task.spawn(function()
	for _ = 1, 60 do
		if zonePart then
			return
		end
		task.wait(0.5)
		watchZone()
	end
end)

remotes.ClientReady:FireServer()
