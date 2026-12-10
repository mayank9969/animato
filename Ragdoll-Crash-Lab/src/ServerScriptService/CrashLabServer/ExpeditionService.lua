-- Server-authoritative Egg-Retrieval Expedition, Treadmill, and Hatchery service.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CrashLab = ReplicatedStorage:WaitForChild("CrashLab")
local Config = require(CrashLab:WaitForChild("Config"))
local Remotes = require(CrashLab:WaitForChild("Remotes")).server()

local DataService = require(script.Parent.DataService)
local LaneService = require(script.Parent.LaneService)
local PlayerState = require(script.Parent.PlayerState)

local ExpeditionService = {}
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

local function updateIncubatorDisplay(lane, now)
	if now - (lane.lastDisplayUpdate or 0) < 1 then return end
	lane.lastDisplayUpdate = now
	local part = lane.static and lane.static:FindFirstChild("Incubator", true)
	local gui = part and part:FindFirstChild("HatcheryDisplay")
	local label = gui and gui:FindFirstChild("Status")
	local profile = DataService.get(lane.player)
	if not label or not profile or not profile.ready then return end
	local data = profile.data
	if data.incubating then
		local remaining = math.max(0, data.incubating.startedAt + data.incubating.duration - os.time())
		label.Text = remaining > 0 and string.format("INCUBATING %s | %ds", data.incubating.eggId, remaining) or "READY TO HATCH | TAP INCUBATOR"
	else
		local perMinute = 0
		for _, creature in ipairs(data.hatchedCreatures or {}) do
			local nest = Config.Nests.items[creature.eggId]
			perMinute += (nest and nest.coinRate or 0) * 60
		end
		if perMinute > 0 then
			label.Text = string.format("INCOME %d COINS/MIN | COLLECT", perMinute)
		elseif #(data.bankedEggs or {}) > 0 then
			label.Text = string.format("%d BANKED EGG(S) | TAP TO INCUBATE", #data.bankedEggs)
		else
			label.Text = "INCUBATOR EMPTY"
		end
	end
end

local function nearPart(player, lane, partName, maxDistance)
	local part = lane and lane.static and lane.static:FindFirstChild(partName, true)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	return part and root and (root.Position - part.Position).Magnitude <= (maxDistance or 14)
end

function ExpeditionService.trainSpeed(player)
	local lane = LaneService.get(player)
	local now = os.clock()
	if not lane or not nearPart(player, lane, "Treadmill", 14) or now - (lane.lastTrain or 0) < 0.5 then return false end
	lane.lastTrain = now
	local profile = DataService.get(player)
	if not profile or not profile.ready then
		return false
	end
	local data = profile.data
	if (data.trainSpeed or 0) >= 20 then
		return false
	end
	data.trainSpeed = math.min(20, (data.trainSpeed or 0) + 0.5)
	DataService.markDirty(profile)
	if player.Character then PlayerState.applyCharacter(player, player.Character) end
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
	local remainingQAEggs = {}
	for _, bankedIndex in ipairs(profile.qaGrantedEggs or {}) do
		if bankedIndex ~= idx then
			table.insert(remainingQAEggs, bankedIndex > idx and bankedIndex - 1 or bankedIndex)
		end
	end
	profile.qaGrantedEggs = remainingQAEggs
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
	local changed = false
	if data.incubating and now >= (data.incubating.startedAt + data.incubating.duration) then
		data.hatchedCreatures = data.hatchedCreatures or {}
		table.insert(data.hatchedCreatures, {
			eggId = data.incubating.eggId,
			hatchedAt = now,
			lastCollect = now,
		})
		data.incubating = nil
		changed = true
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
	profile.qaLastPayout = total
	if total > 0 then
		data.coins = math.min(data.coins + total, Config.Data.maxCoins)
		changed = true
	end
	if changed then
		DataService.markDirty(profile)
		PlayerState.push(player)
	end
	return total
end

local function resetNest(lane, nestId)
	local nest = lane.nests and lane.nests[nestId]
	if not nest then return end
	nest.available = true
	nest.egg.Transparency = 0
	nest.prompt.Enabled = true
	if nest.alert then nest.alert.Enabled = false end
	local body = nest.guardian:FindFirstChild("Body")
	if body then
		nest.guardian:PivotTo(lane.cf * CFrame.new(nest.spec.x, 3, -nest.spec.d - 16))
	end
end

local function bankCarried(player, lane)
	local exp = lane.expedition
	if not exp or #exp.carried == 0 then return 0 end
	local profile = DataService.get(player)
	if not profile or not profile.ready then return 0 end
	local data = profile.data
	data.bankedEggs = data.bankedEggs or {}
	data.discoveredNests = data.discoveredNests or {}
	local count = #exp.carried
	for _, nestId in ipairs(exp.carried) do
		table.insert(data.bankedEggs, nestId)
		data.discoveredNests[nestId] = true
		resetNest(lane, nestId)
	end
	exp.carried = {}
	exp.state = "Hub"
	if player.Character then PlayerState.applyCharacter(player, player.Character) end
	DataService.markDirty(profile)
	PlayerState.push(player)
	Remotes.ExpeditionEvent:FireClient(player, { t = "returned", banked = count })
	return count
end

local function clearChase(player, lane, reason)
	local exp = lane.expedition
	if not exp or exp.state ~= "Chased" then return end
	local carried = table.clone(exp.carried)
	exp.carried = {}
	exp.state = "Hub"
	exp.guardianNest = nil
	if player.Character then PlayerState.applyCharacter(player, player.Character) end
	for _, id in ipairs(carried) do resetNest(lane, id) end
	local char = player.Character
	if lane.spawnCF and char and char.Parent then char:PivotTo(lane.spawnCF) end
	Remotes.ExpeditionEvent:FireClient(player, { t = reason or "captured" })
	PlayerState.push(player)
end

-- Studio-only QA cleanup; regular banked eggs and profile data are intentionally untouched.
function ExpeditionService.resetForQA(player)
	if not RunService:IsStudio() then return false end
	local lane = LaneService.get(player)
	if not lane or not lane.expedition then return false end
	local exp = lane.expedition
	exp.carried = {}
	exp.state = "Hub"
	exp.guardianNest = nil
	for _, nestId in ipairs(Config.Nests.order) do resetNest(lane, nestId) end
	if player.Character then PlayerState.applyCharacter(player, player.Character) end
	Remotes.ExpeditionEvent:FireClient(player, { t = "qaReset" })
	PlayerState.push(player)
	return true
end

function ExpeditionService.advanceIncubationForQA(player)
	if not RunService:IsStudio() then return false end
	local profile = DataService.get(player)
	if not profile or not profile.ready or not profile.sessionOnly or not profile.data.incubating then return false end
	profile.data.incubating.startedAt = os.time() - profile.data.incubating.duration
	DataService.markDirty(profile)
	PlayerState.push(player)
	return true
end

function ExpeditionService.init()
	Remotes.TrainSpeed.OnServerEvent:Connect(function(player)
		ExpeditionService.trainSpeed(player)
	end)
	ProximityPromptService.PromptTriggered:Connect(function(prompt, player)
		local lane = LaneService.get(player)
		if not lane or not lane.static or not prompt:IsDescendantOf(lane.static) then return end
		local host = prompt.Parent
		local nestId = host and host:GetAttribute("NestId")
		if nestId and lane.nests and lane.nests[nestId] and lane.nests[nestId].prompt == prompt then
			local nest = lane.nests[nestId]
			local exp = lane.expedition
			local profile = DataService.get(player)
			if profile and profile.ready and nest.available and exp and #exp.carried < 1 + (profile.data.tiers.carry or 0) then
				nest.available = false
				nest.prompt.Enabled = false
				nest.egg.Transparency = 1
				if nest.alert then
					local alertText = nest.alert:FindFirstChild("AlertText")
					if alertText then
						local routeCue = nestId == "starter" and "FOLLOW GREEN LIGHTS" or "ESCAPE TO THE GATE"
						alertText.Text = string.format("ALERT! %.1fs HEAD START\n%s", nest.spec.alertDelay, routeCue)
					end
					nest.alert.Enabled = true
				end
				table.insert(exp.carried, nestId)
				exp.state = "Chased"
				exp.chaseAt = os.clock() + nest.spec.alertDelay
				exp.guardianNest = nestId
				profile.data.discoveredNests[nestId] = true
				DataService.markDirty(profile)
				PlayerState.applyCharacter(player, player.Character)
				PlayerState.push(player)
				Remotes.ExpeditionEvent:FireClient(player, { t = "pickup", nestId = nestId, eggName = nest.spec.eggName, alertDelay = nest.spec.alertDelay })
			end
			return
		end
		local action = host and host:GetAttribute("ExpeditionAction")
		if action == "return" then
			bankCarried(player, lane)
		elseif action == "train" then
			ExpeditionService.trainSpeed(player)
		elseif action == "collect" then
			local amount = ExpeditionService.collectHatchery(player)
			Remotes.ExpeditionEvent:FireClient(player, { t = "collected", amount = amount })
		elseif action == "hatchery" then
			local profile = DataService.get(player)
			if profile and profile.data.incubating then
				local before = profile.data.incubating
				local amount = ExpeditionService.collectHatchery(player)
				local hatched = before ~= nil and profile.data.incubating == nil
				local remaining = profile.data.incubating and math.max(0, profile.data.incubating.startedAt + profile.data.incubating.duration - os.time()) or 0
				Remotes.ExpeditionEvent:FireClient(player, { t = "hatchery", amount = amount, hatched = hatched, remaining = remaining })
			elseif profile and #profile.data.bankedEggs > 0 then
				local started = ExpeditionService.startIncubation(player, 1)
				Remotes.ExpeditionEvent:FireClient(player, { t = "hatchery", started = started })
			end
		end
	end)
	RunService.Heartbeat:Connect(function(dt)
		for _, lane in pairs(LaneService.all()) do
			updateIncubatorDisplay(lane, os.clock())
			local exp = lane.expedition
			if exp and exp.state == "Chased" then
				local alertNest = lane.nests and lane.nests[exp.guardianNest]
				if alertNest and alertNest.alert and os.clock() >= (exp.chaseAt or 0) then
					alertNest.alert.Enabled = false
				end
			end
			if exp and exp.state == "Chased" and os.clock() >= (exp.chaseAt or 0) then
				local player = lane.player
				local char = player.Character
				local root = char and char:FindFirstChild("HumanoidRootPart")
				if root and root.Position.Y < -20 then
					clearChase(player, lane, "fell")
				elseif root then
					local caught = false
					for _, nestId in ipairs(table.clone(exp.carried)) do
						local nest = lane.nests[nestId]
						local body = nest and nest.guardian:FindFirstChild("Body")
						if body then
							local delta = root.Position - body.Position
							local dist = delta.Magnitude
							if dist <= nest.spec.guardianRange then
								clearChase(player, lane, "captured")
								caught = true
								break
							elseif dist > 0.5 then
								local step = math.min(dist, nest.spec.guardianSpeed * dt)
								local pos = body.Position + delta.Unit * step
								nest.guardian:PivotTo(CFrame.lookAt(pos, root.Position))
							end
						end
					end
				end
			end
		end
	end)

	Remotes.StartIncubation.OnServerEvent:Connect(function(player, eggIndex)
		local lane = LaneService.get(player)
		if lane and nearPart(player, lane, "Incubator", 14) then
			ExpeditionService.startIncubation(player, eggIndex)
		end
	end)
	Remotes.CollectHatchery.OnServerEvent:Connect(function(player)
		local lane = LaneService.get(player)
		if lane and (nearPart(player, lane, "CoinCollector", 14) or nearPart(player, lane, "Incubator", 14)) then
			ExpeditionService.collectHatchery(player)
		end
	end)
	local function bindDeathCleanup(player)
		player.CharacterAdded:Connect(function(character)
			local humanoid = character:WaitForChild("Humanoid", 10)
			if humanoid then
				humanoid.Died:Connect(function()
					local lane = LaneService.get(player)
					if lane then clearChase(player, lane, "captured") end
				end)
			end
		end)
	end
	Players.PlayerAdded:Connect(bindDeathCleanup)
	for _, player in ipairs(Players:GetPlayers()) do bindDeathCleanup(player) end
	Players.PlayerRemoving:Connect(function(player)
		local lane = LaneService.get(player)
		if lane and lane.expedition and lane.expedition.state == "Chased" then
			for _, id in ipairs(lane.expedition.carried) do resetNest(lane, id) end
			lane.expedition.carried = {}
			lane.expedition.state = "Hub"
		end
	end)
end

return ExpeditionService
