--!nocheck
-- Effects.lua (ModuleScript, client) - trajectory preview beads + comic popups / stars (all local, bounded).

local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("CrashLab"):WaitForChild("Config"))

local Effects = {}

local BEAD_COUNT = 70
local folder = nil
local beads = {}
local marker = nil
local activeFx = 0

local function localPart(name, size, color, shape)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Color = color
	p.Shape = shape or Enum.PartType.Ball
	p.Transparency = 1
	p.Parent = folder
	return p
end

function Effects.init()
	if folder then
		return
	end
	folder = Instance.new("Folder")
	folder.Name = "CrashLabLocalFX"
	folder.Parent = workspace
	for i = 1, BEAD_COUNT do
		beads[i] = localPart("Bead", Vector3.new(0.9, 0.9, 0.9), Color3.fromRGB(255, 220, 40))
	end
	marker = localPart("LandingMarker", Vector3.new(0.3, 7, 7), Color3.fromRGB(255, 70, 50), Enum.PartType.Cylinder)
end

function Effects.hidePreview()
	for _, b in ipairs(beads) do
		b.Transparency = 1
	end
	if marker then
		marker.Transparency = 1
	end
end

-- points: world positions of the ballistic arc (from LaunchMath.trajectory), landed: did it reach the ground
function Effects.showPreview(points, landed)
	local n = #points
	local shown = math.min(n, BEAD_COUNT)
	for i = 1, BEAD_COUNT do
		local b = beads[i]
		if i <= shown then
			b.CFrame = CFrame.new(points[i])
			b.Transparency = (i % 2 == 0) and 0.35 or 0.1
		else
			b.Transparency = 1
		end
	end
	if landed and n > 0 then
		local last = points[n]
		marker.CFrame = CFrame.new(last.X, last.Y + 0.15, last.Z) * CFrame.Angles(0, 0, math.pi / 2)
		marker.Transparency = 0.25
	else
		marker.Transparency = 1
	end
end

local function fxAnchor(position)
	local p = Instance.new("Part")
	p.Name = "FX"
	p.Size = Vector3.new(0.5, 0.5, 0.5)
	p.Transparency = 1
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CFrame = CFrame.new(position)
	p.Parent = folder
	return p
end

-- Floating text such as "+50" or "Safety Third!"
function Effects.popup(position, text, color, size)
	if activeFx >= Config.Limits.maxClientFx then
		return
	end
	activeFx = activeFx + 1
	local anchor = fxAnchor(position)
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(size or 220, 60)
	gui.StudsOffset = Vector3.new(0, 3, 0)
	gui.AlwaysOnTop = true
	gui.Parent = anchor
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextColor3 = color or Color3.fromRGB(255, 220, 40)
	label.TextStrokeTransparency = 0
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.Parent = gui
	TweenService:Create(gui, TweenInfo.new(1.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { StudsOffset = Vector3.new(0, 11, 0) }):Play()
	TweenService:Create(label, TweenInfo.new(0.5, Enum.EasingStyle.Linear, Enum.EasingDirection.In, 0, false, 0.8), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	Debris:AddItem(anchor, 1.5)
	task.delay(1.5, function()
		activeFx = math.max(0, activeFx - 1)
	end)
end

-- A burst of comic stars flying outward
function Effects.stars(position)
	if activeFx >= Config.Limits.maxClientFx then
		return
	end
	activeFx = activeFx + 1
	local anchor = fxAnchor(position)
	local count = 6
	for i = 1, count do
		local gui = Instance.new("BillboardGui")
		gui.Size = UDim2.fromOffset(46, 46)
		gui.AlwaysOnTop = true
		gui.StudsOffset = Vector3.new(0, 1, 0)
		gui.Parent = anchor
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.Text = (i % 2 == 0) and "★" or "✦"
		label.TextColor3 = (i % 2 == 0) and Color3.fromRGB(255, 220, 40) or Color3.fromRGB(255, 255, 255)
		label.TextStrokeTransparency = 0
		label.Font = Enum.Font.GothamBlack
		label.TextScaled = true
		label.Parent = gui
		local angle = (i / count) * math.pi * 2
		local target = Vector3.new(math.cos(angle) * 7, 3 + math.sin(angle * 2) * 3 + 4, math.sin(angle) * 7)
		TweenService:Create(gui, TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { StudsOffset = target }):Play()
		TweenService:Create(label, TweenInfo.new(0.4, Enum.EasingStyle.Linear, Enum.EasingDirection.In, 0, false, 0.4), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	end
	Debris:AddItem(anchor, 1.0)
	task.delay(1.0, function()
		activeFx = math.max(0, activeFx - 1)
	end)
end

return Effects
