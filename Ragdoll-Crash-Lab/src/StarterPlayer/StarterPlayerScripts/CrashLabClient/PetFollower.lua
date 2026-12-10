-- Client-side Safety Duck follower (Stage 6: first visible pet).
--
-- Lightweight, zero-physics-cost follower:
--   * Anchored, CanCollide = false, CanTouch = false, CanQuery = false, Massless = true
--   * Positioned smoothly behind/beside the player's character (or launcher deck in aim mode)
--   * Never touches gameplay lanes, Buster, or camera controls
--   * Celebrates briefly after a strong crash (respects reducedMotion)

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local PetFollower = {}

local state = {
	tier = 0,
	model = nil,
	parts = nil,
	conn = nil,
	celebrateUntil = 0,
	reducedMotion = false,
	phase = 0,
	anchorCF = nil,
}

local function makePart(parent, name, size, color, shape)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.Massless = true
	p.CastShadow = false
	if shape then
		p.Shape = shape
	end
	p.Parent = parent
	return p
end

local function destroyModel()
	if state.model then
		state.model:Destroy()
		state.model = nil
		state.parts = nil
	end
end

local function buildDuck()
	destroyModel()
	local model = Instance.new("Model")
	model.Name = "SafetyDuckFollower"

	local yellow = Color3.fromRGB(250, 210, 45)
	local orange = Color3.fromRGB(245, 130, 32)
	local dark = Color3.fromRGB(28, 30, 36)
	local helmetColor = Color3.fromRGB(255, 255, 255)

	local body = makePart(model, "Body", Vector3.new(1.3, 1.0, 1.5), yellow, Enum.PartType.Ball)
	local head = makePart(model, "Head", Vector3.new(0.95, 0.95, 0.95), yellow, Enum.PartType.Ball)
	local beak = makePart(model, "Beak", Vector3.new(0.45, 0.22, 0.5), orange, Enum.PartType.Block)
	local helmet = makePart(model, "SafetyHelmet", Vector3.new(1.02, 0.42, 1.02), helmetColor, Enum.PartType.Ball)
	local eyeL = makePart(model, "EyeL", Vector3.new(0.14, 0.14, 0.14), dark, Enum.PartType.Ball)
	local eyeR = makePart(model, "EyeR", Vector3.new(0.14, 0.14, 0.14), dark, Enum.PartType.Ball)

	model.PrimaryPart = body
	model.Parent = Workspace
	state.model = model
	state.parts = {
		{ part = body, offset = CFrame.new(0, 0, 0) },
		{ part = head, offset = CFrame.new(0, 0.65, -0.45) },
		{ part = beak, offset = CFrame.new(0, 0.58, -0.98) },
		{ part = helmet, offset = CFrame.new(0, 0.98, -0.45) },
		{ part = eyeL, offset = CFrame.new(-0.22, 0.74, -0.84) },
		{ part = eyeR, offset = CFrame.new(0.22, 0.74, -0.84) },
	}
	return model
end

local function updatePosition(dt)
	if not state.model or not state.parts then
		return
	end
	local targetCF = state.anchorCF
	local player = Players.LocalPlayer
	if not targetCF and player and player.Character then
		local root = player.Character:FindFirstChild("HumanoidRootPart")
		if root then
			targetCF = root.CFrame * CFrame.new(2.6, 1.2, 2.2)
		end
	end
	if not targetCF then
		return
	end

	state.phase = state.phase + dt * 3.2
	local bob = 0
	local spin = 0
	local now = os.clock()
	if now < state.celebrateUntil and not state.reducedMotion then
		bob = math.abs(math.sin(state.phase * 3.5)) * 1.1
		spin = (state.celebrateUntil - now) * 6.0
	elseif not state.reducedMotion then
		bob = math.sin(state.phase) * 0.2
	end

	local baseCF = targetCF * CFrame.new(0, bob, 0) * CFrame.Angles(0, spin, 0)
	for _, entry in ipairs(state.parts) do
		entry.part.CFrame = baseCF * entry.offset
	end
end

local remoteFollowers = {}
local observedConnections = {}
local observerStarted = false
local showPets = true
local ownEquippedPetId = nil

local function setModelShown(model, shown)
	if not model then return end
	for _, descendant in ipairs(model:GetDescendants()) do
		if descendant:IsA("BasePart") then descendant.LocalTransparencyModifier = shown and 0 or 1 end
	end
end

local function updateRemotePositions()
	for player, record in pairs(remoteFollowers) do
		if not player.Parent or not record.model.Parent then
			if record.model then record.model:Destroy() end
			remoteFollowers[player] = nil
		else
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			if root then
				local base = root.CFrame * CFrame.new(2.6, 1.15, 2.2)
				for _, entry in ipairs(record.parts) do
					entry.part.CFrame = base * entry.offset
				end
				if record.shown ~= showPets then setModelShown(record.model, showPets); record.shown = showPets end
			else
				if record.shown ~= false then setModelShown(record.model, false); record.shown = false end
			end
		end
	end
end

local function observePlayer(player)
	if observedConnections[player] then return end
	local function syncAttribute()
		PetFollower.syncForPlayer(player, player:GetAttribute("EquippedPetId"))
	end
	local attrConnection = player:GetAttributeChangedSignal("EquippedPetId"):Connect(syncAttribute)
	local characterConnection = player.CharacterAdded:Connect(function() task.defer(syncAttribute) end)
	observedConnections[player] = { attrConnection, characterConnection }
	syncAttribute()
end

