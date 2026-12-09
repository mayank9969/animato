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

Effects.init()
Announcer.init(Config.Audio and Config.Audio.sounds or {})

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
}

-- One reset request in flight at a time (the server also rejects duplicates).
local resetPending = false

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
		Announcer.say("RST-01")
		if yaw and pitch then
			S.yaw, S.pitch = yaw, pitch
			ui.setAim(yaw, pitch)
		end
		local lane = findLaneFolder()
		-- Ready view: re-applied every frame by CameraRig, not a one-shot CFrame.
		if lane then
			CameraRig.ready(lane)
		else
			CameraRig.restore()
		end
		ui.setPhotoMode(false)
		refreshPreview()
	elseif state == "Flying" or state == "Resolved" then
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

local function launch()
	if S.state == "Ready" and ui.canLaunch then
		-- Launch overrides everything: cut presentation beats and the current PA line.
		Cinematics.cancelAll()
		Announcer.cancel()
		Announcer.say("LCH-01")
		remotes.Launch:FireServer(S.yaw, S.pitch)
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
	onLaunch = launch,
	onReset = reset,
	onBuy = function(id)
		remotes.Buy:FireServer(id)
	end,
	onReducedMotion = function(on)
		CameraRig.reducedMotion = on
		Effects.reducedMotion = on
		Cinematics.setReducedMotion(on)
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
		applyState(ev.state, ev.yaw, ev.pitch)
		if ev.respawn and ev.state == "Ready" then
			CameraRig.restore()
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
		if not S.hitSinceLaunch then
			S.hitSinceLaunch = true
			Effects.dust(ev.pos)
			CameraRig.impulse(0.1)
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
			if ev.newBest and (ev.newBest.distance or ev.newBest.score) then
				Announcer.say("BST-01")
			elseif ev.hatUnlocked then
				Announcer.say("SGN-02")
			else
				Announcer.say(ev.result.distance < 60 and "MIS-03" or "MIS-01")
			end
		end
	elseif ev.t == "upgraded" then
		-- server-confirmed purchase: play the "(installed)" presentation beat
		Announcer.say("UPG-01")
		ui.toast("Upgrade installed!", Color3.fromRGB(140, 255, 170))
	elseif ev.t == "toast" then
		ui.toast(ev.text, Color3.fromRGB(255, 255, 255))
	end
end)

-- Interruption safety: a new character always gets the normal camera and controls back.
player.CharacterAdded:Connect(function()
	if S.state ~= "Flying" and S.state ~= "Resolved" then
		-- re-assert the ready view after the character spawn system resets the camera
		CameraRig.respawnHandled(findLaneFolder())
	end
end)

---------------------------------------------------------------------
-- Held buttons + keyboard
---------------------------------------------------------------------
RunService.Heartbeat:Connect(function(dt)
	if S.state == "Ready" then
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
	if input.KeyCode == Enum.KeyCode.F or input.KeyCode == Enum.KeyCode.Return then
		launch()
	elseif input.KeyCode == Enum.KeyCode.R then
		reset()
	end
end)

remotes.ClientReady:FireServer()
