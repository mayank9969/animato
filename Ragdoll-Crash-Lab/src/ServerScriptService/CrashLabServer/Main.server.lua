--!nocheck
-- Main.server.lua (Script, ServerScriptService/CrashLabServer/Main)
-- Entry point: wires players, lanes, remotes, the run monitor and saving together.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CrashLab = ReplicatedStorage:WaitForChild("CrashLab")
local Config = require(CrashLab:WaitForChild("Config"))
local Remotes = require(CrashLab:WaitForChild("Remotes")).server()

local Build = require(script.Parent.Build)
local DataService = require(script.Parent.DataService)
local LaneService = require(script.Parent.LaneService)
local DummyBuilder = require(script.Parent.DummyBuilder)
local RunController = require(script.Parent.RunController)
local UpgradeService = require(script.Parent.UpgradeService)
local PlayerState = require(script.Parent.PlayerState)

Build.registerGroups()

-- cheerful daylight
Lighting.ClockTime = 14
Lighting.Brightness = 3
Lighting.Ambient = Color3.fromRGB(110, 120, 140)
Lighting.OutdoorAmbient = Color3.fromRGB(130, 140, 160)

local connections = {} -- per-player connections, cleaned on leave

local function placeCharacter(player, lane, character)
	local root = character:WaitForChild("HumanoidRootPart", 10)
	if root and lane.spawnCF and LaneService.get(player) == lane then
		character:PivotTo(lane.spawnCF)
	end
	local profile = DataService.get(player)
	if profile and profile.data.hat then
		DummyBuilder.attachHatToCharacter(character)
	end
	-- tell the client where we are so it restores camera/controls (or re-follows a run in progress)
	PlayerState.event(player, { t = "state", state = lane.state, yaw = lane.yaw, pitch = lane.pitch, power = lane.power, respawn = true })
	PlayerState.push(player)
end

local function onPlayerAdded(player)
	if LaneService.get(player) then
		return
	end
	local lane = LaneService.assign(player)
	if not lane then
		player:Kick("CRASHYARD is full (4 lanes max). Please join another server.")
		return
	end
	RunController.initLane(lane)

	local conns = {}
	connections[player] = conns
	conns[#conns + 1] = player.CharacterAdded:Connect(function(character)
		placeCharacter(player, lane, character)
	end)
	if player.Character then
		task.spawn(placeCharacter, player, lane, player.Character)
	end

	-- load saved data (yields; the lane is already playable visually, launching waits for data)
	task.spawn(function()
		DataService.load(player)
		if LaneService.get(player) ~= lane then
			return
		end
		RunController.refreshEquipment(lane)
		if player.Character then
			local profile = DataService.get(player)
			if profile and profile.data.hat then
				DummyBuilder.attachHatToCharacter(player.Character)
			end
		end
		PlayerState.push(player)
	end)
	PlayerState.push(player)
end

local function onPlayerRemoving(player)
	local conns = connections[player]
	if conns then
		for _, c in ipairs(conns) do
			c:Disconnect()
		end
		connections[player] = nil
	end
	local lane = LaneService.get(player)
	if lane then
		RunController.dispose(lane)
		LaneService.release(player) -- destroys lane, dummy, props, debris and frees the lane index
	end
	DataService.release(player) -- final save (skipped for temporary sessions)
end

---------------------------------------------------------------------
-- Remotes (every handler validates the sender and the arguments)
---------------------------------------------------------------------
Remotes.SetAim.OnServerEvent:Connect(function(player, yaw, pitch, power)
	RunController.setAim(player, yaw, pitch, power)
end)

Remotes.Launch.OnServerEvent:Connect(function(player, yaw, pitch, power)
	RunController.launch(player, yaw, pitch, power)
end)

Remotes.Reset.OnServerEvent:Connect(function(player)
	local lane = LaneService.get(player)
	if lane and os.clock() - (lane.lastReset or 0) > 0.25 then
		lane.lastReset = os.clock()
		RunController.reset(player)
	end
end)

Remotes.Buy.OnServerEvent:Connect(function(player, id)
	UpgradeService.buy(player, id)
end)

Remotes.ClientReady.OnServerEvent:Connect(function(player)
	local lane = LaneService.get(player)
	if lane then
		PlayerState.event(player, { t = "state", state = lane.state, yaw = lane.yaw, pitch = lane.pitch, power = lane.power })
		PlayerState.push(player)
	end
end)

---------------------------------------------------------------------
-- Run monitor + autosave
---------------------------------------------------------------------
RunService.Heartbeat:Connect(function(dt)
	RunController.step(dt)
end)

task.spawn(function()
	while true do
		task.wait(Config.Data.autosaveInterval)
		DataService.autosaveAll()
	end
end)

Players.PlayerAdded:Connect(onPlayerAdded)
Players.PlayerRemoving:Connect(onPlayerRemoving)
for _, player in ipairs(Players:GetPlayers()) do
	task.spawn(onPlayerAdded, player)
end

game:BindToClose(function()
	DataService.saveAllBlocking()
end)
