--!nocheck
-- DummyBuilder.lua (ModuleScript)
-- Builds "Buster", the crash-test dummy: 6 blocky body parts joined by BallSocketConstraints.
-- There is NO Humanoid: the ragdoll is the constraint rig itself (nothing fights the physics).
-- All parts start Anchored (loaded in the launcher) and are released by RunController.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("CrashLab"):WaitForChild("Config"))
local Build = require(script.Parent.Build)
local ModelImport = require(script.Parent.ModelImport)

local C = Build.Colors
local DummyBuilder = {}

local GOLD = Color3.fromRGB(255, 205, 45)
DummyBuilder.MAIN_PARTS = { "Torso", "Head", "LeftArm", "RightArm", "LeftLeg", "RightLeg" }

-- pos = centre relative to the torso; joint = shoulder/hip/neck point relative to the torso.
-- axis orients the attachment X axis (the BallSocket cone axis) along the limb's rest direction.
local LIMBS = {
	{ name = "Head", size = Vector3.new(2.4, 2.4, 2.4), pos = Vector3.new(0, 2.6, 0), joint = Vector3.new(0, 1.4, 0), axis = Vector3.new(0, 0, 90), cone = 50, twist = 35, ball = true },
	{ name = "LeftArm", size = Vector3.new(1.4, 2.8, 1.4), pos = Vector3.new(-2.1, 0, 0), joint = Vector3.new(-1.4, 1.0, 0), axis = Vector3.new(0, 0, -90), cone = 110, twist = 45 },
	{ name = "RightArm", size = Vector3.new(1.4, 2.8, 1.4), pos = Vector3.new(2.1, 0, 0), joint = Vector3.new(1.4, 1.0, 0), axis = Vector3.new(0, 0, -90), cone = 110, twist = 45 },
	{ name = "LeftLeg", size = Vector3.new(1.4, 2.8, 1.4), pos = Vector3.new(-0.7, -2.8, 0), joint = Vector3.new(-0.7, -1.4, 0), axis = Vector3.new(0, 0, -90), cone = 70, twist = 25 },
	{ name = "RightLeg", size = Vector3.new(1.4, 2.8, 1.4), pos = Vector3.new(0.7, -2.8, 0), joint = Vector3.new(0.7, -1.4, 0), axis = Vector3.new(0, 0, -90), cone = 70, twist = 25 },
}

