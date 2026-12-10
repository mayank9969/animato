--!nocheck
-- LaneService.lua (ModuleScript)
-- Gives each player private run/expedition state in one shared CRASHYARD, then releases it on leave.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("CrashLab"):WaitForChild("Config"))
local CourseBuilder = require(script.Parent.CourseBuilder)

local LaneService = {}

local byIndex = {}
local byPlayer = {}
local lanesRoot = nil
local sharedWorld = nil

local function getRoot()
	if lanesRoot and lanesRoot.Parent then
		return lanesRoot
	end
	lanesRoot = workspace:FindFirstChild("CrashLabLanes")
	if not lanesRoot then
		lanesRoot = Instance.new("Folder")
		lanesRoot.Name = "CrashLabLanes"
		lanesRoot.Parent = workspace
	end
	return lanesRoot
end

local function getSharedWorld()
	if sharedWorld and sharedWorld.folder and sharedWorld.folder.Parent then
		return sharedWorld
	end
	local worldFolder = Instance.new("Folder")
	worldFolder.Name = "SharedWorld"
	worldFolder.Parent = getRoot()
	local L = Config.Lanes
	sharedWorld = {
		cf = CFrame.new(L.originX, L.originY, L.originZ),
		folder = worldFolder,
		windX = math.random(Config.Wind.min, Config.Wind.max),
		communityEggs = 0,
		communityMilestone = 0,
	}
	worldFolder:SetAttribute("Origin", sharedWorld.cf)
	CourseBuilder.buildStatic(sharedWorld)
	return sharedWorld
end

function LaneService.sharedWorld()
	return sharedWorld
end

function LaneService.get(player)
	return byPlayer[player]
end

function LaneService.all()
	return byIndex
end

-- True when every lane is in use. Callers use this to greet a player with a clear message instead
-- of letting them into a lane-less server.
function LaneService.isFull()
	for i = 1, Config.Lanes.max do
		if not byIndex[i] then
			return false
		end
	end
	return true
end

-- How many lanes are free right now.
function LaneService.freeCount()
	local n = 0
	for i = 1, Config.Lanes.max do
		if not byIndex[i] then
			n = n + 1
		end
	end
	return n
end

-- Returns a lane, or nil when all lanes are taken.
function LaneService.assign(player)
	if byPlayer[player] then
		return byPlayer[player]
	end
	local index = nil
	for i = 1, Config.Lanes.max do
		if not byIndex[i] then
			index = i
			break
		end
	end
	if not index then
		return nil
	end

	local world = getSharedWorld()
	local lane = {
		index = index,
		player = player,
		cf = world.cf,
		static = world.static,
		nests = world.nests,
		stations = world.stations,
		spawnPart = world.spawnPart,
		expedition = { carried = {}, state = "Hub" },
		state = "Loading", -- each player's run state is private; the environment is shared
		yaw = Config.Aim.defaultYaw,
		pitch = Config.Aim.defaultPitch,
		power = Config.Power.default,
		props = {},
		propConns = {},
		lastAim = 0,
		lastLaunch = 0,
		windX = world.windX,
		windLabel = nil,
	}

	local folder = Instance.new("Folder")
	folder.Name = "Lane" .. index
	local spawnSlot = index - 1
	local spawnColumn = spawnSlot % 7
	local spawnRow = math.floor(spawnSlot / 7)
	local spawnX = -48 + spawnColumn * 16
	local spawnD = spawnRow == 0 and -53 or -38
	lane.spawnCF = lane.cf * CFrame.new(spawnX, 3.5, -spawnD)
	folder:SetAttribute("Origin", lane.cf)
	folder:SetAttribute("CourseOrigin", lane.cf)
	folder:SetAttribute("OwnerUserId", player.UserId)
	lane.folder = folder
	lane.propsFolder = Instance.new("Folder")
	lane.propsFolder.Name = "Props"
	lane.propsFolder.Parent = folder
	lane.dummyFolder = Instance.new("Folder")
	lane.dummyFolder.Name = "Dummy"
	lane.dummyFolder.Parent = folder
	lane.debris = Instance.new("Folder")
	lane.debris.Name = "Debris"
	lane.debris.Parent = folder
	folder.Parent = getRoot()

	byIndex[index] = lane
	byPlayer[player] = lane
	player:SetAttribute("LaneIndex", index)
	pcall(function()
		player.RespawnLocation = lane.spawnPart
	end)
	return lane
end

-- Frees the lane index and destroys everything in it.
--
-- Release is written to be IDEMPOTENT and to free the SLOT even if the teardown fails: a lane that
-- is destroyed but never un-indexed would permanently remove a slot from a 4-slot server, which is
-- the worst possible failure mode under a rapid join/leave cycle. The index is therefore cleared
-- before anything that can yield or error.
function LaneService.release(player)
	local lane = byPlayer[player]
	if not lane then
		return false
	end
	byPlayer[player] = nil
	byPlayer[lane.player] = nil -- a stale alias (e.g. the player table replaced) must not keep it
	-- Only clear the index if it is still OUR lane. If another player was assigned the same index in
	-- the meantime (which would be a double-allocation bug), clearing it would evict them and hand
	-- the slot to nobody -- worse than leaving the owner in place.
	if byIndex[lane.index] == lane then
		byIndex[lane.index] = nil
	end
	if lane.station and lane.station.owner == player then
		lane.station.owner = nil
		if lane.station.zone then
			lane.station.zone:SetAttribute("Busy", false)
			lane.station.zone:SetAttribute("OwnerUserId", nil)
		end
		if lane.station.statusLabel then
			lane.station.statusLabel.Text = string.upper(lane.station.id) .. " CANNON  |  FREE"
		end
	end
	lane.state = "Released"
	lane.run = nil
	lane.propConns = {}

	-- Hand the spawn back and clear the player's lane attribute, so a player who somehow survives
	-- the release (a rejoin with the same instance) does not spawn into a destroyed lane.
	pcall(function()
		if player.RespawnLocation == lane.spawnPart then
			player.RespawnLocation = nil
		end
		player:SetAttribute("LaneIndex", nil)
	end)

	if lane.folder then
		pcall(function()
			lane.folder:Destroy()
		end)
		lane.folder = nil
	end
	return true
end

return LaneService
