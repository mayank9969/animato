--!nocheck
-- LaneService.lua (ModuleScript)
-- Gives every player a private copy of CRASHYARD (max 4 lanes) and releases it on leave.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("CrashLab"):WaitForChild("Config"))
local CourseBuilder = require(script.Parent.CourseBuilder)

local LaneService = {}

local byIndex = {}
local byPlayer = {}
local lanesRoot = nil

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

function LaneService.get(player)
	return byPlayer[player]
end

function LaneService.all()
	return byIndex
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

	local L = Config.Lanes
	local lane = {
		index = index,
		player = player,
		cf = CFrame.new(L.originX + (index - 1) * L.spacing, L.originY, L.originZ),
		state = "Loading", -- Loading | Ready | Flying | Resolved
		yaw = Config.Aim.defaultYaw,
		pitch = Config.Aim.defaultPitch,
		power = Config.Power.default,
		props = {},
		propConns = {},
		lastAim = 0,
		lastLaunch = 0,
	}

	local folder = Instance.new("Folder")
	folder.Name = "Lane" .. index
	folder:SetAttribute("Origin", lane.cf)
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

	CourseBuilder.buildStatic(lane)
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
function LaneService.release(player)
	local lane = byPlayer[player]
	if not lane then
		return
	end
	byPlayer[player] = nil
	byIndex[lane.index] = nil
	lane.state = "Released"
	if lane.folder then
		lane.folder:Destroy()
	end
end

return LaneService
