--!nonstrict
--[[
	RAGDOLL CRASH LAB — Build.luau (server)
	Small helpers for programmatic geometry. Everything in the Crashyard is built
	from these: no paid assets, no manual map assembly, no meshes or asset IDs.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local PhysicsService = game:GetService("PhysicsService")

local Config = require(ReplicatedStorage.CrashLabShared.Config)

local Build = {}

local COLLISION_GROUPS = {
	Config.Physics.LimbCollisionGroup,
	Config.Physics.LauncherCollisionGroup,
	Config.Physics.PropCollisionGroup,
}

-- Registered once; failures are tolerated (the muzzle clearance also keeps Buster
-- away from the barrel geometry).
function Build.SetupCollisionGroups(): boolean
	local ok = true
	for _, name in ipairs(COLLISION_GROUPS) do
		local success = pcall(function()
			PhysicsService:RegisterCollisionGroup(name)
		end)
		if not success then
			-- Already registered is fine; report false only for a genuinely missing group.
			local registered = false
			for _, group in ipairs(PhysicsService:GetRegisteredCollisionGroups()) do
				if group.name == name then
					registered = true
				end
			end
			if not registered then
				ok = false
				warn("[CrashLab] Could not register collision group", name)
			end
		end
	end
	pcall(function()
		PhysicsService:CollisionGroupSetCollidable(Config.Physics.LimbCollisionGroup, Config.Physics.LauncherCollisionGroup, false)
		PhysicsService:CollisionGroupSetCollidable(Config.Physics.LimbCollisionGroup, Config.Physics.LimbCollisionGroup, true)
		PhysicsService:CollisionGroupSetCollidable(Config.Physics.LauncherCollisionGroup, Config.Physics.PropCollisionGroup, false)
	end)
	return ok
end

function Build.Color(name: string): Color3
	local rgb = Config.rgb(name)
	return Color3.fromRGB(rgb[1], rgb[2], rgb[3])
end

export type PartOptions = {
	parent: Instance?,
	name: string?,
	size: Vector3,
	cframe: CFrame,
	color: string?,
	material: any?,
	shape: any?,
	anchored: boolean?,
	canCollide: boolean?,
	canQuery: boolean?,
	canTouch: boolean?,
	transparency: number?,
	physics: boolean?,
	collisionGroup: string?,
	massless: boolean?,
	castShadow: boolean?,
}

-- The single part factory used by every builder.
function Build.Part(options: PartOptions): Part
	local part = Instance.new("Part")
	part.Name = options.name or "Part"
	part.Size = options.size
	part.CFrame = options.cframe
	part.Anchored = options.anchored ~= false
	part.CanCollide = options.canCollide ~= false
	part.CanQuery = options.canQuery ~= false
	part.CanTouch = options.canTouch == true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Material = options.material or Enum.Material.SmoothPlastic
	part.Color = Build.Color(options.color or "White")
	part.Transparency = options.transparency or 0
	part.CastShadow = options.castShadow ~= false
	if options.shape then
		part.Shape = options.shape
	end
	if options.massless then
		part.Massless = true
	end
	if options.physics then
		part.CustomPhysicalProperties = PhysicalProperties.new(
			Config.Physics.Density,
			Config.Physics.Friction[1],
			Config.Physics.Elasticity[1],
			Config.Physics.FrictionWeight,
			Config.Physics.ElasticityWeight
		)
	end
	if options.collisionGroup then
		part.CollisionGroup = options.collisionGroup
	end
	if options.parent then
		part.Parent = options.parent
	end
	return part
end

-- A flat decal-free text plate (SurfaceGui + TextLabel). No asset IDs involved.
function Build.TextSurface(part: Part, text: string, face: any, textColor: string?, bgColor: string?, font: any?): SurfaceGui
	local surface = Instance.new("SurfaceGui")
	surface.Name = "Text"
	surface.Face = face
	surface.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	surface.PixelsPerStud = 40
	surface.LightInfluence = 0
	surface.Adornee = part
	local label = Instance.new("TextLabel")
	label.Name = "Label"
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundColor3 = Build.Color(bgColor or "BlueDark")
	label.BackgroundTransparency = if bgColor then 0 else 1
	label.BorderSizePixel = 0
	label.Text = text
	label.TextColor3 = Build.Color(textColor)
	label.TextScaled = true
	label.TextWrapped = true
	label.Font = font or Enum.Font.FredokaOne
	label.TextStrokeTransparency = 0.65
	label.TextStrokeColor3 = Build.Color("Black")
	label.Parent = surface
	surface.Parent = part
	return surface
end

-- Floating label that always faces the camera (no assets).
function Build.FloatingLabel(adornee: BasePart, text: string, offsetY: number, colorName: string, textSize: number): BillboardGui
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "Float"
	billboard.Size = UDim2.fromOffset(240, 56)
	billboard.StudsOffsetWorldSpace = Vector3.new(0, offsetY, 0)
	billboard.AlwaysOnTop = false
	billboard.MaxDistance = 420
	billboard.LightInfluence = 0
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextColor3 = Build.Color(colorName)
	label.TextScaled = true
	label.TextStrokeTransparency = 0.4
	label.TextStrokeColor3 = Build.Color("Black")
	label.Font = Enum.Font.FredokaOne
	label.Parent = billboard
	billboard.Parent = adornee
	return billboard
end

function Build.Weld(part0: BasePart, part1: BasePart): WeldConstraint
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = part0
	weld.Part1 = part1
	weld.Parent = part0
	return weld
end

-- Cylinder part that stands upright (Roblox cylinders are X-axis aligned).
function Build.UprightCylinder(options: PartOptions, height: number, diameter: number): Part
	local opts = table.clone(options)
	opts.size = Vector3.new(height, diameter, diameter)
	opts.shape = Enum.PartType.Cylinder
	opts.cframe = options.cframe * CFrame.Angles(0, 0, math.rad(90))
	return Build.Part(opts)
end

-- Attach an attribute-driven prop identity used by the server hit validation.
function Build.TagProp(part: BasePart, kind: string, id: string, laneIndex: number)
	part:SetAttribute("PropKind", kind)
	part:SetAttribute("PropId", id)
	part:SetAttribute("LaneIndex", laneIndex)
	part:SetAttribute("Broken", false)
end

return Build
