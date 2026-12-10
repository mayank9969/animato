-- Server-authoritative Egg-Retrieval Expedition, Treadmill, and Hatchery service.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CrashLab = ReplicatedStorage:WaitForChild("CrashLab")
local Config = require(CrashLab:WaitForChild("Config"))
local Remotes = require(CrashLab:WaitForChild("Remotes")).server()

local DataService = require(script.Parent.DataService)
local PlayerState = require(script.Parent.PlayerState)

local ExpeditionService = {}
local active = {} -- [player] = { state = "Hub", carried = {}, takenNests = {} }

local function getExp(player)
	if not active[player] then
		active[player] = { state = "Hub", carried = {}, takenNests = {} }
	end
	return active[player]
end

local function effectiveHatchMult(data)
	local mult = 1 + (data.tiers.hatch or 0) * 0.15
	if data.equippedPetUid and Config.PetDispenser then
		for _, entry in ipairs(data.petInventory or {}) do
			if entry.uid == data.equippedPetUid then
				local p = Config.PetDispenser.pets[entry.id]
				if p and p.perkType == "hatch" then
					mult = mult + p.perkValue
				end
				break
			end
		end
	end
	return mult
end

function ExpeditionService.trainSpeed(player)
	local profile = DataService.get(player)
	if not profile or not profile.ready then
		return false
	end
	local data = profile.data
	if (data.trainSpeed or 0) >= 20 then
		return false
	end
	data.trainSpeed = (data.trainSpeed or 0) + 0.5
	DataService.markDirty(profile)
	PlayerState.push(player)
	return true
end

function ExpeditionService.startIncubation(player, eggIndex)
	local profile = DataService.get(player)
	if not profile or not profile.ready then
		return false
	end
	local data = profile.data
	if data.incubating then
		return false
	end
	data.bankedEggs = data.bankedEggs or {}
	local idx = tonumber(eggIndex) or 1
	local eggId = data.bankedEggs[idx]
	if not eggId then
		return false
	end
	local nest = Config.Nests.items[eggId]
	local baseDuration = nest and nest.hatchSeconds or 12
	local duration = math.max(3, math.floor(baseDuration / effectiveHatchMult(data)))
	table.remove(data.bankedEggs, idx)
	data.incubating = {
		eggId = eggId,
		startedAt = os.time(),
		duration = duration,
	}
	DataService.markDirty(profile)
	PlayerState.push(player)
	return true
end

function ExpeditionService.collectHatchery(player)
	local profile = DataService.get(player)
	if not profile or not profile.ready then
		return 0
	end
	local data = profile.data
	local now = os.time()
	if data.incubating and now >= (data.incubating.startedAt + data.incubating.duration) then
		data.hatchedCreatures = data.hatchedCreatures or {}
		table.insert(data.hatchedCreatures, {
			eggId = data.incubating.eggId,
			hatchedAt = now,
			lastCollect = now,
		})
		data.incubating = nil
	end
	local total = 0
	for _, c in ipairs(data.hatchedCreatures or {}) do
		local nest = Config.Nests.items[c.eggId]
		local rate = nest and nest.coinRate or 3
		local elapsed = math.max(0, now - (c.lastCollect or now))
		local earned = math.min(500, elapsed * rate)
		if earned > 0 then
			total = total + earned
			c.lastCollect = now
		end
	end
	if total > 0 then
		data.coins = math.min(data.coins + total, Config.Data.maxCoins)
		DataService.markDirty(profile)
		PlayerState.push(player)
	end
	return total
end

function ExpeditionService.pickupEgg(player, nestId)
	local profile = DataService.get(player)
	if not profile or not profile.ready then
		return false
	end
	local exp = getExp(player)
	if exp.takenNests[nestId] then
		return false
	end
	local cap = 1 + (profile.data.tiers.carry or 0)
	if #exp.carried >= cap then
		return false
	end
	exp.takenNests[nestId] = true
	table.insert(exp.carried, nestId)
	exp.state = "Chased"
	Remotes.ExpeditionEvent:FireClient(player, { t = "pickup", nestId = nestId, carried = exp.carried })
	return true
end

function ExpeditionService.onCaptured(player)
	local exp = getExp(player)
	exp.carried = {}
	exp.takenNests = {}
	exp.state = "Hub"
	Remotes.ExpeditionEvent:FireClient(player, { t = "captured" })
end

function ExpeditionService.onSafeReturn(player)
	local profile = DataService.get(player)
	local exp = getExp(player)
	if not profile or not profile.ready or #exp.carried == 0 then
		return 0
	end
	local data = profile.data
	data.bankedEggs = data.bankedEggs or {}
	data.discoveredNests = data.discoveredNests or {}
	local count = #exp.carried
	for _, nestId in ipairs(exp.carried) do
		table.insert(data.bankedEggs, nestId)
		data.discoveredNests[nestId] = true
	end
	exp.carried = {}
	exp.takenNests = {}
	exp.state = "Hub"
	DataService.markDirty(profile)
	PlayerState.push(player)
	Remotes.ExpeditionEvent:FireClient(player, { t = "returned", banked = count })
	return count
end

function ExpeditionService.init()
	Remotes.TrainSpeed.OnServerEvent:Connect(function(player)
		ExpeditionService.trainSpeed(player)
	end)
	Remotes.StartIncubation.OnServerEvent:Connect(function(player, eggIndex)
		ExpeditionService.startIncubation(player, eggIndex)
	end)
	Remotes.CollectHatchery.OnServerEvent:Connect(function(player)
		ExpeditionService.collectHatchery(player)
	end)
	Players.PlayerRemoving:Connect(function(player)
		active[player] = nil
	end)
end

return ExpeditionService
