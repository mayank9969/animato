-- Studio-only, disposable QA controls. No handler is created outside Studio, and every invoke
-- re-checks IsStudio before touching the requesting player's profile or lane.
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")

local StudioQAService = {}
local remoteFunction = nil
local lastRequestAt = {}

local function isStudio()
	local ok, result = pcall(function()
		return RunService:IsStudio()
	end)
	return ok and result == true
end

local function finiteNumber(value)
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

local function copyArray(values)
	local copy = {}
	for _, value in ipairs(values or {}) do table.insert(copy, value) end
	return copy
end

local function getContext(player)
	if not isStudio() then return nil, nil, "QA tools are disabled outside Studio." end
	if not player or not player:IsA("Player") or player.Parent ~= Players then
		return nil, nil, "Invalid player."
	end
	local DataService = require(script.Parent.DataService)
	local LaneService = require(script.Parent.LaneService)
	local profile = DataService.get(player)
	local lane = LaneService.get(player)
	if not profile or not profile.ready or not profile.sessionOnly or not DataService.isStudioSession() then
		return nil, nil, "Disposable Studio profile is not ready."
	end
	if not lane or lane.player ~= player or lane.state == "Released" then
		return nil, nil, "Your private lane is not ready."
	end
	return profile, lane
end

local function buildStatus(player, profile, lane)
	local Config = require(ReplicatedStorage:WaitForChild("CrashLab"):WaitForChild("Config"))
	local PlayerState = require(script.Parent.PlayerState)
	local data = profile.data
	local snapshot = PlayerState.snapshot(player) or {}
	local qaIndexes = {}
	for _, bankedIndex in ipairs(profile.qaGrantedEggs or {}) do
		qaIndexes[bankedIndex] = true
	end
	local banked, qaGrants = {}, {}
	for index, eggId in ipairs(data.bankedEggs or {}) do
		if qaIndexes[index] then
			local name = Config.Nests.items[eggId] and Config.Nests.items[eggId].eggName or eggId
			table.insert(banked, name .. " [QA TEST GRANT]")
			table.insert(qaGrants, name)
		else
			table.insert(banked, eggId)
		end
	end
	local incubation = "EMPTY"
	if data.incubating then
		local remaining = math.max(0, data.incubating.startedAt + data.incubating.duration - os.time())
		incubation = remaining > 0 and string.format("%s - %ds remaining", data.incubating.eggId, remaining) or (data.incubating.eggId .. " - READY; use the real incubator prompt")
	end
	local hatchery = {}
	for _, creature in ipairs(data.hatchedCreatures or {}) do
		local nest = Config.Nests.items[creature.eggId]
		table.insert(hatchery, nest and nest.eggName or creature.eggId)
	end
	local pet = snapshot.effectivePetPerk
	local equippedPet = "None"
	if snapshot.equippedPetUid then
		for _, entry in ipairs(data.petInventory or {}) do
			if entry.uid == snapshot.equippedPetUid then
				local spec = Config.PetDispenser.pets[entry.id]
				equippedPet = spec and (spec.name .. " (" .. entry.id .. ")") or entry.id
				break
			end
		end
	end
	return {
		profile = "DISPOSABLE STUDIO PROFILE - NO DATASTORE READ/WRITE",
		coins = data.coins,
		upgrades = {
			power = data.tiers.power or 0,
			runSpeed = data.trainSpeed or 0,
			effectiveRunSpeed = snapshot.effectiveRunSpeed or 16,
			luck = data.tiers.luck or 0,
			carry = data.tiers.carry or 0,
			hatch = data.tiers.hatch or 0,
		},
		windMode = lane.qaWindMode or "Normal lane wind",
		windX = lane.windX or 0,
		spreadSeed = lane.qaSpreadSeed,
		laneState = lane.state,
		expeditionState = lane.expedition and lane.expedition.state or "Hub",
		carriedEggs = copyArray(lane.expedition and lane.expedition.carried),
		bankedEggs = banked,
		qaEggGrants = qaGrants,
		incubation = incubation,
		hatchery = hatchery,
		lastPayout = profile.qaLastPayout or 0,
		petCount = #(data.petInventory or {}),
		petCapacity = Config.PetDispenser.maxInventory,
		qaPetGrants = profile.qaGrantedPets or 0,
		equippedPet = equippedPet,
		effectivePerk = pet and pet.label or "None",
	}
