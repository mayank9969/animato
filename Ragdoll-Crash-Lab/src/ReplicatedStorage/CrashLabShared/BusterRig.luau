--!nonstrict
--[[
	RAGDOLL CRASH LAB — BusterRig.luau (shared)
	Geometry + articulation for Buster. The SERVER calls BusterRig.Build to create the
	real body that physics simulates. The module is shared so any future caller (a
	tutorial ghost, a menu dummy) gets exactly the same rig; the `ghost` option builds a
	non-colliding, translucent copy and is not used by the shipped client, which draws
	only the trajectory dots next to the server's real Buster.

	Articulation (this is the ragdoll implementation):
	  loaded  -> every Motor6D Enabled, every BallSocket/Hinge disabled, parts anchored
	  launched-> every Motor6D disabled, every BallSocket/Hinge enabled, parts free

	There is no Humanoid on purpose: no engine auto-ragdoll or re-posing, only the
	constraints drive the body.
]]

local Config = require("./Config")

local BusterRig = {}

-- Geometry and joints all come from Config.Rig so the numeric tuning lives in one
-- file (and the headless tests can validate the articulation without Roblox).
local function v3(t): Vector3
	return Vector3.new(t[1], t[2], t[3])
end

-- Build the part list with real Vector3/CFrame-independent values.
BusterRig.Parts = {}
for _, def in ipairs(Config.Rig.Parts) do
	table.insert(BusterRig.Parts, {
		name = def.name,
		size = v3(def.size),
		offset = v3(def.offset),
		color = def.color,
		material = Enum.Material.Fabric,
	})
end

-- Joints carry a "roomy" pivot: the point in the CHILD part's local space that gives
-- the greatest overlap between the two parts, so a hinged knee or elbow can never
-- separate the blocks visually when the limit is hit.
BusterRig.Joints = {}
BusterRig.PartNames = {}
for _, def in ipairs(Config.Rig.Parts) do
	BusterRig.PartNames[def.name] = def
end
for _, joint in ipairs(Config.Rig.Joints) do
	local parentDef = BusterRig.PartNames[joint.part0]
	local childDef = BusterRig.PartNames[joint.part1]
	local pivot = v3(joint.pivot)
	local parentCentre = v3(parentDef.offset)
	local childCentre = v3(childDef.offset)
	-- world-local pivot point of this joint
	local worldPivot = parentCentre + pivot
	-- child-side attachment: pivot expressed from the child's centre
	local childPivot = worldPivot - childCentre
	-- centre of the overlap region between the two boxes at rest
	local overlapLow = Vector3.new(
		math.max(parentCentre.X - parentDef.size[1] / 2, childCentre.X - childDef.size[1] / 2),
		math.max(parentCentre.Y - parentDef.size[2] / 2, childCentre.Y - childDef.size[2] / 2),
		math.max(parentCentre.Z - parentDef.size[3] / 2, childCentre.Z - childDef.size[3] / 2)
	)
	local overlapHigh = Vector3.new(
		math.min(parentCentre.X + parentDef.size[1] / 2, childCentre.X + childDef.size[1] / 2),
		math.min(parentCentre.Y + parentDef.size[2] / 2, childCentre.Y + childDef.size[2] / 2),
		math.min(parentCentre.Z + parentDef.size[3] / 2, childCentre.Z + childDef.size[3] / 2)
	)
	local overlap = (overlapLow + overlapHigh) / 2
	-- Prefer the overlap centre when the boxes actually overlap; otherwise fall back
	-- to the geometric pivot (no overlap means a visible gap either way).
	local useOverlap = overlapLow.Y <= overlapHigh.Y and overlapLow.X <= overlapHigh.X
	local chosen = if useOverlap then overlap - parentCentre else pivot

	table.insert(BusterRig.Joints, {
		name = joint.name,
		part0 = joint.part0,
		part1 = joint.part1,
		pivot = chosen, -- relative to part0 centre
		childPivot = if useOverlap then overlap - childCentre else childPivot,
		kind = joint.kind,
		axis = joint.axis,
		limit = joint.limit,
		lower = joint.lower,
		upper = joint.upper,
	})
end

local function color(name: string): Color3
	local rgb = Config.rgb(name)
	return Color3.fromRGB(rgb[1], rgb[2], rgb[3])
end

