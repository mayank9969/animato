--!nocheck
-- ModelImport.lua (ModuleScript)
--
-- Optional Roblox Studio import bridge for art/sculta/out/*.glb. It never changes the ragdoll
-- constraints or game outcomes. If an imported template is missing or incomplete, the existing
-- procedural dummy and cannon stay visible and fully functional.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage:WaitForChild("CrashLab"):WaitForChild("Config"))

local ModelImport = {}
local TEMPLATE_FOLDER = "CrashLabVisuals"
local imported = { buster = nil, toaster = nil, banana = nil, cardboard = nil, golden = nil, fullyUpgraded = nil, launcher = nil }

-- Rig part name (DummyBuilder.lua) -> GLB node name. Every mesh is re-aligned relative to the
-- corresponding node, so the template Model's pivot does not affect the physics rig.
ModelImport.NODE_FOR_PART = {
	Torso = "torso",
	Head = "head",
	LeftArm = "arm_l",
	RightArm = "arm_r",
	LeftLeg = "leg_l",
	RightLeg = "leg_r",
}

-- Every modeled GLB node is attached to the nearest matching constraint-rig part. Cosmetic
-- pieces are visual-only and massless; the original six parts remain the real physics assembly.
local NODE_OWNER = {
	torso = "Torso", head = "Head", arm_l = "LeftArm", arm_r = "RightArm", leg_l = "LeftLeg", leg_r = "RightLeg",
	band_la = "LeftArm", band_ra = "RightArm", band_ll = "LeftLeg", band_rl = "RightLeg",
	eye_l = "Head", eye_r = "Head", mouth = "Head", mouth_l = "Head", mouth_m = "Head", mouth_r = "Head", mouth_ring = "Head",
	pupil_l = "Head", pupil_r = "Head", brow_l = "Head", brow_r = "Head",
	hat_brim = "Head", hat_dome = "Head", helmet = "Head", rubber_helmet = "Head", beacon = "Head", straw = "Head", vent = "Head",
	collar = "Torso", lobe_low = "Torso", lobe_mid = "Torso", lobe_top = "Torso", seam_l = "Torso", seam_r = "Torso", stalk = "Torso", stalk_tip = "Torso",
	chest = "Torso", sticker = "Torso", sticker_bar_a = "Torso", sticker_bar_b = "Torso", rib_a = "Torso", rib_b = "Torso", rib_c = "Torso", rib_d = "Torso",
	toaster_body = "Head", neck = "Head", dial = "Head", dial_mark = "Head", lever_knob = "Head", lever_rail = "Head", slot_l = "Head", slot_r = "Head", toast_slice = "Head",
	clip = "RightArm", clip_boss = "RightArm", note_a = "RightArm", note_b = "RightArm", note_c = "RightArm",
	pad_l = "LeftArm", pad_r = "RightArm", guard_l = "LeftArm", guard_r = "RightArm", tape_l = "LeftArm", tape_r = "RightArm",
	hub_l = "LeftLeg", hub_r = "RightLeg", rubber_foot_l = "LeftLeg", rubber_foot_r = "RightLeg",
	rubber_hand_l = "LeftArm", rubber_hand_r = "RightArm",
	wheel_l = "LeftLeg", wheel_l2 = "LeftLeg", wheel_l3 = "LeftLeg", wheel_r = "RightLeg", wheel_r2 = "RightLeg", wheel_r3 = "RightLeg",
}

-- Studio-import the matching GLBs as Models and name each Model after its key. Expression models
-- are catalogued for later pose work; the current gameplay selects base/cosmetic/upgraded states.
local TEMPLATE_NAMES = {
	buster = "buster",
	toaster = "buster-toaster",
	banana = "buster-banana",
	cardboard = "buster-cardboard",
	golden = "buster-golden",
	fullyUpgraded = "buster-fully-upgraded",
	shocked = "buster-shocked",
	happy = "buster-happy",
	cringe = "buster-cringe",
}

local BASE_LAUNCHER_NODES = {
	plinth = "Plinth", plinth_trim = "PlinthTrim", turret_ring = "TurretRing",
	yoke_l = "Yoke", yoke_r = "Yoke", cap_l = "YokeCap", cap_r = "YokeCap",
	air_tank = "AirTank", tank_band1 = "TankBand", tank_band2 = "TankBand", tank_band3 = "TankBand",
	gauge = "Gauge", gauge_rim = "GaugeRim", hose = "Hose",
}
local BARREL_LAUNCHER_NODES = {
	pivot = "Pivot", breech = "Breech", tube = "Tube", stripe_a = "StripeA", stripe_b = "StripeB",
	muzzle_ring = "MuzzleRing", muzzle_hole = "MuzzleHole",
}

local function lower(name)
	return string.lower(tostring(name or ""))
end

local function findPart(model, name)
	local wanted = lower(name)
	for _, descendant in ipairs(model:GetDescendants()) do
		if descendant:IsA("BasePart") and lower(descendant.Name) == wanted then return descendant end
	end
	return nil
end

local function validRigTemplate(model)
	if not model or not model:IsA("Model") then return false end
	for rigName, nodeName in pairs(ModelImport.NODE_FOR_PART) do
		if not findPart(model, nodeName) or not NODE_OWNER[lower(nodeName)] then return false end
	end
	for _, descendant in ipairs(model:GetDescendants()) do
		if descendant:IsA("BasePart") and not NODE_OWNER[lower(descendant.Name)] then
			return false -- refuse partial/unknown imports instead of hiding the fallback rig
		end
	end
	return true
end

--- Load Studio-imported templates from ServerStorage.CrashLabVisuals. Expected children:
--- Buster/<GLB name without extension> and launcher. This is intentionally optional.
function ModelImport.init()
	local root = ServerStorage:FindFirstChild(TEMPLATE_FOLDER)
	if not root then return { buster = false, launcher = false } end
	local busterFolder = root:FindFirstChild("Buster")
	if busterFolder then
		for key, modelName in pairs(TEMPLATE_NAMES) do
			local candidate = busterFolder:FindFirstChild(modelName)
			if validRigTemplate(candidate) then imported[key] = candidate end
		end
	end
	if imported.buster then
		Config.Visual = Config.Visual or {}
		Config.Visual.meshes = Config.Visual.meshes or {}
		for rigPartName, nodeName in pairs(ModelImport.NODE_FOR_PART) do
			Config.Visual.meshes[rigPartName] = findPart(imported.buster, nodeName)
		end
		Config.Visual.enabled = true
	end
	local launcher = root:FindFirstChild("launcher")
	if launcher and launcher:IsA("Model") then imported.launcher = launcher end
	local hasBusterVisual = imported.buster or imported.toaster or imported.banana or imported.cardboard or imported.golden or imported.fullyUpgraded
	return { buster = hasBusterVisual ~= nil, launcher = imported.launcher ~= nil }
end

--- Legacy single-part registration remains available for Studio command-bar workflows.
function ModelImport.setMesh(rigPartName, meshPart)
	Config.Visual = Config.Visual or {}
	Config.Visual.meshes = Config.Visual.meshes or {}
	Config.Visual.meshes[rigPartName] = meshPart
	Config.Visual.enabled = true
end

function ModelImport.meshFor(rigPartName)
	local visual = Config.Visual or {}
	if not visual.enabled then return nil end
	return (visual.meshes or {})[rigPartName]
end

--- Select an exact visual set only when it matches the physics upgrades and cosmetic state.
--- Returns (templateModel, fullyMatchesState). Mismatched states keep the procedural appearance.
function ModelImport.templateFor(cosmeticId, tiers, hasHat)
	tiers = tiers or {}
	local rubber, bearings = tiers.rubber or 0, tiers.bearings or 0
	if cosmeticId == "toaster" or cosmeticId == "banana" or cosmeticId == "cardboard" then
		if hasHat or rubber > 0 or bearings > 0 then return nil, false end
		local template = imported[cosmeticId]
		return template, template ~= nil
	end
	if cosmeticId ~= nil then return nil, false end
	if hasHat and rubber == 0 and bearings == 0 and imported.golden then return imported.golden, true end
	if hasHat and rubber >= 3 and bearings >= 3 and imported.fullyUpgraded then return imported.fullyUpgraded, true end
	if not hasHat and rubber == 0 and bearings == 0 and imported.buster then return imported.buster, true end
	return nil, false
end

local function configureVisual(targetPart, sourcePart, sourceAnchor)
	local clone = sourcePart:Clone()
	clone.Name = sourcePart.Name .. "ImportedVisual"
	clone.Anchored = false
	clone.CanCollide = false
	clone.CanQuery = false
	clone.CanTouch = false
	clone.Massless = true
	clone.CFrame = targetPart.CFrame * sourceAnchor.CFrame:ToObjectSpace(sourcePart.CFrame)
	clone.Size = clone.Size * ModelImport.SCALE
	clone:SetAttribute("CrashLabImportedVisual", true)
	clone.Parent = targetPart
	local weld = Instance.new("WeldConstraint")
	weld.Name = "CrashLabVisualWeld"
	weld.Part0 = targetPart
	weld.Part1 = clone
	weld.Parent = clone
	return clone
end

local function attachLegacyMeshes(buster)
	local visual = Config.Visual or {}
	local meshes = visual.enabled and visual.meshes or {}
	local rigParts = {}
	for rigName in pairs(ModelImport.NODE_FOR_PART) do
		local rigPart = buster:FindFirstChild(rigName)
		if not rigPart or not rigPart:IsA("BasePart") or not meshes[rigName] then return 0 end
		rigParts[rigName] = rigPart
	end
	local clones = {}
	for rigName, template in pairs(meshes) do
		local rigPart = rigParts[rigName]
		if rigPart and template and template:IsA("BasePart") then
			local clone = template:Clone()
			clone.Name = rigName .. "Visual"
			clone.Anchored = false
			clone.CanCollide, clone.CanQuery, clone.CanTouch = false, false, false
			clone.Massless = true
			clone.CFrame = rigPart.CFrame
			clone.Size = clone.Size * ModelImport.SCALE
			clone.Parent = rigPart
			local weld = Instance.new("WeldConstraint")
			weld.Name = "VisualWeld"
			weld.Part0, weld.Part1 = rigPart, clone
			weld.Parent = clone
			table.insert(clones, clone)
		end
	end
	if #clones ~= 6 then
		for _, clone in ipairs(clones) do clone:Destroy() end
		return 0
	end
	for _, rigPart in pairs(rigParts) do rigPart.Transparency = 1 end
	return #clones
end

--- Attaches the selected imported set as non-physical overlays. Zero means no imported template
--- matched, so DummyBuilder keeps its existing Part-built appearance.
function ModelImport.attachRig(buster, template)
	if not template then
		-- Preserve manually registered six-MeshPart workflows, but do not apply the default base
		-- mesh over a different upgraded state when a full template catalog was discovered.
		if not imported.buster then return attachLegacyMeshes(buster) end
		return 0
	end
	if not validRigTemplate(template) then return 0 end
	local rigParts = {}
	for rigName in pairs(ModelImport.NODE_FOR_PART) do
		local part = buster:FindFirstChild(rigName)
		if not part or not part:IsA("BasePart") then return 0 end
		rigParts[rigName] = part
	end
	local clones = {}
	for _, sourcePart in ipairs(template:GetDescendants()) do
		if sourcePart:IsA("BasePart") then
			local owner = NODE_OWNER[lower(sourcePart.Name)]
			local targetPart = owner and rigParts[owner]
			local sourceAnchor = owner and findPart(template, ModelImport.NODE_FOR_PART[owner])
			if not targetPart or not sourceAnchor then return 0 end
			local ok, clone = pcall(configureVisual, targetPart, sourcePart, sourceAnchor)
			if not ok or not clone then
				for _, made in ipairs(clones) do made:Destroy() end
				return 0
			end
			table.insert(clones, clone)
		end
	end
	if #clones == 0 then return 0 end
	-- The imported set is complete; hide the duplicate procedural presentation but retain the
	-- chest target, which is not part of the GLB and remains a useful visual landmark.
	for _, descendant in ipairs(buster:GetDescendants()) do
		if descendant:IsA("BasePart") and not descendant:GetAttribute("CrashLabImportedVisual") then
			if descendant.Name ~= "ChestTarget" and descendant.Name ~= "ChestTargetCore" then
				descendant.Transparency = 1
			end
		end
	end
	return #clones
end

local function setPartGroupVisible(model, nodes, visible)
	for _, descendant in ipairs(model:GetDescendants()) do
		if descendant:IsA("BasePart") and nodes[descendant.Name] then
			descendant.Transparency = visible and 0 or 1
		end
	end
end

local function cloneLauncherGroup(template, targetModel, sourceAnchorName, targetAnchorName, mapping)
	local sourceAnchor = findPart(template, sourceAnchorName)
	local targetAnchor = findPart(targetModel, targetAnchorName)
	if not sourceAnchor or not targetAnchor then return nil end
	local delta = targetAnchor.CFrame * sourceAnchor.CFrame:Inverse()
	local clones = {}
	for sourceName in pairs(mapping) do
		local source = findPart(template, sourceName)
		if not source then
			for _, clone in ipairs(clones) do clone:Destroy() end
			return nil
		end
		local clone = source:Clone()
		clone.Name = source.Name .. "ImportedVisual"
		clone.Anchored = true
		clone.CanCollide = false
		clone.CanTouch = false
		clone.CanQuery = false
		clone.Massless = true
		clone.CFrame = delta * source.CFrame
		clone:SetAttribute("CrashLabImportedVisual", true)
		clone.Parent = targetModel
		table.insert(clones, clone)
	end
	return clones
end

--- Adds the imported launcher as decorative meshes while preserving the procedural collision,
--- aiming pivot and fallback. The base is anchored to the Plinth; the barrel to its moving Pivot.
function ModelImport.attachLauncher(launcher, barrel)
	local template = imported.launcher
	if not template then return false end
	local baseClones = cloneLauncherGroup(template, launcher, "plinth", "Plinth", BASE_LAUNCHER_NODES)
	if not baseClones then return false end
	local barrelClones = cloneLauncherGroup(template, barrel, "pivot", "Pivot", BARREL_LAUNCHER_NODES)
	if not barrelClones then
		for _, clone in ipairs(baseClones) do clone:Destroy() end
		return false
	end
	local baseNames, barrelNames = {}, {}
	for _, name in pairs(BASE_LAUNCHER_NODES) do baseNames[name] = true end
	for _, name in pairs(BARREL_LAUNCHER_NODES) do barrelNames[name] = true end
	setPartGroupVisible(launcher, baseNames, false)
	setPartGroupVisible(barrel, barrelNames, false)
	return true
end

return ModelImport