function PetFollower.init()
	if observerStarted then return end
	observerStarted = true
	for _, player in ipairs(Players:GetPlayers()) do observePlayer(player) end
	Players.PlayerAdded:Connect(observePlayer)
	Players.PlayerRemoving:Connect(function(player)
		PetFollower.clearPlayer(player)
		for _, connection in ipairs(observedConnections[player] or {}) do connection:Disconnect() end
		observedConnections[player] = nil
	end)
	RunService.Heartbeat:Connect(updateRemotePositions)
end

function PetFollower.setShowPets(on)
	showPets = on ~= false
	setModelShown(state.model, showPets)
	for _, record in pairs(remoteFollowers) do setModelShown(record.model, showPets) end
end

local function buildVariantModel(name, petId)
	local model = Instance.new("Model")
	model.Name = name or "PetFollower"
	local yellow = Color3.fromRGB(250, 210, 45)
	local orange = Color3.fromRGB(245, 130, 32)
	local dark = Color3.fromRGB(28, 30, 36)
	local white = Color3.fromRGB(255, 255, 255)
	if petId == "conePup" then
		local body = makePart(model, "Body", Vector3.new(1.2, 1.3, 1.2), orange, Enum.PartType.Ball)
		local cone = makePart(model, "Cone", Vector3.new(1.1, 0.9, 1.1), white, Enum.PartType.Ball)
		model.PrimaryPart = body
		return model, {
			{ part = body, offset = CFrame.new(0, 0, 0) },
			{ part = cone, offset = CFrame.new(0, 0.75, -0.25) },
		}
	elseif petId == "springSlime" then
		local body = makePart(model, "Body", Vector3.new(1.3, 1.1, 1.3), Color3.fromRGB(70, 215, 135), Enum.PartType.Ball)
		local eyeL = makePart(model, "EyeL", Vector3.new(0.18, 0.18, 0.18), dark, Enum.PartType.Ball)
		local eyeR = makePart(model, "EyeR", Vector3.new(0.18, 0.18, 0.18), dark, Enum.PartType.Ball)
		model.PrimaryPart = body
		return model, {
			{ part = body, offset = CFrame.new(0, 0, 0) },
			{ part = eyeL, offset = CFrame.new(-0.26, 0.22, -0.58) },
			{ part = eyeR, offset = CFrame.new(0.26, 0.22, -0.58) },
		}
	elseif petId == "turboPigeon" then
		local body = makePart(model, "Body", Vector3.new(1.1, 0.95, 1.4), Color3.fromRGB(145, 185, 235), Enum.PartType.Ball)
		local beak = makePart(model, "Beak", Vector3.new(0.35, 0.2, 0.45), orange, Enum.PartType.Block)
		model.PrimaryPart = body
		return model, {
			{ part = body, offset = CFrame.new(0, 0, 0) },
			{ part = beak, offset = CFrame.new(0, 0.25, -0.78) },
		}
	end
	local body = makePart(model, "Body", Vector3.new(1.3, 1.0, 1.5), yellow, Enum.PartType.Ball)
	local head = makePart(model, "Head", Vector3.new(0.95, 0.95, 0.95), yellow, Enum.PartType.Ball)
	local beak = makePart(model, "Beak", Vector3.new(0.45, 0.22, 0.5), orange, Enum.PartType.Block)
	local helmet = makePart(model, "SafetyHelmet", Vector3.new(1.02, 0.42, 1.02), white, Enum.PartType.Ball)
	model.PrimaryPart = body
	return model, {
		{ part = body, offset = CFrame.new(0, 0, 0) },
		{ part = head, offset = CFrame.new(0, 0.65, -0.45) },
		{ part = beak, offset = CFrame.new(0, 0.58, -0.98) },
		{ part = helmet, offset = CFrame.new(0, 0.98, -0.45) },
	}
end

function PetFollower.syncForPlayer(player, petId)
	if not player then
		return
	end
	if player == Players.LocalPlayer then
		ownEquippedPetId = petId and petId ~= "" and petId or nil
		if ownEquippedPetId and state.conn then
			state.conn:Disconnect()
			state.conn = nil
			destroyModel()
		end
	end
	local existing = remoteFollowers[player]
	if existing and existing.petId == petId and existing.model.Parent then return end
	if existing then
		existing.model:Destroy()
		remoteFollowers[player] = nil
	end
	if not petId or petId == "" then return end
	local model, parts = buildVariantModel("Pet_" .. player.Name, petId)
	model.Parent = Workspace
	remoteFollowers[player] = { model = model, parts = parts, petId = petId, shown = nil }
	setModelShown(model, showPets)
end

function PetFollower.clearPlayer(player)
	if player == Players.LocalPlayer then ownEquippedPetId = nil end
	local existing = remoteFollowers[player]
	if existing then
		existing.model:Destroy()
		remoteFollowers[player] = nil
	end
end

function PetFollower.setReducedMotion(on)
	state.reducedMotion = on == true
end

function PetFollower.setAnchor(cf)
	state.anchorCF = cf
end

function PetFollower.sync(petTier)
	local tier = tonumber(petTier) or 0
	state.tier = tier
	if tier < 1 or ownEquippedPetId then
		if state.conn then
			state.conn:Disconnect()
			state.conn = nil
		end
		destroyModel()
		return
	end
	if not state.model then
		buildDuck()
		setModelShown(state.model, showPets)
	end
	if not state.conn then
		state.conn = RunService.Heartbeat:Connect(updatePosition)
	end
end

function PetFollower.celebrate(seconds)
	if state.tier < 1 or state.reducedMotion then
		return
	end
	state.celebrateUntil = os.clock() + (seconds or 1.6)
end

function PetFollower.isActive()
	return state.tier >= 1 and state.model ~= nil
end

function PetFollower.destroy()
	if state.conn then
		state.conn:Disconnect()
		state.conn = nil
	end
	destroyModel()
	state.tier = 0
end

return PetFollower