local function newPart(props: any): Part
	local part = Instance.new("Part")
	part.Name = props.name or "Part"
	part.Size = props.size
	part.CFrame = props.cframe
	part.Anchored = props.anchored
	part.CanCollide = props.canCollide
	part.CanQuery = props.canQuery
	part.CanTouch = false
	part.Color = color(props.color or "Dummy")
	part.Material = props.material or Enum.Material.Fabric
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.CastShadow = props.castShadow ~= false
	if props.transparency then
		part.Transparency = props.transparency
	end
	if props.massless then
		part.Massless = true
	end
	if props.physics then
		part.CustomPhysicalProperties = PhysicalProperties.new(
			Config.Physics.Density,
			Config.Physics.Friction[1],
			Config.Physics.Elasticity[1],
			Config.Physics.FrictionWeight,
			Config.Physics.ElasticityWeight
		)
	end
	part.Parent = props.parent
	return part
end

function BusterRig.SetRigid(model: Model, rigid: boolean)
	for _, descendant in ipairs(model:GetDescendants()) do
		if descendant:IsA("Motor6D") then
			descendant.Enabled = rigid
		elseif descendant:IsA("BallSocketConstraint") or descendant:IsA("HingeConstraint") then
			descendant.Enabled = not rigid
		end
	end
end

