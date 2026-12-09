--!nocheck
-- PlayerState.lua (ModuleScript) - builds and pushes the per-player snapshot (coins, tiers, bests, save status).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CrashLab = ReplicatedStorage:WaitForChild("CrashLab")
local Remotes = require(CrashLab:WaitForChild("Remotes")).server()

local DataService = require(script.Parent.DataService)
local LaneService = require(script.Parent.LaneService)
local CourseBuilder = require(script.Parent.CourseBuilder)

local PlayerState = {}

function PlayerState.snapshot(player)
	local lane = LaneService.get(player)
	local profile = DataService.get(player)
	if not lane then
		return nil
	end
	local data = profile and profile.data
	return {
		lane = lane.index,
		ready = profile ~= nil and profile.ready,
		status = profile and profile.status or "loading", -- loading | saved | session
		coins = data and data.coins or 0,
		powerLevel = data and data.powerLevel or 0,
		rebirths = data and data.rebirths or 0,
		petTier = data and data.petTier or 0,
		tiers = data and { spring = data.tiers.spring, rubber = data.tiers.rubber, bearings = data.tiers.bearings } or { spring = 0, rubber = 0, bearings = 0 },
		best = data and { distance = data.best.distance, props = data.best.props, score = data.best.score } or { distance = 0, props = 0, score = 0 },
		hat = data and data.hat or false,
		state = lane.state,
		yaw = lane.yaw,
		pitch = lane.pitch,
		power = lane.power,
	}
end

function PlayerState.push(player)
	if not player.Parent then
		return
	end
	local snap = PlayerState.snapshot(player)
	if not snap then
		return
	end
	Remotes.State:FireClient(player, snap)
	local lane = LaneService.get(player)
	if lane then
		CourseBuilder.updateBoards(lane, snap)
	end
end

function PlayerState.event(player, payload)
	if player.Parent then
		Remotes.RunEvent:FireClient(player, payload)
	end
end

return PlayerState
