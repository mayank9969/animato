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
local PetService = require(script.Parent.PetService)
PetService.init()
local ExpeditionService = require(script.Parent.ExpeditionService)
ExpeditionService.init()
local PlayerState = require(script.Parent.PlayerState)
local StudioQAService = require(script.Parent.StudioQAService)
StudioQAService.init()

Build.registerGroups()

-- A 4-lane server with a larger player allowance would put people into a lane-less server, so say
-- so plainly at startup rather than leaving it to be discovered in a live session.
do
	local ok, maxPlayers = pcall(function()
		return Players.MaxPlayers
	end)
	if ok and type(maxPlayers) == "number" and maxPlayers > Config.Lanes.max then
		warn(string.format(
			"[CrashLab] Server Size is %d but only %d lanes exist. Set Server Size to %d (or fewer) so nobody arrives without a lane.",
			maxPlayers, Config.Lanes.max, Config.Lanes.max))
	end
end

-- cheerful daylight
Lighting.ClockTime = 14
Lighting.Brightness = 3
Lighting.Ambient = Color3.fromRGB(110, 120, 140)
Lighting.OutdoorAmbient = Color3.fromRGB(130, 140, 160)

local connections = {} -- per-player connections, cleaned on leave
local settingsRequestAt = {}

local function placeCharacter(player, lane, character)
	local root = character:WaitForChild("HumanoidRootPart", 10)
	if root and lane.spawnCF and LaneService.get(player) == lane then
		character:PivotTo(lane.spawnCF)
	end
	PlayerState.applyCharacter(player, character)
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
		-- Every lane is taken. A brand new player would otherwise drop into a lane-less server with
		-- no spawn and no controls, which reads as a broken game rather than a busy one, so they are
		-- told plainly and returned to whatever server they came from.
		--
		-- NOTE: this path is only reachable if Roblox lets more than Config.Lanes.max players into
		-- the server (a misconfigured max player count). The real defence is the place's Server
		-- Size, which MUST be <= Config.Lanes.max; Main warns loudly at startup if it is not.
		warn(string.format("[CrashLab] %s arrived but all %d lanes are taken", player.Name, Config.Lanes.max))
		player:Kick(string.format("CRASHYARD is full (%d lanes). Please join another server.", Config.Lanes.max))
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
		PetService.syncAttribute(player)
		if player.Character then
			PlayerState.applyCharacter(player, player.Character)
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
	settingsRequestAt[player] = nil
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
local allowedSettings = { music = true, soundEffects = true, cameraShake = true, reducedMotion = true, showPets = true, showGuidance = true }
Remotes.UpdateSettings.OnServerEvent:Connect(function(player, changes)
	local profile = DataService.get(player)
	if not profile or not profile.ready or type(changes) ~= "table" then return end
	local now = os.clock()
	if now - (settingsRequestAt[player] or 0) < 0.08 then return end
	settingsRequestAt[player] = now
	profile.data.settings = profile.data.settings or {}
	local changed = false
	for key in pairs(allowedSettings) do
		local value = changes[key]
		if type(value) == "boolean" then
			profile.data.settings[key] = value
			changed = true
		end
	end
	if changed then
		DataService.markDirty(profile)
		PlayerState.push(player)
	end
end)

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

-- Cosmetic selection. Presentation only: it cannot pay, score, unlock or persist anything, so the
-- worst a spammer can do is change their own Buster's hat. Rate-limited all the same, because a
-- rebuild per event would be free work for a client to ask for.
Remotes.Cosmetic.OnServerEvent:Connect(function(player, id)
	if type(id) ~= "string" then
		return
	end
	local lane = LaneService.get(player)
	if not lane then
		return
	end
	local now = os.clock()
	if now - (lane.lastCosmetic or 0) < 0.4 then
		return
	end
	lane.lastCosmetic = now
	RunController.setCosmetic(lane, id)
	PlayerState.event(player, { t = "cosmetic", id = lane.cosmetic })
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