end

local function response(player, ok, message, profile, lane)
	local result = { ok = ok, message = message }
	if profile and lane then result.status = buildStatus(player, profile, lane) end
	return result
end

local function teleportPlayer(player, lane, destination)
	local Config = require(ReplicatedStorage:WaitForChild("CrashLab"):WaitForChild("Config"))
	local spots = {
		launcher = function() return lane.spawnCF and lane.spawnCF.Position end,
		starter = function() return lane.cf:PointToWorldSpace(Vector3.new(Config.Nests.items.starter.x, 3, -(Config.Nests.items.starter.d - 10))) end,
		farther = function() return lane.cf:PointToWorldSpace(Vector3.new(Config.Nests.items.farther.x, 3, -(Config.Nests.items.farther.d - 10))) end,
		gate = function() return lane.cf:PointToWorldSpace(Vector3.new(17, 3, 42)) end,
		treadmill = function() return lane.cf:PointToWorldSpace(Vector3.new(-47, 3, 25)) end,
		hatchery = function() return lane.cf:PointToWorldSpace(Vector3.new(12, 3, 61)) end,
		dispenser = function() return lane.cf:PointToWorldSpace(Vector3.new(46, 3, 25)) end,
	}
	local getPosition = spots[destination]
	local position = getPosition and getPosition()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not position or not character or not root then return false end
	character:PivotTo(CFrame.new(position))
	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid then humanoid:ChangeState(Enum.HumanoidStateType.Running) end
	return true
end

local function resetProfile(player, profile, lane)
	local DataService = require(script.Parent.DataService)
	local RunController = require(script.Parent.RunController)
	local ExpeditionService = require(script.Parent.ExpeditionService)
	local PetService = require(script.Parent.PetService)
	local PlayerState = require(script.Parent.PlayerState)
	if lane.state ~= "Ready" then RunController.reset(player) end
	if not DataService.resetForQA(player) then return false, "Could not reset disposable profile." end
	ExpeditionService.resetForQA(player)
	lane.windX = 0
	lane.qaWindMode = "Calm"
	lane.qaSpreadSeed = nil
	lane.qaSpreadRng = nil
	local Config = require(ReplicatedStorage.CrashLab.Config)
	lane.yaw = Config.Aim.defaultYaw
	lane.pitch = Config.Aim.defaultPitch
	lane.power = Config.Power.default
	RunController.refreshEquipment(lane)
	PetService.syncAttribute(player)
	if player.Character then
		PlayerState.applyCharacter(player, player.Character)
		teleportPlayer(player, lane, "launcher")
	end
	PlayerState.push(player)
	return true, "Disposable test profile reset to fresh-player values."
end

