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
