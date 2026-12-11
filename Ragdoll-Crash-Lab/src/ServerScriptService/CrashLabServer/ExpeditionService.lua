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
local CampService = require(script.Parent.CampService)
local AssetVisuals = require(script.Parent.AssetVisuals)
local GuardianTactics = require(CrashLab:WaitForChild("GuardianTactics"))

local ExpeditionService = {}

-- Configured one-time egg value is paid only after the authoritative safe-gate return, never on
-- pickup or an unsafe reset. Keep this pure helper available to the headless progression tests.
function ExpeditionService.bankValue(eggIds)
	if type(eggIds) ~= "table" then return 0 end
	local total = 0
	for _, eggId in ipairs(eggIds) do
		local nest = Config.Nests.items[eggId]
		if nest then total += math.max(0, math.floor(nest.eggValue or 0)) end
	end
	return total
end

function ExpeditionService.bankPayout(balance, eggIds)
	local current = math.clamp(math.floor(tonumber(balance) or 0), 0, Config.Data.maxCoins)
	return math.min(ExpeditionService.bankValue(eggIds), Config.Data.maxCoins - current)
end

-- A safe-gate prompt may fire twice for one character or once for each of two clients in the
-- same frame. The first callback closes this per-player bank window before any UI or save work.
function ExpeditionService.claimBank(expedition)
	if type(expedition) ~= "table" or expedition.state ~= "Chased" or type(expedition.carried) ~= "table" or #expedition.carried == 0 then
		return false
	end
	expedition.state = "Returned"
	return true
end

function ExpeditionService.classifyReturnRoute(x, d, margin)
	if type(x) ~= "number" or type(d) ~= "number" then return nil end
	margin = margin or Config.ReturnRoutes.margin or 0
	for _, routeId in ipairs({ "safe", "risky" }) do
		local route = Config.ReturnRoutes[routeId]
		for _, segment in ipairs(route.segments) do
			local angle = math.rad(segment.yaw or 0)
			local dx, dd = x - segment.x, d - segment.d
			local localX = math.cos(angle) * dx + math.sin(angle) * dd
			local localD = -math.sin(angle) * dx + math.cos(angle) * dd
			if math.abs(localX) <= segment.sizeX / 2 + margin and math.abs(localD) <= segment.sizeD / 2 + margin then
				return routeId
			end
		end
	end
	return nil
end

function ExpeditionService.guardianSpeed(nestId, routeId)
	local nest = Config.Nests.items[nestId]
	if not nest then return 0 end
	if nestId == "farther" and (routeId == "safe" or routeId == "risky") then
		return nest.guardianSpeed * Config.ReturnRoutes[routeId].guardianMultiplier
	end
	return nest.guardianSpeed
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

local function updateTreadmillDisplay(lane, now)
	if now - (lane.lastTreadmillDisplay or 0) < 1 then return end
	lane.lastTreadmillDisplay = now
	local part = lane.static and lane.static:FindFirstChild("Treadmill", true)
	local char = lane.player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local gui = lane.treadmillGui
	if not part or not gui or not root then
		if gui then gui.Enabled = false end
		return
	end
	local close = (root.Position - part.Position).Magnitude <= 24
	gui.Enabled = close
	if close and lane.treadmillLabel then
		local snapshot = PlayerState.snapshot(lane.player)
		lane.treadmillLabel.Text = string.format("RUN SPEED %.1f | TRAIN +0.5", snapshot and snapshot.effectiveRunSpeed or 16)
	end
end

local function nearPart(player, lane, partName, maxDistance)
	local part = lane and lane.static and lane.static:FindFirstChild(partName, true)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	return part and root and (root.Position - part.Position).Magnitude <= (maxDistance or 14)
end

local function nearInstance(player, part, maxDistance)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	return part and part:IsA("BasePart") and root and (root.Position - part.Position).Magnitude <= maxDistance
end

-- Shared nest ownership is a synchronous server claim. The first valid prompt callback flips
-- availability before any world/UI work, so a second player can never receive the same egg.
function ExpeditionService.claimNest(nest, carriedCount, capacity)
	if type(nest) ~= "table" or nest.available ~= true or type(carriedCount) ~= "number" or type(capacity) ~= "number" then
		return false
	end
	if carriedCount < 0 or carriedCount >= capacity then return false end
	nest.available = false
	return true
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

