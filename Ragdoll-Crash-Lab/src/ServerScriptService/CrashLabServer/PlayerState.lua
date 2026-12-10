--!nocheck
-- PlayerState.lua (ModuleScript) - builds and pushes the per-player snapshot (coins, tiers, bests, save status).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CrashLab = ReplicatedStorage:WaitForChild("CrashLab")
local Config = require(CrashLab:WaitForChild("Config"))
local Remotes = require(CrashLab:WaitForChild("Remotes")).server()

local DataService = require(script.Parent.DataService)
local LaneService = require(script.Parent.LaneService)
local CourseBuilder = require(script.Parent.CourseBuilder)

local PlayerState = {}

local function effectivePet(data)
	if not data or not data.equippedPetUid then return nil end
	for _, entry in ipairs(data.petInventory or {}) do
		if entry.uid == data.equippedPetUid then
			local spec = Config.PetDispenser and Config.PetDispenser.pets[entry.id]
			if spec then return { id = entry.id, uid = entry.uid, type = spec.perkType, value = spec.perkValue, label = spec.perkLabel } end
		end
	end
	return nil
end

local function effectiveRunSpeed(player, data)
	local speed = 16 + ((data and data.trainSpeed) or 0)
	local perk = effectivePet(data)
	if perk and perk.type == "speed" then speed *= (1 + perk.value) end
	local lane = LaneService.get(player)
	if lane and lane.expedition and #lane.expedition.carried > 1 then speed *= 0.82 end
	return math.clamp(speed, 8, 40)
end

function PlayerState.applyCharacter(player, character)
	local profile = DataService.get(player)
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid then return end
	humanoid.WalkSpeed = effectiveRunSpeed(player, profile and profile.data)
end

function PlayerState.snapshot(player)
	local lane = LaneService.get(player)
	local profile = DataService.get(player)
	local world = LaneService.sharedWorld()
	if not lane then
		return nil
	end
	local data = profile and profile.data
	local dailySnapshot = nil
	if data and data.daily then
		for _, challenge in ipairs(Config.DailyChallenges or {}) do
			if challenge.id == data.daily.id then
				dailySnapshot = {
					title = challenge.title,
					progress = data.daily.progress or 0,
					target = challenge.target,
					reward = challenge.reward,
					complete = data.daily.claimed == true,
				}
				break
			end
		end
	end
	return {
		lane = lane.index,
		ready = profile ~= nil and profile.ready,
		status = profile and profile.status or "loading", -- loading | new | unsaved | saving | saved | failed | session
		dirty = profile and profile.dirty == true or false,
		studioSession = DataService.isStudioSession(),
		coins = data and data.coins or 0,
		settings = data and data.settings or { music = true, soundEffects = true, cameraShake = true, reducedMotion = false, showPets = true, showGuidance = true },
		powerLevel = data and data.powerLevel or 0,
		rebirths = data and data.rebirths or 0,
		petTier = data and data.petTier or 0,
		tiers = data and {
			power = data.tiers.power or 0, speed = data.tiers.speed or 0, luck = data.tiers.luck or 0,
			carry = data.tiers.carry or 0, hatch = data.tiers.hatch or 0,
			spring = data.tiers.spring or 0, rubber = data.tiers.rubber or 0, bearings = data.tiers.bearings or 0,
		} or { power = 0, speed = 0, luck = 0, carry = 0, hatch = 0, spring = 0, rubber = 0, bearings = 0 },
		petInventory = data and data.petInventory or {},
		equippedPetUid = data and data.equippedPetUid or nil,
		bankedEggs = data and data.bankedEggs or {},
		lastTrip = data and data.lastTrip or nil,
		incubating = data and data.incubating or nil,
		hatchedCreatures = data and data.hatchedCreatures or {},
		trainSpeed = data and data.trainSpeed or 0,
		discoveredNests = data and data.discoveredNests or {},
		carriedEggs = lane.expedition and lane.expedition.carried or {},
		expeditionState = lane.expedition and lane.expedition.state or "Hub",
		windX = lane.windX or 0,
		windLabel = math.abs(lane.windX or 0) < 1 and "Calm" or ((lane.windX or 0) > 0 and "Right" or "Left"),
		dailyChallenge = dailySnapshot,
		communityEggs = world and (world.communityEggs or 0) or 0,
		communityTarget = Config.CommunityGoal and Config.CommunityGoal.eggsPerMilestone or 12,
		communityReward = Config.CommunityGoal and Config.CommunityGoal.rewardCoins or 35,
		effectivePetPerk = effectivePet(data),
		effectiveRunSpeed = effectiveRunSpeed(player, data),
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
