-- Server-owned Pet Dispenser hatching, inventory, and equip service.
-- All rolls, costs, inventory capacity, equip state, and rewards are server-validated.

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local CrashLab = ReplicatedStorage:WaitForChild("CrashLab")
local Config = require(CrashLab:WaitForChild("Config"))
local Remotes = require(CrashLab:WaitForChild("Remotes")).server()

local DataService = require(script.Parent.DataService)
local LaneService = require(script.Parent.LaneService)
local PlayerState = require(script.Parent.PlayerState)

local PetService = {}
local inFlight = {}

local function rollPet()
	local P = Config.PetDispenser
	local total = 0
	for _, id in ipairs(P.order) do
		total = total + (P.pets[id].weight or 0)
	end
	local pick = math.random() * total
	local acc = 0
	for _, id in ipairs(P.order) do
		acc = acc + (P.pets[id].weight or 0)
		if pick <= acc then
			return id
		end
	end
	return P.order[1]
end

local function inDispenserRange(player, lane)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root then
		return false
	end
	local dispenser = lane and lane.folder and lane.folder:FindFirstChild("Static")
	dispenser = dispenser and dispenser:FindFirstChild("PetDispenser")
	if not dispenser then
		dispenser = Workspace:FindFirstChild("PetDispenser")
	end
	if not dispenser then
		return true -- fallback if dispenser model not present in test
	end
	local body = dispenser:IsA("Model") and (dispenser:FindFirstChild("Body") or dispenser.PrimaryPart) or dispenser
	if not body then
		return true
	end
	return (root.Position - body.Position).Magnitude <= (Config.PetDispenser.rangeStuds or 22)
end

function PetService.syncAttribute(player)
	local profile = DataService.get(player)
	local data = profile and profile.data
	if not data or not data.equippedPetUid then
		player:SetAttribute("EquippedPetId", "")
		return
	end
	for _, entry in ipairs(data.petInventory or {}) do
		if entry.uid == data.equippedPetUid then
			player:SetAttribute("EquippedPetId", entry.id)
			return
		end
	end
	player:SetAttribute("EquippedPetId", "")
end

function PetService.hatch(player, count)
	if inFlight[player] then
		return { ok = false, reason = "Busy" }
	end
	if count ~= 1 and count ~= 3 then
		return { ok = false, reason = "Invalid batch size" }
	end
	local profile = DataService.get(player)
	local lane = LaneService.get(player)
	if not profile or not profile.ready or not lane then
		return { ok = false, reason = "Profile not ready" }
	end
	if lane.state ~= "Ready" then
		return { ok = false, reason = "Finish current run first" }
	end
	if not inDispenserRange(player, lane) then
		return { ok = false, reason = "Move closer to the Pet Dispenser" }
	end

	local P = Config.PetDispenser
	local cost = count == 3 and P.tripleCost or P.hatchCost
	local data = profile.data
	data.petInventory = data.petInventory or {}
	if #data.petInventory + count > P.maxInventory then
		return { ok = false, reason = "Pet inventory full" }
	end
	if data.coins < cost then
		return { ok = false, reason = string.format("Need %d more coins", cost - data.coins) }
	end

	inFlight[player] = true
	data.coins = data.coins - cost
	local hatched = {}
	for _ = 1, count do
		local id = rollPet()
		local uid = HttpService:GenerateGUID(false)
		local entry = { uid = uid, id = id }
		table.insert(data.petInventory, entry)
		table.insert(hatched, entry)
	end
	DataService.markDirty(profile)
	PlayerState.push(player)
	inFlight[player] = nil
	return { ok = true, hatched = hatched, coins = data.coins }
end

function PetService.equip(player, uid)
	local profile = DataService.get(player)
	if not profile or not profile.ready then
		return false
	end
	local data = profile.data
	if uid == nil or uid == "" or data.equippedPetUid == uid then
		data.equippedPetUid = nil
	else
		local found = false
		for _, entry in ipairs(data.petInventory or {}) do
			if entry.uid == uid then
				found = true
				break
			end
		end
		if not found then
			return false
		end
		data.equippedPetUid = uid
	end
	PetService.syncAttribute(player)
	DataService.markDirty(profile)
	if player.Character then PlayerState.applyCharacter(player, player.Character) end
	PlayerState.push(player)
	return true
end

function PetService.init()
	Remotes.HatchPet.OnServerEvent:Connect(function(player, count)
		local res = PetService.hatch(player, count)
		Remotes.HatchResult:FireClient(player, res)
	end)
	Remotes.EquipPet.OnServerEvent:Connect(function(player, uid)
		PetService.equip(player, uid)
	end)
end

return PetService