local function finalizeIncubation(profile, now)
	local data = profile and profile.data
	local incubation = data and data.incubating
	if not incubation then return false end
	local completedAt = incubation.startedAt + incubation.duration
	if now < completedAt then return false end
	data.hatchedCreatures = data.hatchedCreatures or {}
	table.insert(data.hatchedCreatures, {
		eggId = incubation.eggId,
		hatchedAt = completedAt,
		lastCollect = completedAt,
	})
	data.incubating = nil
	DataService.markDirty(profile)
	return true, incubation.eggId
end

function ExpeditionService.collectHatchery(player)
	local profile = DataService.get(player)
	if not profile or not profile.ready then
		return 0
	end
	local data = profile.data
	local now = os.time()
	local changed, hatchedEggId = finalizeIncubation(profile, now)
	local total = 0
	for _, c in ipairs(data.hatchedCreatures or {}) do
		if total >= 1000 then break end
		local nest = Config.Nests.items[c.eggId]
		local rate = nest and nest.coinRate or 3
		local elapsed = math.max(0, now - (c.lastCollect or now))
		local earned = math.min(500, elapsed * rate)
		local credited = math.min(earned, 1000 - total)
		if credited > 0 then
			total = total + credited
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
	nest.egg.Transparency = nest.eggVisual and 1 or 0
	for _, detail in ipairs(nest.eggDetails or {}) do detail.Transparency = nest.eggVisual and 1 or 0 end
	AssetVisuals.setVisible(nest.eggVisual, true)
	nest.prompt.Enabled = true
	if nest.pickupHint then nest.pickupHint.Enabled = true end
	if nest.alert then nest.alert.Enabled = false end
	nest.lastWarningAt = nil
	local body = nest.guardian:FindFirstChild("Body")
	if body then
		nest.guardian:PivotTo(lane.cf * CFrame.new(nest.spec.x, 3, -nest.spec.d - 16))
	end
	nest.alertBase = nil
end

local function bankCarried(player, lane)
	local exp = lane.expedition
	if not exp then return 0 end
	if #exp.carried == 0 then
		local emptyProfile = DataService.get(player)
		if emptyProfile and emptyProfile.ready then
			emptyProfile.data.lastTrip = { outcome = "Empty", eggs = {}, at = os.time() }
			DataService.markDirty(emptyProfile)
			PlayerState.push(player)
			Remotes.ExpeditionEvent:FireClient(player, { t = "returnedEmpty" })
		end
		return 0
	end
	if exp.state ~= "Chased" then return 0 end
	local profile = DataService.get(player)
	if not profile or not profile.ready then return 0 end
	local data = profile.data
	data.bankedEggs = data.bankedEggs or {}
	data.discoveredNests = data.discoveredNests or {}
	-- Close this player's bank window before any push/event work. The following snapshot still
	-- includes the carried egg and Returned state, then the commit clears carry and pays once.
	if not ExpeditionService.claimBank(exp) then return 0 end
	PlayerState.push(player)
	local count = #exp.carried
	local bankedThisTrip = table.clone(exp.carried)
	local newDiscoveries = table.clone(exp.newDiscoveries or {})
	local bankValue = ExpeditionService.bankValue(bankedThisTrip)
	for _, nestId in ipairs(bankedThisTrip) do
		table.insert(data.bankedEggs, nestId)
		data.discoveredNests[nestId] = true
		resetNest(lane, nestId)
	end
	exp.carried = {}
	exp.newDiscoveries = {}
	exp.routeChoice = nil
	exp.guardianTactic = nil
	exp.guardianNest = nil
	exp.state = "Hub"
	if player.Character then PlayerState.applyCharacter(player, player.Character) end
	local coinsBefore = math.clamp(math.floor(tonumber(data.coins) or 0), 0, Config.Data.maxCoins)
	local coinsPaid = ExpeditionService.bankPayout(coinsBefore, bankedThisTrip)
	data.coins = coinsBefore + coinsPaid
	data.lastTrip = { outcome = "Banked", eggs = bankedThisTrip, at = os.time() }
	DataService.markDirty(profile)
	PlayerState.push(player)
	CampService.recordSafeReturn(player, count)
	Remotes.ExpeditionEvent:FireClient(player, { t = "returned", banked = count, eggs = bankedThisTrip, coins = coinsPaid, bankValue = bankValue, discoveries = newDiscoveries })
	return count