-- options: { parent, laneIndex, rubberTier, goldHardhat, ghost, decorOnlyNameplate }
function BusterRig.Build(rootCFrame: CFrame, options: any)
	options = options or {}
	local parent = options.parent
	local ghost = options.ghost == true

	local model = Instance.new("Model")
	model.Name = "Buster"
	if ghost then
		model.Name = "GhostBuster"
		model:SetAttribute("Ghost", true)
	end
	if parent then
		model.Parent = parent
	end

	local root = newPart({
		parent = model,
		name = "HumanoidRootPart",
		size = Vector3.new(1.4, 1.4, 0.8),
		cframe = rootCFrame,
		color = "Dummy",
		transparency = 1,
		canCollide = false,
		canQuery = false,
		anchored = true,
		castShadow = false,
		physics = not ghost,
	})
	root:SetAttribute("BusterPart", true)

	local parts = {}
	for _, def in ipairs(BusterRig.Parts) do
		local part = newPart({
			parent = model,
			name = def.name,
			size = def.size,
			cframe = rootCFrame * CFrame.new(def.offset),
			color = def.color,
			material = def.material,
			canCollide = not ghost,
			canQuery = false,
			anchored = true,
			castShadow = not ghost,
			physics = not ghost,
		})
		if ghost then
			part.Transparency = 0.55
			part.CanCollide = false
		end
		part:SetAttribute("BusterPart", true)
		parts[def.name] = part
	end

	local function weldTo(parentPart: Part, child: Part, weldName: string)
		local weld = Instance.new("WeldConstraint")
		weld.Name = weldName
		weld.Part0 = parentPart
		weld.Part1 = child
		weld.Parent = parentPart
		return weld
	end

	-- Face (eyes + smile) welded to the head.
	local head = parts.Head
	local function face(name: string, offset: Vector3, size: Vector3, col: string, isBall: boolean)
		local f = newPart({
			parent = model,
			name = name,
			size = size,
			cframe = head.CFrame * CFrame.new(offset),
			color = col,
			canCollide = false,
			canQuery = false,
			anchored = true,
			massless = true,
			castShadow = false,
			transparency = if ghost then 0.55 else 0,
		})
		if isBall then
			f.Shape = Enum.PartType.Ball
		end
		f:SetAttribute("Decor", true)
		weldTo(head, f, "FaceWeld")
		return f
	end
	face("FaceLeftEye", Vector3.new(-0.4, 0.15, 0.86), Vector3.new(0.32, 0.32, 0.12), "Black", true)
	face("FaceRightEye", Vector3.new(0.4, 0.15, 0.86), Vector3.new(0.32, 0.32, 0.12), "Black", true)
	face("FaceSmile", Vector3.new(0, -0.45, 0.87), Vector3.new(0.9, 0.16, 0.1), "Black", false)

	-- Boots.
	for _, side in ipairs({ -1, 1 }) do
		local bootName = (side < 0 and "Left" or "Right")
		local boot = newPart({
			parent = model,
			name = bootName .. "Boot",
			size = Vector3.new(1.05, 0.55, 1.6),
			cframe = rootCFrame * CFrame.new(side * 0.6, -5.35, 0.28),
			color = "Rubber",
			canCollide = not ghost,
			canQuery = false,
			anchored = true,
			castShadow = not ghost,
			physics = not ghost,
			transparency = if ghost then 0.55 else 0,
		})
		boot:SetAttribute("BusterPart", true)
		weldTo(parts[bootName .. "LowerLeg"], boot, "BootWeld")
	end

	-- Superball Rubber visual tiers: coloured bands.
	local rubberTier = options.rubberTier or 0
	if rubberTier > 0 then
		local bandColors = { "Orange", "Yellow", "Green" }
		local bandColor = bandColors[math.clamp(rubberTier, 1, 3)]
		for _, limbName in ipairs({ "LeftUpperArm", "RightUpperArm", "LeftLowerLeg", "RightLowerLeg" }) do
			local limb = parts[limbName]
			local band = newPart({
				parent = model,
				name = "RubberBand",
				size = Vector3.new(limb.Size.X + 0.12, 0.35 * rubberTier, limb.Size.Z + 0.12),
				cframe = limb.CFrame * CFrame.new(0, 0.25, 0),
				color = bandColor,
				material = Enum.Material.Neon,
				canCollide = false,
				canQuery = false,
				anchored = true,
				massless = true,
				castShadow = false,
				transparency = if ghost then 0.55 else 0,
			})
			band:SetAttribute("Decor", true)
			weldTo(limb, band, "BandWeld")
		end
	end

	-- Golden Hardhat cosmetic.
	if options.goldHardhat then
		local hat = newPart({
			parent = model,
			name = "GoldenHardhat",
			size = Vector3.new(1.95, 0.6, 1.95),
			cframe = head.CFrame * CFrame.new(0, 0.9, 0),
			color = "Gold",
			material = Enum.Material.Neon,
			canCollide = false,
			canQuery = false,
			anchored = true,
			massless = true,
			castShadow = false,
			transparency = if ghost then 0.55 else 0,
		})
		hat:SetAttribute("Decor", true)
		weldTo(head, hat, "HatWeld")
	end

	-- Joints: Motor6D for the rigid pose + shared attachments + physics constraint.
	local joints = {}
	for _, joint in ipairs(BusterRig.Joints) do
		local part0 = parts[joint.part0]
		local part1 = parts[joint.part1]
		local c0 = CFrame.new(joint.pivot)
		local c1 = CFrame.new(joint.childPivot)

		local motor = Instance.new("Motor6D")
		motor.Name = joint.name
		motor.Part0 = part0
		motor.Part1 = part1
		motor.C0 = c0
		motor.C1 = c1
		motor.Parent = part1

		local att0 = Instance.new("Attachment")
		att0.Name = joint.name .. "A0"
		att0.CFrame = c0
		att0.Parent = part0
		local att1 = Instance.new("Attachment")
		att1.Name = joint.name .. "A1"
		att1.CFrame = c1
		att1.Parent = part1

		local constraint
		if joint.kind == "hinge" then
			local hinge = Instance.new("HingeConstraint")
			hinge.Name = joint.name .. "Hinge"
			hinge.Attachment0 = att0
			hinge.Attachment1 = att1
			hinge.LimitsEnabled = true
			hinge.LowerAngle = joint.lower
			hinge.UpperAngle = joint.upper
			hinge.Parent = part1
			att0.Axis = Vector3.new(1, 0, 0)
			att1.Axis = Vector3.new(1, 0, 0)
			att1.SecondaryAxis = Vector3.new(0, 1, 0)
			constraint = hinge
		else
			local ball = Instance.new("BallSocketConstraint")
			ball.Name = joint.name .. "Ball"
			ball.Attachment0 = att0
			ball.Attachment1 = att1
			ball.LimitsEnabled = true
			ball.UpperAngle = joint.limit
			ball.TwistLimitsEnabled = true
			ball.UpperTwist = joint.limit
			ball.LowerTwist = -joint.limit
			ball.Parent = part1
			constraint = ball
		end
		table.insert(joints, { name = joint.name, motor = motor, constraint = constraint })
	end

	BusterRig.SetRigid(model, true)
	model.PrimaryPart = root

	return { model = model, root = root, parts = parts, joints = joints }
end

return BusterRig
