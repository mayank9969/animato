--!nocheck
-- Build.lua (ModuleScript) - small helpers for creating parts, labels, debris and collision groups.

local PhysicsService = game:GetService("PhysicsService")
local Debris = game:GetService("Debris")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("CrashLab"):WaitForChild("Config"))

local Build = {}

Build.Colors = {
	Blue = Color3.fromRGB(0, 110, 255),
	DarkBlue = Color3.fromRGB(12, 48, 130),
	Yellow = Color3.fromRGB(255, 205, 0),
	Orange = Color3.fromRGB(255, 120, 10),
	Concrete = Color3.fromRGB(165, 165, 170),
	White = Color3.fromRGB(245, 245, 245),
	Black = Color3.fromRGB(25, 25, 28),
	Red = Color3.fromRGB(230, 55, 50),
	Green = Color3.fromRGB(60, 195, 95),
	Purple = Color3.fromRGB(155, 85, 215),
	Teal = Color3.fromRGB(30, 190, 200),
}

local GROUPS = { "Dummy", "Launcher", "Debris" }

function Build.registerGroups()
	for _, name in ipairs(GROUPS) do
		pcall(function()
			PhysicsService:RegisterCollisionGroup(name)
		end)
	end
	local function set(a, b)
		local ok, err = pcall(function()
			PhysicsService:CollisionGroupSetCollidable(a, b, false)
		end)
		if not ok then
			warn("[CrashLab] collision group setup failed: " .. tostring(err))
		end
	end
	set("Dummy", "Dummy") -- limbs never fight each other
	set("Dummy", "Launcher") -- Buster never snags on the barrel
	set("Debris", "Dummy")
	set("Debris", "Debris")
	set("Debris", "Launcher")
end

function Build.part(parent, name, size, cf, color, material, extra)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Anchored = true
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if extra then
		for k, v in pairs(extra) do
			p[k] = v
		end
	end
	p.Parent = parent
	return p
end

-- Cylinder whose axis is the part's X axis (Roblox default). Good for wheels.
function Build.cylinder(parent, name, length, diameter, cf, color, material, extra)
	local e = { Shape = Enum.PartType.Cylinder }
	if extra then
		for k, v in pairs(extra) do
			e[k] = v
		end
	end
	return Build.part(parent, name, Vector3.new(length, diameter, diameter), cf, color, material, e)
end

-- Cylinder standing upright (axis = Y)
function Build.upright(parent, name, height, diameter, cf, color, material, extra)
	return Build.cylinder(parent, name, height, diameter, cf * CFrame.Angles(0, 0, math.pi / 2), color, material, extra)
end

-- Cylinder lying along the Z axis (barrel-like)
function Build.alongZ(parent, name, length, diameter, cf, color, material, extra)
	return Build.cylinder(parent, name, length, diameter, cf * CFrame.Angles(0, math.pi / 2, 0), color, material, extra)
end

function Build.ball(parent, name, diameter, cf, color, material, extra)
	local e = { Shape = Enum.PartType.Ball }
	if extra then
		for k, v in pairs(extra) do
			e[k] = v
		end
	end
	return Build.part(parent, name, Vector3.new(diameter, diameter, diameter), cf, color, material, e)
end

function Build.weld(a, b)
	local w = Instance.new("WeldConstraint")
	w.Part0 = a
	w.Part1 = b
	w.Parent = b
	return w
end

function Build.decor(extra)
	extra = extra or {}
	extra.CanCollide = false
	extra.CanTouch = false
	extra.CanQuery = false
	return extra
end

-- Text printed on one face of a part. Returns the TextLabel.
function Build.surfaceText(part, face, text, pixelsPerStud, textColor, font)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = pixelsPerStud or 30
	gui.LightInfluence = 0
	gui.Parent = part
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Text = text
	label.TextColor3 = textColor or Color3.new(1, 1, 1)
	label.Font = font or Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextWrapped = true
	label.Parent = gui
	return label
end

-- Big floating label (size measured in studs) so targets stay readable from the launcher.
function Build.floatingLabel(parent, name, position, sizeStuds, text, textColor)
	local anchor = Build.part(
		parent,
		name,
		Vector3.new(1, 1, 1),
		CFrame.new(position),
		Build.Colors.White,
		Enum.Material.SmoothPlastic,
		Build.decor({ Transparency = 1 })
	)
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.new(sizeStuds.X, 0, sizeStuds.Y, 0)
	bb.AlwaysOnTop = true
	bb.LightInfluence = 0
	bb.MaxDistance = 2000
	bb.Parent = anchor
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Text = text
	label.TextColor3 = textColor or Build.Colors.White
	label.TextStrokeTransparency = 0
	label.TextStrokeColor3 = Build.Colors.Black
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.Parent = bb
	return anchor, label
end

-- Limited debris: silently skipped once the lane's debris budget is full.
function Build.debrisPiece(lane, position, color, velocity)
	local folder = lane.debris
	if not folder or #folder:GetChildren() >= Config.Limits.maxDebris then
		return nil
	end
	local p = Instance.new("Part")
	p.Name = "DebrisPiece"
	p.Size = Vector3.new(1.6, 0.5, 0.9)
	p.CFrame = CFrame.new(position) * CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6)
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.CollisionGroup = "Debris"
	p.CanQuery = false
	p.CustomPhysicalProperties = PhysicalProperties.new(0.4, 0.5, 0.3, 1, 1)
	p.Parent = folder
	p.AssemblyLinearVelocity = velocity
	p.AssemblyAngularVelocity = Vector3.new(math.random() * 20 - 10, math.random() * 20 - 10, math.random() * 20 - 10)
	Debris:AddItem(p, Config.Limits.debrisLifetime)
	return p
end

-- Expanding smoke puff (cosmetic, non-colliding)
function Build.puff(lane, position, color, startSize, endSize)
	local folder = lane.debris
	if not folder or #folder:GetChildren() >= Config.Limits.maxDebris + 8 then
		return
	end
	local p = Build.ball(
		folder,
		"Puff",
		startSize,
		CFrame.new(position),
		color or Build.Colors.White,
		Enum.Material.SmoothPlastic,
		Build.decor({ Transparency = 0.2, CollisionGroup = "Debris" })
	)
	TweenService:Create(p, TweenInfo.new(0.45), {
		Size = Vector3.new(endSize, endSize, endSize),
		Transparency = 1,
	}):Play()
	Debris:AddItem(p, 0.6)
end

return Build