end

local function clearChase(player, lane, reason)
	local exp = lane.expedition
	if not exp or exp.state ~= "Chased" then return end
	local carried = table.clone(exp.carried)
	local guardianNest = exp.guardianNest
	local profile = DataService.get(player)
	if profile and profile.data then
		profile.data.lastTrip = { outcome = reason == "fell" and "Fell" or "Captured", eggs = carried, at = os.time() }
		DataService.markDirty(profile)
	end
	exp.carried = {}
	exp.newDiscoveries = {}
	exp.routeChoice = nil
	exp.guardianTactic = nil
	exp.state = "Hub"
	exp.guardianNest = nil
	if player.Character then PlayerState.applyCharacter(player, player.Character) end
	for _, id in ipairs(carried) do resetNest(lane, id) end
	local char = player.Character
	if lane.spawnCF and char and char.Parent then char:PivotTo(lane.spawnCF) end
	Remotes.ExpeditionEvent:FireClient(player, { t = reason or "captured", nestId = guardianNest, eggs = carried, banked = 0, coins = 0 })
	PlayerState.push(player)
end

-- Studio-only QA cleanup; regular banked eggs and profile data are intentionally untouched.
function ExpeditionService.resetForQA(player)
	if not RunService:IsStudio() then return false end
	local lane = LaneService.get(player)
	if not lane or not lane.expedition then return false end
	local exp = lane.expedition
	exp.carried = {}
	exp.newDiscoveries = {}
	exp.routeChoice = nil
	exp.guardianTactic = nil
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
			local promptRange = prompt.MaxActivationDistance + 1
			local mayClaim = lane.state == "Ready" and profile and profile.ready and exp and nearInstance(player, nest.egg, promptRange)
			if mayClaim and ExpeditionService.claimNest(nest, #exp.carried, 1 + (profile.data.tiers.carry or 0)) then
				nest.prompt.Enabled = false
				if nest.pickupHint then nest.pickupHint.Enabled = false end
				nest.egg.Transparency = 1
				for _, detail in ipairs(nest.eggDetails or {}) do detail.Transparency = 1 end
				AssetVisuals.setVisible(nest.eggVisual, false)
				if nest.alert then
					local alertText = nest.alert:FindFirstChild("AlertText")
					if alertText then
						local routeCue = nestId == "starter" and "FOLLOW GREEN LIGHTS" or "ESCAPE TO THE GATE"
						alertText.Text = string.format("GUARDIAN WAKES IN %.1fs\n%s", nest.spec.alertDelay, routeCue)
					end
					nest.alert.Enabled = true
				end
				nest.alertBase = nest.guardian:GetPivot()
				table.insert(exp.carried, nestId)
				exp.state = "Chased"
				exp.chaseAt = os.clock() + nest.spec.alertDelay
				exp.guardianNest = nestId
				exp.guardianTactic = { phase = "idle", nextAt = exp.chaseAt + 1.4 }
				profile.data.discoveredNests = profile.data.discoveredNests or {}
				local newDiscovery = profile.data.discoveredNests[nestId] ~= true
				if newDiscovery then
					exp.newDiscoveries = exp.newDiscoveries or {}
					table.insert(exp.newDiscoveries, nestId)
				end
				profile.data.discoveredNests[nestId] = true
				DataService.markDirty(profile)
				PlayerState.applyCharacter(player, player.Character)
				PlayerState.push(player)
				CampService.progress(player, "pickup", 1)
				Remotes.ExpeditionEvent:FireClient(player, { t = "pickup", nestId = nestId, eggName = nest.spec.eggName, alertDelay = nest.spec.alertDelay, newDiscovery = newDiscovery })
			end
			return
		end
		local action = host and host:GetAttribute("ExpeditionAction")
		if action == "return" then
			-- PromptTriggered is only a request; independently confirm the character is still beside
			-- this server-built gate before accepting a bank (with a small HRP/part-center margin).
			if nearPart(player, lane, "SafeReturnGate", Config.ReturnRoutes.gate.range) then
				bankCarried(player, lane)
			end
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
			local profile = DataService.get(lane.player)
			local hatched, eggId = finalizeIncubation(profile, os.time())
			if hatched then
				PlayerState.push(lane.player)
				Remotes.ExpeditionEvent:FireClient(lane.player, { t = "hatched", eggId = eggId })
			end
			local exp = lane.expedition
			if exp and exp.state == "Chased" then
				local routeCharacter = lane.player.Character
				local routeRoot = routeCharacter and routeCharacter:FindFirstChild("HumanoidRootPart")
				if routeRoot and not exp.routeChoice then
					local localPosition = lane.cf:PointToObjectSpace(routeRoot.Position)
					local routeD = -localPosition.Z
					if routeD <= Config.ReturnRoutes.decisionD then
						local selectedRoute = ExpeditionService.classifyReturnRoute(localPosition.X, routeD)
						if selectedRoute then
							exp.routeChoice = selectedRoute
							local route = Config.ReturnRoutes[selectedRoute]
							Remotes.ExpeditionEvent:FireClient(lane.player, { t = "routeChoice", route = selectedRoute, label = route.label })
						end
					end
				end
				local alertNest = lane.nests and lane.nests[exp.guardianNest]
				local now = os.clock()
				if alertNest and alertNest.alert then
					local remaining = math.max(0, (exp.chaseAt or now) - now)
					alertNest.alert.Enabled = true
					if now - (alertNest.lastWarningAt or 0) >= 0.2 then
						alertNest.lastWarningAt = now
						local alertText = alertNest.alert:FindFirstChild("AlertText")
						if remaining > 0 then
							if alertText then
								alertText.Text = string.format("GUARDIAN WAKES IN %.1fs\nRUN TO SAFE GATE", remaining)
								local progress = 1 - remaining / math.max(0.1, alertNest.spec.alertDelay)
								alertText.BackgroundColor3 = Color3.fromRGB(110, 40, 26):Lerp(Color3.fromRGB(241, 154, 41), progress)
							end
							if alertNest.alertBase then
								local pulse = math.sin(now * 12) * 0.16
								alertNest.guardian:PivotTo(alertNest.alertBase * CFrame.new(0, pulse, 0) * CFrame.Angles(0, math.sin(now * 8) * 0.04, 0))
							end
						else
							if alertText then
								local tactic = exp.guardianTactic
								if alertNest.spec.guardianAbility and tactic and tactic.phase == "windup" then
									local pounceLeft = math.max(0, (tactic.windupUntil or now) - now)
									alertText.Text = string.format("FOX POUNCE IN %.1fs\nDODGE SIDEWAYS", pounceLeft)
								elseif alertNest.spec.guardianAbility and tactic and tactic.phase == "burst" then
									alertText.Text = "FOX LEAP! KEEP MOVING"
								else
									alertText.Text = "GUARDIAN CHASING!\nRUN TO SAFE GATE"
								end
								local flash = 0.5 + 0.5 * math.sin(now * 13)
								alertText.BackgroundColor3 = Color3.fromRGB(120, 28, 24):Lerp(Color3.fromRGB(255, 75, 44), flash)
							end
						end
					end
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
							local chaseSpeed = ExpeditionService.guardianSpeed(nestId, exp.routeChoice)
							local phase, tactic = GuardianTactics.step(nest.spec.guardianAbility, exp.guardianTactic, os.clock(), dist)
							if nest.spec.guardianAbility then exp.guardianTactic = tactic end
							local direction = delta.Unit
							if phase == "windup" then
								if not tactic.direction then tactic.direction = direction end
								nest.guardian:PivotTo(CFrame.lookAt(body.Position, root.Position))
							elseif phase == "burst" then
								if not tactic.direction then tactic.direction = direction end
								local leapDirection = tactic.direction
								local step = chaseSpeed * (nest.spec.guardianAbility.burstMultiplier or 1) * dt
								local pos = body.Position + leapDirection * step
								nest.guardian:PivotTo(CFrame.lookAt(pos, pos + leapDirection))
							else
								local step = math.min(dist, chaseSpeed * dt)
								local pos = body.Position + direction * step
								nest.guardian:PivotTo(CFrame.lookAt(pos, root.Position))
							end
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
					local root = character:FindFirstChild("HumanoidRootPart")
					local reason = root and root.Position.Y < -20 and "fell" or "captured"
					if lane then clearChase(player, lane, reason) end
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
			lane.expedition.newDiscoveries = {}
			lane.expedition.state = "Hub"
		end
	end)
end

return ExpeditionService