local function tierValue(list, tier)
	return list[math.clamp(tier or 0, 0, #list - 1) + 1]
end

function DummyBuilder.build(parent, cf, tiers, hasHat, cosmeticId)
	tiers = tiers or {}
	local P = Config.Physics.dummy
	local phys = PhysicalProperties.new(
		P.density,
		tierValue(P.frictionByTier, tiers.bearings),
		tierValue(P.elasticityByTier, tiers.rubber),
		1,
		1
	)

	local model = Instance.new("Model")
	model.Name = "Buster"

	local function main(name, size, offset, color, ball)
		local extra = { CustomPhysicalProperties = phys, CollisionGroup = "Dummy" }
		local p
		if ball then
			p = Build.ball(model, name, size.X, cf * CFrame.new(offset), color, Enum.Material.SmoothPlastic, extra)
		else
			p = Build.part(model, name, size, cf * CFrame.new(offset), color, Enum.Material.SmoothPlastic, extra)
		end
		return p
	end

	local function detail(name, size, rel, color, base, shape, material)
		local extra = Build.decor({ Massless = true, CollisionGroup = "Dummy" })
		local p
		if shape == "ball" then
			p = Build.ball(model, name, size.X, cf * rel, color, material or Enum.Material.SmoothPlastic, extra)
		elseif shape == "cylinder" then
			p = Build.cylinder(model, name, size.X, size.Y, cf * rel, color, material or Enum.Material.SmoothPlastic, extra)
		else
			p = Build.part(model, name, size, cf * rel, color, material or Enum.Material.SmoothPlastic, extra)
		end
		Build.weld(base, p)
		return p
	end

	local torso = main("Torso", Vector3.new(2.8, 2.8, 1.4), Vector3.zero, C.Yellow, false)
	model.PrimaryPart = torso
	local parts = { Torso = torso }

	for _, limb in ipairs(LIMBS) do
		local color = limb.ball and C.Yellow or C.Yellow
		local p = main(limb.name, limb.size, limb.pos, color, limb.ball)
		parts[limb.name] = p

		local a0 = Instance.new("Attachment")
		a0.Name = limb.name .. "_A0"
		a0.Position = limb.joint
		a0.Orientation = limb.axis
		a0.Parent = torso
		local a1 = Instance.new("Attachment")
		a1.Name = limb.name .. "_A1"
		a1.Position = limb.joint - limb.pos
		a1.Orientation = limb.axis
		a1.Parent = p

		local bs = Instance.new("BallSocketConstraint")
		bs.Name = limb.name .. "_Joint"
		bs.Attachment0 = a0
		bs.Attachment1 = a1
		bs.LimitsEnabled = true
		bs.UpperAngle = limb.cone
		bs.TwistLimitsEnabled = true
		bs.TwistLowerAngle = -limb.twist
		bs.TwistUpperAngle = limb.twist
		bs.Restitution = 0
		pcall(function()
			bs.MaxFrictionTorque = 4 -- a little joint drag so limbs flop but do not jitter forever
		end)
		bs.Parent = torso
	end

	-- crash-test markings: black bands on limbs, target on the chest, face
	for _, limb in ipairs(LIMBS) do
		if not limb.ball then
			detail(limb.name .. "Band", Vector3.new(1.5, 0.45, 1.5), CFrame.new(limb.pos + Vector3.new(0, 0.2, 0)), C.Black, parts[limb.name], "part")
		end
	end
	local chestRot = CFrame.Angles(0, math.pi / 2, 0)
	detail("ChestTarget", Vector3.new(0.15, 1.9, 1.9), CFrame.new(0, 0.1, -0.72) * chestRot, C.Black, torso, "cylinder")
	detail("ChestTargetCore", Vector3.new(0.17, 1.1, 1.1), CFrame.new(0, 0.1, -0.74) * chestRot, C.Yellow, torso, "cylinder")
	for _, sx in ipairs({ -0.55, 0.55 }) do
		detail("Eye", Vector3.new(0.45, 0.45, 0.45), CFrame.new(sx, 2.85, -1.12), C.Black, parts.Head, "ball")
	end
	detail("Mouth", Vector3.new(1.1, 0.18, 0.15), CFrame.new(0, 2.25, -1.17), C.Black, parts.Head, "part")

	-- Superball Rubber: red rubber bumpers (hands -> feet -> helmet)
	local rubber = tiers.rubber or 0
	if rubber >= 1 then
		for _, sx in ipairs({ -2.1, 2.1 }) do
			detail("RubberHand", Vector3.new(2.2, 2.2, 2.2), CFrame.new(sx, -1.7, 0), C.Red, parts[sx < 0 and "LeftArm" or "RightArm"], "ball")
		end
	end
	if rubber >= 2 then
		for _, sx in ipairs({ -0.7, 0.7 }) do
			detail("RubberFoot", Vector3.new(2.3, 2.3, 2.3), CFrame.new(sx, -4.3, 0), C.Red, parts[sx < 0 and "LeftLeg" or "RightLeg"], "ball")
		end
	end
	if rubber >= 3 then
		local helmet = detail("RubberHelmet", Vector3.new(3.3, 3.3, 3.3), CFrame.new(0, 2.6, 0), C.Red, parts.Head, "ball")
		helmet.Transparency = 0.45
	end

	-- Greased Bearings: roller-skate wheels, one more row per tier
	local bearings = tiers.bearings or 0
	if bearings >= 1 then
		local zs = { { 0 }, { -0.45, 0.45 }, { -0.6, 0, 0.6 } }
		for _, sx in ipairs({ -0.7, 0.7 }) do
			for i, z in ipairs(zs[bearings]) do
				detail("SkateWheel", Vector3.new(1.2, 0.7, 0.7), CFrame.new(sx, -4.5, z), C.Black, parts[sx < 0 and "LeftLeg" or "RightLeg"], "cylinder")
				detail("SkateHub", Vector3.new(1.3, 0.3, 0.3), CFrame.new(sx, -4.5, z), C.Yellow, parts[sx < 0 and "LeftLeg" or "RightLeg"], "cylinder")
			end
		end
	end

	-- Golden Hardhat cosmetic (unlocked by breaking the sign)
	if hasHat then
		DummyBuilder.addHat(model, parts.Head, cf * CFrame.new(0, 2.6, 0), 2.4, true)
	end

	-- Prefer a complete imported GLB only when it exactly matches the selected appearance. If the
	-- Studio import is absent, incomplete, or would omit a purchased upgrade/hat, retain the full
	-- procedural outfit instead of showing a mismatched mesh.
	local importedTemplate, importedMatchesState = ModelImport.templateFor(cosmeticId, tiers, hasHat)
	if not importedMatchesState and cosmeticId then
		local ok, Cosmetics = pcall(require, script.Parent.Cosmetics)
		if ok and Cosmetics then Cosmetics.apply(model, parts, cosmeticId) end
	end

	-- name tag
	local tag = Instance.new("BillboardGui")
	tag.Name = "NameTag"
	tag.Size = UDim2.fromOffset(110, 30)
	tag.StudsOffset = Vector3.new(0, 3.2, 0)
	tag.AlwaysOnTop = false
	tag.MaxDistance = 250
	tag.Adornee = parts.Head
	tag.Parent = parts.Head
	local text = Instance.new("TextLabel")
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 1
	text.Text = "BUSTER"
	text.TextColor3 = C.White
	text.TextStrokeTransparency = 0
	text.Font = Enum.Font.FredokaOne
	text.TextScaled = true
	text.Parent = tag

	-- Optional complete GLB visual. Every imported node is welded to the corresponding real rig
	-- part as a massless non-collider; no imported model participates in physics or scoring.
	ModelImport.attachRig(model, importedTemplate)

	model.Parent = parent
	return model
end

-- Dome + brim welded to a head part. headCF is the head centre, width its approximate width.
function DummyBuilder.addHat(model, head, headCF, width, anchored)
	local k = width / 2.4
	local extra = Build.decor({ Massless = true, Anchored = anchored and true or false })
	local domeCF = headCF * CFrame.new(0, 1.0 * k, 0)
	local dome = Build.ball(model, "HardhatDome", 2.5 * k, domeCF, GOLD, Enum.Material.Metal, extra)
	local brim = Build.upright(model, "HardhatBrim", 0.2 * k, 3.2 * k, headCF * CFrame.new(0, 0.55 * k, 0), GOLD, Enum.Material.Metal, extra)
	dome.Reflectance = 0.25
	brim.Reflectance = 0.25
	Build.weld(head, dome)
	Build.weld(head, brim)
	if model:IsA("Model") and model.Name ~= "Buster" then
		dome.Name = "GoldenHardhatPart"
		brim.Name = "GoldenHardhatPart"
	end
	return dome, brim
end

-- Golden Hardhat on a player's avatar (R6/R15 Head). Idempotent.
function DummyBuilder.attachHatToCharacter(character)
	if not character or character:FindFirstChild("GoldenHardhat") then
		return
	end
	local head = character:FindFirstChild("Head")
	if not head then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "GoldenHardhat"
	local width = math.max(head.Size.X, 1.2) * 1.15
	local k = width / 2.4
	local headCF = head.CFrame * CFrame.new(0, 0.1, 0)
	local extra = Build.decor({ Massless = true, Anchored = false })
	local dome = Build.ball(folder, "Dome", 2.5 * k, headCF * CFrame.new(0, 0.7 * k, 0), GOLD, Enum.Material.Metal, extra)
	local brim = Build.upright(folder, "Brim", 0.2 * k, 3.2 * k, headCF * CFrame.new(0, 0.35 * k, 0), GOLD, Enum.Material.Metal, extra)
	dome.Reflectance = 0.25
	brim.Reflectance = 0.25
	Build.weld(head, dome)
	Build.weld(head, brim)
	folder.Parent = character
end

function DummyBuilder.mainParts(model)
	local list = {}
	for _, name in ipairs(DummyBuilder.MAIN_PARTS) do
		local p = model:FindFirstChild(name)
		if p then
			list[#list + 1] = p
		end
	end
	return list
end

function DummyBuilder.setAnchored(model, anchored)
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = anchored
		end
	end
end

return DummyBuilder
