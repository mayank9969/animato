--!nocheck
-- UpgradeService.lua (ModuleScript) - server-validated coin purchases.
-- The whole purchase runs without yielding, so two quick clicks cannot both succeed.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CrashLab = ReplicatedStorage:WaitForChild("CrashLab")
local Config = require(CrashLab:WaitForChild("Config"))

local DataService = require(script.Parent.DataService)
local LaneService = require(script.Parent.LaneService)
local RunController = require(script.Parent.RunController)
local PlayerState = require(script.Parent.PlayerState)

local UpgradeService = {}

local function toast(player, text)
	PlayerState.event(player, { t = "toast", text = text })
end

function UpgradeService.buy(player, id)
	if type(id) ~= "string" then
		return false
	end
	local item = Config.Upgrades.items[id]
	local profile = DataService.get(player)
	local lane = LaneService.get(player)
	if not profile or not profile.ready or not lane then
		return false
	end
	local data = profile.data
	if not item then
		if lane.state ~= "Ready" then return false end
		local config = Config.Progression
		local field, cost
		if id == "powerLevel" and data.powerLevel < config.maxPower then
			field, cost = "powerLevel", config.powerBaseCost * 2 ^ data.powerLevel
		elseif id == "petTier" then
			field, cost = "petTier", config.petCosts[data.petTier + 1]
		elseif id == "rebirths" and data.rebirths < config.maxRebirths and data.powerLevel >= 3 then
			field, cost = "rebirths", config.rebirthBaseCost * 2 ^ data.rebirths
		end
		if not cost or data.coins < cost then
			toast(player, "Check the coin and level requirements in Progression.")
			return false
		end
		data[field] += 1
		if field == "rebirths" then
			data.coins, data.powerLevel = 0, 0
		else
			data.coins -= cost
		end
		DataService.markDirty(profile)
		PlayerState.push(player)
		return true
	end
	local tier = data.tiers[id]
	if type(tier) ~= "number" or tier >= Config.Upgrades.maxTier then
		toast(player, item.name .. " is already maxed")
		return false
	end
	local cost = item.costs[tier + 1]
	if not cost or data.coins < cost then
		toast(player, "Not enough coins for " .. item.name)
		return false
	end

	data.coins = data.coins - cost
	data.tiers[id] = tier + 1
	DataService.markDirty(profile)

	RunController.refreshEquipment(lane) -- visuals + (if loaded) a new Buster with the new gear
	-- the client plays the "(installed)" beat only when the server confirms a real purchase
	PlayerState.event(player, { t = "upgraded", id = id, tier = tier + 1 })
	PlayerState.push(player)
	toast(player, string.format("%s tier %d installed!", item.name, tier + 1))
	return true
end

return UpgradeService
