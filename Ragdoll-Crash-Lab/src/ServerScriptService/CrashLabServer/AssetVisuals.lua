--!nocheck
-- Optional visual-only bridge for the Egg Retrieval asset pack.
-- Imported GLB Models are placed in ServerStorage.RCL_Modules (preferred) or
-- ReplicatedStorage.RCL_Modules. Missing assets are deliberately a no-op so the
-- procedural course remains playable before Studio imports are completed.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local AssetVisuals = {}

-- The pack's guide assumes Studio imports with a bounding-box-centre Model pivot.
-- These offsets move that pivot back to the asset's authored origin (stud units).
local BBOX_CENTERS = {
	RCL_Egg_MossyPatch = Vector3.new(0, 1.525, 0),
	RCL_Egg_BrassStitched = Vector3.new(0, 1.51, 0),
	RCL_Egg_GlowRibbed = Vector3.new(0, 1.6, 0),
	RCL_Nest_Twig_Ring = Vector3.new(0, 0.639, 0),
	RCL_Nest_Stone_Ring = Vector3.new(0.144, 0.681, -0.016),
	RCL_Nest_Moss_Bowl = Vector3.new(0.026, 1, 0),
	RCL_Tree_Pine = Vector3.new(0.109, 6.45, 0),
	RCL_Tree_Round = Vector3.new(0.099, 6.22, 0),
	RCL_Rock_Large = Vector3.new(0.126, 3.377, 0.59),
	RCL_Rock_Medium = Vector3.new(-0.028, 1.807, -0.231),
	RCL_Bush_Cover = Vector3.new(0.099, 1.82, -0.433),
	RCL_Fern_Plant = Vector3.new(0.078, 1.156, 0),
	RCL_Grass_Tuft = Vector3.new(0, 1.28, 0),
	RCL_Decor_GlowMushrooms = Vector3.new(0.052, 1.1, 0.105),
	RCL_Route_Outer_LanternMarker = Vector3.new(0.895, 3.2, 0),
	RCL_Hub_PaddedWall_16x10 = Vector3.new(0, 5, -0.385),
	RCL_Hub_Decor_CrateStack = Vector3.new(0.1, 3, 0.178),
	RCL_Hub_Decor_ToolBench = Vector3.new(0, 4.05, 0.15),
	RCL_Hub_Decor_HangLamp = Vector3.new(0, 3.325, 0),
	RCL_Hub_Decor_PaddedBumper = Vector3.new(0, 1.6, 0),
	RCL_Sign_Hub_Launch = Vector3.new(0, 6.2, -0.055),
	RCL_Sign_Hub_Upgrades = Vector3.new(0, 6.236, -0.055),
	RCL_Sign_Hub_Hatchery = Vector3.new(0, 6.15, -0.1),
	RCL_Hatchery_Incubator = Vector3.new(-0.017, 3.35, -0.374),
	RCL_Hatchery_EggDisplayStand = Vector3.new(0, 2.55, 0),
	RCL_Hatchery_HeatLampRack = Vector3.new(0, 3.375, 0),
	RCL_Hatchery_Workbench_8x3 = Vector3.new(0, 3.15, 0.15),
	RCL_Hatchery_NestBox_Warmer = Vector3.new(0, 1.475, 0),
	RCL_Route_Inner_Path_6x16 = Vector3.new(0.003, 0.27, 0.051),
	RCL_Route_Inner_HazardMarker_Cone = Vector3.new(0, 1.45, 0),
	RCL_Route_Inner_HazardMarker_Triangle = Vector3.new(0, 3.258, 0),
	RCL_Route_Outer_Boardwalk_12x24_Rails = Vector3.new(0, -0.325, 0),
	RCL_Route_Outer_Boardwalk_Corner_12x12 = Vector3.new(0, -0.325, 0),
	RCL_Route_Outer_CoverPost = Vector3.new(0, 3.75, -0.07),
	RCL_Route_Outer_CoverPlanter = Vector3.new(0, 1.45, 0),
	RCL_Guardian_ZoneMarker_Ring = Vector3.new(0, 0.86, 0),
	RCL_Guardian_LanternPost = Vector3.new(0.063, 3.489, 0.023),
	RCL_Guardian_PerchRock = Vector3.new(-0.063, 2.266, -0.424),
	RCL_Nest_Log_Hollow = Vector3.new(1.15, 2.1, 0),
	RCL_Sign_Nest_Near = Vector3.new(0, 4, 0),
	RCL_Sign_Nest_Mid = Vector3.new(0, 4, 0),
	RCL_Sign_Nest_Far = Vector3.new(0, 4, 0),
	RCL_SafeGate_Arch = Vector3.new(0, 8.85, -0.9),
	RCL_SafeGate_BankPad_12x8 = Vector3.new(0, -0.23, 0),
	RCL_Route_GatePlaza_Tile_20x20 = Vector3.new(0, -0.42, 0),
	RCL_Lane_FloorSection_16x16 = Vector3.new(0, -0.075, 0),
	RCL_Lane_SideRail_16 = Vector3.new(0, 1.525, 0),
	RCL_Lane_Chevron_Floor = Vector3.new(0, 0.09, 0.14),
	RCL_Lane_DistanceMarker_25 = Vector3.new(0, 4.46, 0),
	RCL_Lane_DistanceMarker_50 = Vector3.new(0, 4.46, 0),
	RCL_Lane_DistanceMarker_100 = Vector3.new(0, 4.46, 0),
	RCL_Lane_DistanceMarker_150 = Vector3.new(0, 4.46, 0),
	RCL_Lane_LandingZone_Pad_32x32 = Vector3.new(0, 0.15, 0),
}

