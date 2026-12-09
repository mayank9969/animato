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

Effects.init()

local S = {
	yaw = Config.Aim.defaultYaw,
	pitch = Config.Aim.defaultPitch,
	state = "Loading",
	snap = nil,
	laneFolder = nil,
	dirty = false,
	lastSent = 0,
}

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
	local index = S.snap and S.snap.lane
	if root and index then
		S.laneFolder = root:FindFirstChild("Lane" .. index)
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
	end
end

---------------------------------------------------------------------
-- State handling
---------------------------------------------------------------------
local function applyState(state, yaw, pitch)
	S.state = state
	ui.setState(state, S.snap ~= nil and S.snap.ready == true)
	if state == "Ready" then
		if yaw and pitch then
			S.yaw, S.pitch = yaw, pitch
			ui.setAim(yaw, pitch)
		end
		CameraRig.restore()
		refreshPreview()
	elseif state == "Flying" or state == "Resolved" then
		Effects.hidePreview()
		local folder = findLaneFolder()
		if folder then
			CameraRig.follow(folder)
		end
	end
end

local function launch()
	if S.state == "Ready" and ui.canLaunch then
		remotes.Launch:FireServer(S.yaw, S.pitch)
	end
end

local function reset()
	remotes.Reset:FireServer()
end

ui = UI.create({
	onLaunch = launch,
	onReset = reset,
	onBuy = function(id)
		remotes.Buy:FireServer(id)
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
		ui.setRun(ev.distance, ev.score)
	elseif ev.t == "hit" then
		local color = (ev.kind == "Sign") and Color3.fromRGB(255, 90, 60) or Color3.fromRGB(255, 220, 40)
		Effects.popup(ev.pos, "+" .. ev.points, color, 200)
		Effects.stars(ev.pos)
		ui.toast(ev.text or "Safety Third!", color)
	elseif ev.t == "result" then
		if ev.reason == "abort" then
			ui.toast(string.format("Run ended: %d pts, +%d coins", ev.result.total, ev.result.coins), Color3.fromRGB(255, 255, 255))
		else
			ui.showResult(ev)
			ui.toast(ev.phrase or "", Color3.fromRGB(255, 220, 40))
		end
	elseif ev.t == "toast" then
		ui.toast(ev.text, Color3.fromRGB(255, 255, 255))
	end
end)

-- Interruption safety: a new character always gets the normal camera and controls back.
player.CharacterAdded:Connect(function()
	if S.state ~= "Flying" and S.state ~= "Resolved" then
		CameraRig.restore()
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