local function invoke(player, request)
	local profile, lane, contextError = getContext(player)
	if not profile then return { ok = false, message = contextError } end
	local now = os.clock()
	if now - (lastRequestAt[player] or 0) < 0.12 then
		return response(player, false, "QA action rate limited; wait a moment.", profile, lane)
	end
	lastRequestAt[player] = now
	if type(request) ~= "table" or type(request.action) ~= "string" then
		return response(player, false, "Invalid QA request.", profile, lane)
	end

	local Config = require(ReplicatedStorage:WaitForChild("CrashLab"):WaitForChild("Config"))
	local DataService = require(script.Parent.DataService)
	local PlayerState = require(script.Parent.PlayerState)
	local RunController = require(script.Parent.RunController)
	local ExpeditionService = require(script.Parent.ExpeditionService)
	local PetService = require(script.Parent.PetService)
	local data = profile.data
	local action = request.action
	local message = ""
	local ok = false

	if action == "getStatus" then
		ok, message = true, "Server-confirmed test state refreshed."
	elseif action == "resetProfile" then
		ok, message = resetProfile(player, profile, lane)
	elseif action == "addCoins" then
		local amount = request.amount
		if amount ~= 150 and amount ~= 450 and amount ~= 1000 then
			message = "Choose exactly 150, 450, or 1,000 test coins."
		else
			data.coins = math.min(Config.Data.maxCoins, data.coins + amount)
			DataService.markDirty(profile)
			ok, message = true, string.format("Added %d test coins; QA grants are disposable.", amount)
		end
	elseif action == "setStat" then
		local key, value = request.key, request.value
		if not finiteNumber(value) then
			message = "Enter a finite numeric value."
		elseif lane.state ~= "Ready" then
			message = "Set upgrades only while the lane is Ready."
		elseif key == "power" or key == "luck" or key == "carry" or key == "hatch" then
			local tier = math.floor(value)
			if value ~= tier or tier < 0 or tier > Config.Upgrades.maxTier then
				message = string.format("%s must be an integer from 0 to %d.", key, Config.Upgrades.maxTier)
			else
				data.tiers[key] = tier
				DataService.markDirty(profile)
				RunController.refreshEquipment(lane)
				if player.Character then PlayerState.applyCharacter(player, player.Character) end
				ok, message = true, string.format("Set %s to level %d.", key, tier)
			end
		elseif key == "runSpeed" then
			local speed = math.clamp(math.floor(value * 2 + 0.5) / 2, 0, 20)
			data.trainSpeed = speed
			DataService.markDirty(profile)
			if player.Character then PlayerState.applyCharacter(player, player.Character) end
			ok, message = true, string.format("Set treadmill training to +%.1f WalkSpeed.", speed)
		else
			message = "Unknown stat; allowed: power, runSpeed, luck, carry, hatch."
		end
	elseif action == "setWind" then
		local mode, strength = request.mode, request.strength
		if lane.state ~= "Ready" then
			message = "Set wind only while the lane is Ready."
		elseif not finiteNumber(strength) or strength < 0 or strength > math.max(math.abs(Config.Wind.min), math.abs(Config.Wind.max)) then
			message = "Wind strength is outside the configured bounds."
		elseif mode ~= "Calm" and mode ~= "CrosswindLeft" and mode ~= "CrosswindRight" then
			message = "Choose Calm, CrosswindLeft, or CrosswindRight."
		else
			strength = math.floor(strength * 2 + 0.5) / 2
			lane.qaWindMode = mode
			lane.windX = mode == "Calm" and 0 or (mode == "CrosswindLeft" and -strength or strength)
			ok, message = true, string.format("Wind set to %s (%.1f lane studs/s).", mode, math.abs(lane.windX))
			PlayerState.push(player)
		end
	elseif action == "setSpreadSeed" then
		local seed = request.seed
		if lane.state ~= "Ready" then
			message = "Set a spread seed only while the lane is Ready."
		elseif not finiteNumber(seed) or seed ~= math.floor(seed) or seed < 0 or seed > 2147483647 then
			message = "Seed must be an integer from 0 to 2,147,483,647."
		else
			lane.qaSpreadSeed = seed
			lane.qaSpreadRng = Random.new(seed)
			ok, message = true, "Repeatable spread sequence set. Re-set the same seed before each comparison."
		end
	elseif action == "normalRandomness" then
		lane.qaSpreadSeed = nil
		lane.qaSpreadRng = nil
		ok, message = true, "Normal per-shot randomness restored."
	elseif action == "teleport" then
		if type(request.destination) ~= "string" or not ({ launcher = true, starter = true, farther = true, gate = true, treadmill = true, hatchery = true, dispenser = true })[request.destination] then
			message = "Choose a named QA location."
		else
			if lane.state ~= "Ready" then RunController.reset(player) end
			ExpeditionService.resetForQA(player)
			ok = teleportPlayer(player, lane, request.destination)
			message = ok and ("QA TELEPORT - TRIP SKIPPED: " .. string.upper(request.destination) .. " (unbanked trip state cleared)") or "Could not teleport; character is not ready."
		end
	elseif action == "resetExpedition" then
		if lane.state ~= "Ready" then RunController.reset(player) end
		ok = ExpeditionService.resetForQA(player)
		if player.Character then teleportPlayer(player, lane, "launcher") end
		message = ok and "Expedition reset for this lane only; banked eggs were kept." or "Could not reset this expedition."
	elseif action == "grantEgg" then
		local eggId = request.eggId
		if eggId == "mossy" then eggId = "starter" elseif eggId == "skyline" then eggId = "farther" end
		if eggId ~= "starter" and eggId ~= "farther" then
			message = "Choose Mossy or farther-nest test egg."
		elseif #data.bankedEggs >= 24 then
			message = "Banked egg inventory is full."
		else
			table.insert(data.bankedEggs, eggId)
			table.insert(profile.qaGrantedEggs, #data.bankedEggs)
			DataService.markDirty(profile)
			ok = true
			message = "QA TEST GRANT (no escape credited): " .. Config.Nests.items[eggId].eggName .. " added to banked eggs."
		end
	elseif action == "completeIncubation" then
		ok = ExpeditionService.advanceIncubationForQA(player)
		message = ok and "Incubation advanced to complete; use the real incubator prompt to hatch." or "No incubation is in progress."
	elseif action == "grantPet" then
		local petId = request.petId
		if type(petId) ~= "string" or not Config.PetDispenser.pets[petId] then
			message = "Choose a configured pet ID."
		elseif #data.petInventory >= Config.PetDispenser.maxInventory then
			message = "Pet inventory is full."
		else
			local entry = { uid = HttpService:GenerateGUID(false), id = petId }
			table.insert(data.petInventory, entry)
			profile.qaGrantedPets = (profile.qaGrantedPets or 0) + 1
			DataService.markDirty(profile)
			PetService.syncAttribute(player)
			ok, message = true, "QA TEST PET GRANT (disposable); use the normal PETS UI to equip/unequip."
		end
	elseif action == "fillPets" then
		local target = math.max(0, Config.PetDispenser.maxInventory - 1)
		local order = Config.PetDispenser.order
		if #order == 0 then
			message = "No configured pets."
		else
			while #data.petInventory < target do
				local id = order[((#data.petInventory) % #order) + 1]
				table.insert(data.petInventory, { uid = HttpService:GenerateGUID(false), id = id })
				profile.qaGrantedPets = (profile.qaGrantedPets or 0) + 1
			end
			DataService.markDirty(profile)
			PetService.syncAttribute(player)
			ok, message = true, string.format("Test inventory filled to %d/%d; one slot remains for real dispenser hatch tests.", #data.petInventory, Config.PetDispenser.maxInventory)
		end
	else
		message = "Unknown QA action."
	end

	if ok and action ~= "getStatus" then PlayerState.push(player) end
	return response(player, ok, message, profile, lane)
end

function StudioQAService.init()
	if not isStudio() then return false end
	local folder = ReplicatedStorage:FindFirstChild("CrashLabStudioQA")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "CrashLabStudioQA"
		folder.Parent = ReplicatedStorage
	end
	local remote = folder:FindFirstChild("Request")
	if not remote then
		remote = Instance.new("RemoteFunction")
		remote.Name = "Request"
		remote.Parent = folder
	end
	remoteFunction = remote
	remote.OnServerInvoke = function(player, request)
		-- Defense in depth: never trust the client-side visibility gate.
		if not isStudio() then return { ok = false, message = "QA is disabled outside Studio." } end
		return invoke(player, request)
	end
	Players.PlayerRemoving:Connect(function(player)
		lastRequestAt[player] = nil
	end)
	return true
end

return StudioQAService