local function templateFolder()
	return ServerStorage:FindFirstChild("RCL_Modules") or ReplicatedStorage:FindFirstChild("RCL_Modules")
end

local function makeVisualOnly(model)
	for _, child in ipairs(model:GetDescendants()) do
		if child:IsA("LuaSourceContainer") or child:IsA("ProximityPrompt") or child:IsA("ClickDetector") then
			child:Destroy()
		elseif child:IsA("BasePart") then
			child:SetAttribute("CrashLabBaseTransparency", child.Transparency)
			child.Anchored = true
			child.CanCollide = false
			child.CanTouch = false
			child.CanQuery = false
			child.Massless = true
		end
	end
	if model:IsA("BasePart") then
		model.Anchored = true
		model.CanCollide = false
		model.CanTouch = false
		model.CanQuery = false
		model.Massless = true
	end
	model:SetAttribute("CrashLabAssetVisual", true)
end

function AssetVisuals.available(assetName)
	local folder = templateFolder()
	local template = folder and folder:FindFirstChild(assetName)
	return template ~= nil and (template:IsA("Model") or template:IsA("BasePart"))
end

-- `originCFrame` is the authored asset origin in world space. Imports should be Models;
-- a lone MeshPart is wrapped so the same pivot logic can be used.
function AssetVisuals.setVisible(model, visible)
	if not model then return end
	for _, child in ipairs(model:GetDescendants()) do
		if child:IsA("BasePart") then
			local original = child:GetAttribute("CrashLabBaseTransparency")
			child.Transparency = visible and (type(original) == "number" and original or 0) or 1
		end
	end
end

function AssetVisuals.place(parent, assetName, originCFrame)
	local folder = templateFolder()
	local template = folder and folder:FindFirstChild(assetName)
	if not template then return nil end

	local clone
	if template:IsA("Model") then
		clone = template:Clone()
	elseif template:IsA("BasePart") then
		clone = Instance.new("Model")
		local part = template:Clone()
		part.Parent = clone
		clone.PrimaryPart = part
	else
		return nil
	end

	clone.Name = "AssetVisual_" .. assetName
	makeVisualOnly(clone)
	clone.Parent = parent
	local bboxOffset = BBOX_CENTERS[assetName] or Vector3.zero
	clone:PivotTo(originCFrame * CFrame.new(bboxOffset))
	return clone
end

return AssetVisuals
