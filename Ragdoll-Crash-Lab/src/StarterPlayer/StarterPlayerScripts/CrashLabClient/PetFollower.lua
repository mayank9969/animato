-- Client-side supplied-rig pet companions with a procedural fallback.
--
-- Lightweight visual followers:
--   * Local-only; collisions, touch, and query are disabled
--   * Follow beside the character or launcher deck without changing gameplay physics
--   * Motor6D clips are pose-driven locally; gameplay perks remain server-authoritative
--   * Safe banks and completed hatches can play short reactions (respects reducedMotion)

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CrashLab = ReplicatedStorage:WaitForChild("CrashLab")
local Config = require(CrashLab:WaitForChild("Config"))
local PetRigAnimator = require(CrashLab:WaitForChild("PetRigAnimator"))
local PetRigAnimationData = require(CrashLab:WaitForChild("PetRigAnimationData"))

local PetFollower = {}

local state = {
	tier = 0,
	model = nil,
	parts = nil,
	rigRoot = nil,
	animator = nil,
	animatorClip = nil,
	conn = nil,
	celebrateUntil = 0,
	celebrateClip = "PerkReaction",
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
	if state.animator then
		state.animator:Destroy()
		state.animator = nil
	end
	if state.model then
		state.model:Destroy()
		state.model = nil
		state.parts = nil
		state.rigRoot = nil
		state.animatorClip = nil
	end
end

local buildVariantModel

local function buildDuck()
	destroyModel()
	local model, parts, runtime = buildVariantModel("Pet_Tuckle_Follower", "safetyDuck", true)
	model.Parent = Workspace
	state.model = model
	state.parts = parts
	state.rigRoot = runtime and runtime.root or nil
	state.animator = runtime and runtime.animator or nil
	state.animatorClip = state.animator and "Idle" or nil
	return model
end

local playClip

local function updatePosition(dt)
	if not state.model or not state.parts then
		return
	end
	local targetCF = state.anchorCF
	local player = Players.LocalPlayer
	local character = player and player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not targetCF and character then
		local root = character:FindFirstChild("HumanoidRootPart")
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
	if state.rigRoot then
		state.rigRoot.CFrame = baseCF
		local desiredClip = state.reducedMotion and "Idle"
			or (now < state.celebrateUntil and (state.celebrateClip or "PerkReaction")
			or (humanoid and humanoid.MoveDirection.Magnitude > 0.05 and "FollowWalk" or "Idle"))
		playClip(state, desiredClip)
	else
		for _, entry in ipairs(state.parts) do
			entry.part.CFrame = baseCF * entry.offset
		end
	end
end

local remoteFollowers = {}
local observedConnections = {}

local function destroyFollower(record)
	if not record then return end
	if record.animator then record.animator:Destroy() end
	if record.model then record.model:Destroy() end
end

playClip = function(record, clip)
	if record and record.animator and record.animatorClip ~= clip and record.animator:Play(clip) then
		record.animatorClip = clip
	end
end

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
			destroyFollower(record)
			remoteFollowers[player] = nil
		else
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			if root then
				local base = root.CFrame * CFrame.new(2.6, 1.15, 2.2)
				if record.rigRoot then
					record.rigRoot.CFrame = base
					local humanoid = character:FindFirstChildOfClass("Humanoid")
					local desiredClip = state.reducedMotion and "Idle"
						or (os.clock() < (record.celebrateUntil or 0) and (record.celebrateClip or "PerkReaction")
						or (humanoid and humanoid.MoveDirection.Magnitude > 0.05 and "FollowWalk" or "Idle"))
					playClip(record, desiredClip)
				else
					for _, entry in ipairs(record.parts) do
						entry.part.CFrame = base * entry.offset
					end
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

local function buildAssetRig(name, petId, animate)
	local petSpec = Config.PetDispenser and Config.PetDispenser.pets[petId]
	local rigName = petSpec and petSpec.visualRig or (petId == "safetyDuck" and Config.PetDispenser and Config.PetDispenser.defaultVisualRig)
	if not rigName then return nil end
	local rigFolder = CrashLab:FindFirstChild("PetRigs")
	local template = rigFolder and rigFolder:FindFirstChild("RCL_" .. rigName .. "_Rig")
	if not template or not template:IsA("Model") then return nil end

	local model = template:Clone()
	model.Name = name or (rigName .. "Follower")
	local root = model:FindFirstChild("HumanoidRootPart", true)
	if not root or not root:IsA("BasePart") then
		model:Destroy()
		return nil
	end
	model.PrimaryPart = root
	for _, descendant in ipairs(model:GetDescendants()) do
		if descendant:IsA("SpecialMesh") then
			-- The supplied RBXMX rigs intentionally have no uploaded MeshIds. Remove empty mesh
			-- placeholders so their colored blockout Parts remain visible until final GLBs are supplied.
			local meshId = ""
			pcall(function() meshId = descendant.MeshId end)
			if meshId == "" or meshId == "rbxassetid://0" then descendant:Destroy() end
		elseif descendant:IsA("BasePart") then
			descendant.CanCollide = false
			descendant.CanTouch = false
			descendant.CanQuery = false
			descendant.Massless = true
			descendant.CastShadow = false
			descendant.Anchored = not animate or descendant == root
		end
	end

	local runtime = { root = root }
	if animate then
		runtime.animator = PetRigAnimator.new(model, PetRigAnimationData[rigName])
		runtime.animator:Play("Idle")
	end
	return model, {}, runtime
end

buildVariantModel = function(name, petId, animate)
	local rigModel, rigParts, rigRuntime = buildAssetRig(name, petId, animate)
	if rigModel then return rigModel, rigParts, rigRuntime end
	local model = Instance.new("Model")
	model.Name = name or "PetFollower"
	local parts = {}
	local function add(partName, size, color, shape, x, y, z, rotation)
		local part = makePart(model, partName, size, color, shape)
		local offset = CFrame.new(x or 0, y or 0, z or 0)
		if rotation then offset = offset * rotation end
		table.insert(parts, { part = part, offset = offset })
		return part
	end
	local ball = Enum.PartType.Ball
	local block = Enum.PartType.Block
	local dark = Color3.fromRGB(31, 35, 43)
	local cream = Color3.fromRGB(255, 239, 192)
	local white = Color3.fromRGB(255, 255, 255)
	local body

	if petId == "conePup" then
		local tan = Color3.fromRGB(214, 132, 67)
		local caramel = Color3.fromRGB(161, 82, 49)
		body = add("PupBody", Vector3.new(1.15, 1.0, 1.4), tan, ball, 0, 0, 0)
		add("PupBelly", Vector3.new(0.74, 0.66, 0.22), cream, ball, 0, -0.08, -0.62)
		add("PupHead", Vector3.new(1.05, 0.98, 0.94), Color3.fromRGB(235, 164, 87), ball, 0, 0.58, -0.48)
		add("LeftFloppyEar", Vector3.new(0.36, 0.64, 0.28), caramel, ball, -0.48, 0.83, -0.35, CFrame.Angles(0, 0, math.rad(-25)))
		add("RightFloppyEar", Vector3.new(0.36, 0.64, 0.28), caramel, ball, 0.48, 0.83, -0.35, CFrame.Angles(0, 0, math.rad(25)))
		add("Muzzle", Vector3.new(0.56, 0.38, 0.32), cream, ball, 0, 0.39, -0.95)
		add("Nose", Vector3.new(0.2, 0.14, 0.12), dark, ball, 0, 0.53, -1.1)
		for _, side in ipairs({ -1, 1 }) do
			add("EyeWhite", Vector3.new(0.28, 0.32, 0.14), white, ball, side * 0.22, 0.7, -0.88)
			add("Pupil", Vector3.new(0.13, 0.18, 0.08), dark, ball, side * 0.22, 0.69, -0.99)
			add("EyeSparkle", Vector3.new(0.055, 0.06, 0.035), white, ball, side * 0.22 - 0.025, 0.75, -1.04)
			add("Blush", Vector3.new(0.2, 0.11, 0.06), Color3.fromRGB(255, 139, 122), ball, side * 0.39, 0.38, -0.91)
			add("Paw", Vector3.new(0.42, 0.34, 0.42), caramel, ball, side * 0.42, -0.48, -0.42)
		end
		add("ConeCap", Vector3.new(0.78, 0.4, 0.78), Color3.fromRGB(255, 111, 51), ball, 0, 1.2, -0.4)
		add("ConeStripe", Vector3.new(0.75, 0.13, 0.75), white, ball, 0, 1.12, -0.4)
		add("ConePom", Vector3.new(0.2, 0.2, 0.2), Color3.fromRGB(255, 213, 71), ball, 0, 1.43, -0.4)
		add("Tail", Vector3.new(0.34, 0.34, 0.52), caramel, ball, 0, 0.16, 0.82, CFrame.Angles(math.rad(-24), 0, 0))
	elseif petId == "springSlime" then
		local green = Color3.fromRGB(64, 215, 126)
		body = add("SlimeBody", Vector3.new(1.48, 1.25, 1.35), green, ball, 0, 0, 0)
		add("SlimeBelly", Vector3.new(0.92, 0.52, 0.24), Color3.fromRGB(168, 255, 143), ball, 0, -0.18, -0.58)
		for _, side in ipairs({ -1, 1 }) do
			add("EyeWhite", Vector3.new(0.37, 0.43, 0.16), white, ball, side * 0.29, 0.22, -0.59)
			add("Pupil", Vector3.new(0.18, 0.24, 0.09), dark, ball, side * 0.29, 0.2, -0.71)
			add("EyeSparkle", Vector3.new(0.07, 0.07, 0.04), white, ball, side * 0.29 - 0.035, 0.28, -0.76)
			add("SlimeCheek", Vector3.new(0.22, 0.14, 0.07), Color3.fromRGB(255, 132, 158), ball, side * 0.52, -0.08, -0.48)
			add("SlimeArm", Vector3.new(0.42, 0.5, 0.42), Color3.fromRGB(78, 231, 142), ball, side * 0.74, -0.12, -0.05)
		end
		add("SpringBase", Vector3.new(0.56, 0.2, 0.56), Color3.fromRGB(255, 202, 58), ball, 0, 0.73, -0.05)
		add("SpringCoilA", Vector3.new(0.22, 0.22, 0.22), Color3.fromRGB(255, 154, 61), ball, 0, 0.91, -0.05)
		add("SpringCoilB", Vector3.new(0.19, 0.19, 0.19), Color3.fromRGB(255, 220, 74), ball, 0, 1.08, -0.05)
		add("SpringCoilC", Vector3.new(0.16, 0.16, 0.16), Color3.fromRGB(255, 154, 61), ball, 0, 1.23, -0.05)
		add("SpringStar", Vector3.new(0.32, 0.32, 0.22), Color3.fromRGB(255, 245, 147), ball, 0, 1.39, -0.05)
	else
		local isPigeon = petId == "turboPigeon"
		if isPigeon then
			local blue = Color3.fromRGB(103, 157, 206)
			body = add("PigeonBody", Vector3.new(1.2, 0.94, 1.44), blue, ball, 0, 0, 0)
			add("PigeonChest", Vector3.new(0.78, 0.7, 0.32), Color3.fromRGB(219, 231, 229), ball, 0, -0.02, -0.57)
			add("PigeonHead", Vector3.new(0.92, 0.9, 0.86), Color3.fromRGB(126, 185, 211), ball, 0, 0.58, -0.43)
			add("GoggleBand", Vector3.new(1.12, 0.2, 0.2), Color3.fromRGB(255, 196, 61), block, 0, 0.72, -0.86)
			add("Beak", Vector3.new(0.38, 0.25, 0.42), Color3.fromRGB(255, 136, 54), block, 0, 0.38, -0.91)
			add("TailFeather", Vector3.new(0.48, 0.22, 0.78), Color3.fromRGB(64, 120, 184), ball, 0, 0.16, 0.89, CFrame.Angles(math.rad(-18), 0, 0))
			for _, side in ipairs({ -1, 1 }) do
				add("Wing", Vector3.new(0.42, 0.6, 0.9), Color3.fromRGB(77, 133, 189), ball, side * 0.65, 0.08, 0.03, CFrame.Angles(0, 0, side * math.rad(15)))
				add("WingStripe", Vector3.new(0.4, 0.13, 0.54), Color3.fromRGB(255, 218, 82), ball, side * 0.7, 0.16, -0.12)
				add("EyeWhite", Vector3.new(0.3, 0.34, 0.13), white, ball, side * 0.22, 0.65, -0.81)
				add("Pupil", Vector3.new(0.14, 0.18, 0.08), dark, ball, side * 0.22, 0.64, -0.92)
				add("EyeSparkle", Vector3.new(0.055, 0.06, 0.035), white, ball, side * 0.22 - 0.025, 0.7, -0.97)
				add("Foot", Vector3.new(0.24, 0.15, 0.36), Color3.fromRGB(255, 133, 54), ball, side * 0.29, -0.5, -0.12)
			end
			add("PilotGoggleLensL", Vector3.new(0.19, 0.15, 0.05), Color3.fromRGB(143, 231, 255), ball, -0.22, 0.72, -1.0)
			add("PilotGoggleLensR", Vector3.new(0.19, 0.15, 0.05), Color3.fromRGB(143, 231, 255), ball, 0.22, 0.72, -1.0)
			add("Crest", Vector3.new(0.22, 0.38, 0.25), Color3.fromRGB(255, 102, 84), ball, 0, 1.05, -0.28)
		else
			local yellow = Color3.fromRGB(250, 210, 45)
			body = add("DuckBody", Vector3.new(1.3, 1.0, 1.5), yellow, ball, 0, 0, 0)
			add("DuckBelly", Vector3.new(0.85, 0.62, 0.3), Color3.fromRGB(255, 238, 167), ball, 0, -0.1, -0.58)
			add("DuckHead", Vector3.new(0.98, 0.95, 0.94), yellow, ball, 0, 0.62, -0.47)
			add("Beak", Vector3.new(0.48, 0.24, 0.5), Color3.fromRGB(255, 132, 38), block, 0, 0.48, -0.94)
			add("Helmet", Vector3.new(1.08, 0.42, 1.06), white, ball, 0, 1.06, -0.44)
			add("HelmetBrim", Vector3.new(1.12, 0.12, 0.88), Color3.fromRGB(245, 250, 255), block, 0, 0.9, -0.46)
			for _, side in ipairs({ -1, 1 }) do
				add("EyeWhite", Vector3.new(0.27, 0.3, 0.13), white, ball, side * 0.22, 0.69, -0.84)
				add("Pupil", Vector3.new(0.13, 0.17, 0.08), dark, ball, side * 0.22, 0.68, -0.95)
				add("EyeSparkle", Vector3.new(0.05, 0.055, 0.035), white, ball, side * 0.22 - 0.02, 0.73, -1.0)
				add("Wing", Vector3.new(0.42, 0.5, 0.8), Color3.fromRGB(255, 187, 41), ball, side * 0.7, -0.02, 0.02, CFrame.Angles(0, 0, side * math.rad(12)))
				add("Foot", Vector3.new(0.25, 0.14, 0.38), Color3.fromRGB(245, 130, 32), ball, side * 0.3, -0.53, -0.1)
			end
			add("TailFeather", Vector3.new(0.38, 0.26, 0.62), Color3.fromRGB(255, 183, 40), ball, 0, 0.18, 0.86)
		end
	end
	model.PrimaryPart = body
	return model, parts, nil
end

-- Clone the supplied pet rig for the inventory thumbnail too, falling back to the previous
-- procedural model if a rig is absent from a development place.
function PetFollower.createPreviewModel(petId, parent)
	local model, parts = buildVariantModel("PetInventoryPreview", petId, false)
	if #parts > 0 then
		for _, entry in ipairs(parts) do
			entry.part.CFrame = entry.offset
		end
	else
		for _, descendant in ipairs(model:GetDescendants()) do
			if descendant:IsA("BasePart") then
				descendant.Anchored = true
				descendant.CanCollide = false
				descendant.CanTouch = false
				descendant.CanQuery = false
			end
		end
		local bounds = model:GetBoundingBox()
		local pivot = model:GetPivot()
		local centerLocal = pivot:PointToObjectSpace(bounds.Position)
		model:PivotTo(pivot * CFrame.new(-centerLocal + Vector3.new(0, 0.5, 0)))
	end
	model.Parent = parent
	return model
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
		destroyFollower(existing)
		remoteFollowers[player] = nil
	end
	if not petId or petId == "" then return end
	local model, parts, runtime = buildVariantModel("Pet_" .. player.Name, petId, true)
	model.Parent = Workspace
	remoteFollowers[player] = {
		model = model,
		parts = parts,
		rigRoot = runtime and runtime.root or nil,
		animator = runtime and runtime.animator or nil,
		animatorClip = runtime and runtime.animator and "Idle" or nil,
		petId = petId,
		shown = nil,
	}
	setModelShown(model, showPets)
end

function PetFollower.clearPlayer(player)
	if player == Players.LocalPlayer then ownEquippedPetId = nil end
	local existing = remoteFollowers[player]
	if existing then
		destroyFollower(existing)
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

function PetFollower.celebrate(seconds, clipName)
	if state.reducedMotion then return end
	local duration = seconds or 1.6
	local clip = clipName or "PerkReaction"
	local localRecord = remoteFollowers[Players.LocalPlayer]
	if localRecord and localRecord.animator then
		localRecord.celebrateUntil = os.clock() + duration
		localRecord.celebrateClip = clip
		playClip(localRecord, clip)
		return
	end
	if state.tier < 1 then return end
	state.celebrateUntil = os.clock() + duration
	state.celebrateClip = clip
	playClip(state, clip)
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
