--!nocheck
-- Effects.lua (ModuleScript, client) - trajectory preview beads + comic popups / stars (all local, bounded).

local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("CrashLab"):WaitForChild("Config"))

local Effects = {}

local VFX = Config.Course.vfx or {
	popupLifetime = 0.7,
	maxPopups = 6,
	dustBurstParts = 8,
	reducedMotionParticles = 3,
}

local BEAD_COUNT = 70 -- pool size; only a subset is shown per frame
-- declared here because Effects.init() (below) builds the pool and calls fxAnchor()
local popupPool = {}
local popupBusy = {}
local fxAnchor

local folder = nil
local beads = {}
local marker = nil -- Predicted landing point: deliberately a DIFFERENT shape from the beads
local markerLabel = nil -- BillboardGui "PREDICTED LANDING"
local markerRing = nil -- flat ring on the ground under the marker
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
	-- Prediction marker: a tall translucent column plus a ground ring. Both are visually distinct
	-- from the small round beads, so the landing point cannot be mistaken for another trajectory
	-- step (brief §6). Colour is red-orange; the beads are yellow.
	marker = localPart("PredictedLanding", Vector3.new(0.6, 9, 9), Color3.fromRGB(255, 70, 50), Enum.PartType.Cylinder)
	marker.Material = Enum.Material.SmoothPlastic
	marker.Transparency = 1
	markerRing = localPart("PredictedLandingRing", Vector3.new(0.35, 11, 11), Color3.fromRGB(255, 70, 50), Enum.PartType.Cylinder)
	markerRing.Material = Enum.Material.ForceField
	markerRing.Transparency = 1

	local landingGui = Instance.new("BillboardGui")
	landingGui.Name = "PredictedLandingTag"
	landingGui.Size = UDim2.fromOffset(200, 62) -- tall enough for the two-line prediction label
	landingGui.StudsOffset = Vector3.new(0, 7, 0)
	landingGui.AlwaysOnTop = false
	landingGui.LightInfluence = 0
	landingGui.MaxDistance = 340
	landingGui.Enabled = false
	landingGui.Parent = marker
	local landingText = Instance.new("TextLabel")
	landingText.Size = UDim2.fromScale(1, 1)
	landingText.BackgroundTransparency = 1
	-- The brief asks that this be unmistakably a prediction, not a promise: collisions and
	-- bouncing move the real landing. Two lines so it still reads at chase-camera distance.
	landingText.Text = "PREDICTED LANDING\n(no obstacles hit)"
	landingText.TextColor3 = Color3.fromRGB(255, 120, 90)
	landingText.TextStrokeColor3 = Color3.new(0, 0, 0)
	landingText.TextStrokeTransparency = 0.15
	landingText.Font = Enum.Font.GothamBlack
	-- TextScaled alone does NOT wrap: the two-line label would be laid out on one line and scaled
	-- down until it was unreadable. Wrapping + a little more height keeps both lines legible.
	landingText.TextScaled = true
	landingText.TextWrapped = true
	landingText.Parent = landingGui
	markerLabel = landingGui

	-- pre-build the small popup pool (no per-hit instance churn during flight)
	for i = 1, VFX.maxPopups do
		local anchor = fxAnchor(Vector3.new(0, -500, 0))
		local gui = Instance.new("BillboardGui")
		gui.Name = "ImpactTag"
		-- Sized for readability from the chase camera (18-22 studs back, 9 up). A 150x42 tag at
		-- that distance was legible only up close, so the tag and its outline are larger.
		gui.Size = UDim2.fromOffset(210, 58)
		gui.StudsOffset = Vector3.new(0, 2.2, 0)
		gui.AlwaysOnTop = false
		gui.LightInfluence = 0
		gui.MaxDistance = 320
		gui.Enabled = false
		gui.Parent = anchor
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.Text = ""
		label.TextColor3 = Color3.fromRGB(255, 220, 40)
		label.TextStrokeColor3 = Color3.new(0, 0, 0)
		label.TextStrokeTransparency = 0
		label.Font = Enum.Font.GothamBlack
		label.TextScaled = true
		local padding = Instance.new("UIPadding")
		padding.PaddingLeft = UDim.new(0, 6)
		padding.PaddingRight = UDim.new(0, 6)
		padding.Parent = label
		label.Parent = gui
		popupPool[i] = { anchor = anchor, gui = gui, label = label }
	end
end

function Effects.hidePreview()
	for _, b in ipairs(beads) do
		b.Transparency = 1
	end
	if marker then
		marker.Transparency = 1
	end
	if markerRing then
		markerRing.Transparency = 1
	end
	if markerLabel then
		markerLabel.Enabled = false
	end
end

-- points: world positions of the ballistic arc (from LaunchMath.trajectory), landed: did it reach the ground
function Effects.showPreview(points, landed)
	local n = #points
	local shown = math.min(n, BEAD_COUNT)
	for i = 1, BEAD_COUNT do
		local b = beads[i]
		if i <= shown then
			-- Restrained arc: small, semi-transparent, and every 3rd bead is skipped so the
			-- preview reads as a dotted guide rather than a solid tube (brief §6).
			b.CFrame = CFrame.new(points[i])
			if i % 3 == 0 then
				b.Transparency = 1
			else
				b.Transparency = (i % 2 == 0) and 0.55 or 0.35
			end
		else
			b.Transparency = 1
		end
	end
	if landed and n > 0 then
		local last = points[n]
		-- The column stands ON the ground at the prediction; the ring lies flat around it.
		marker.CFrame = CFrame.new(last.X, last.Y + 4.5, last.Z) * CFrame.Angles(0, 0, math.pi / 2)
		marker.Transparency = 0.55
		if markerRing then
			markerRing.CFrame = CFrame.new(last.X, last.Y + 0.2, last.Z) * CFrame.Angles(0, 0, math.pi / 2)
			markerRing.Transparency = 0.35
		end
		if markerLabel then
			markerLabel.Enabled = true
		end
	else
		-- A shot that never reaches the ground has no landing point: show no marker rather than
		-- a marker parked somewhere misleading.
		marker.Transparency = 1
		if markerRing then
			markerRing.Transparency = 1
		end
		if markerLabel then
			markerLabel.Enabled = false
		end
	end
end

fxAnchor = function(position)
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

-- Impact text such as "+50 CRATE". Local only, pooled, capped, short-lived, and never
-- AlwaysOnTop over the whole viewport: it is a small world-space tag at the hit prop.
local function acquirePopup()
	local now = os.clock()
	for i = 1, VFX.maxPopups do
		local p = popupPool[i]
		if p and (popupBusy[i] or 0) <= now then
			popupBusy[i] = now + VFX.popupLifetime
			return p, i
		end
	end
	return nil, nil
end

function Effects.popup(position, text, color)
	local entry, index = acquirePopup()
	if not entry then
		return -- cap reached: drop it rather than flood the screen
	end
	entry.anchor.CFrame = CFrame.new(position)
	local gui = entry.gui
	gui.StudsOffset = Vector3.new(0, 1.5, 0)
	gui.Enabled = true
	local label = entry.label
	label.Text = text
	label.TextColor3 = color or Color3.fromRGB(255, 220, 40)
	label.TextTransparency = 0
	label.TextStrokeTransparency = 0
	TweenService:Create(gui, TweenInfo.new(VFX.popupLifetime, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { StudsOffset = Vector3.new(0, 5.5, 0) }):Play()
	TweenService:Create(label, TweenInfo.new(VFX.popupLifetime * 0.6, Enum.EasingStyle.Linear, Enum.EasingDirection.In, 0, false, VFX.popupLifetime * 0.4), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	task.delay(VFX.popupLifetime, function()
		if popupPool[index] == entry then
			gui.Enabled = false
		end
	end)
end

-- Small dust burst on the first meaningful collision. Bounded, one-shot, never per-frame.
function Effects.dust(position)
	if Effects.reducedMotion and (Effects.dustCount or 0) >= 2 then
		return
	end
	Effects.dustCount = (Effects.dustCount or 0) + 1
	task.delay(0.2, function()
		Effects.dustCount = math.max(0, (Effects.dustCount or 1) - 1)
	end)
	local count = Effects.reducedMotion and VFX.reducedMotionParticles or VFX.dustBurstParts
	local anchor = fxAnchor(position)
	for i = 1, count do
		local part = Instance.new("Part")
		part.Name = "Dust"
		part.Size = Vector3.new(0.6, 0.6, 0.6)
		part.Shape = Enum.PartType.Ball
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.Material = Enum.Material.SmoothPlastic
		part.Color = Color3.fromRGB(190, 186, 178)
		part.Transparency = 0.35
		part.CFrame = anchor.CFrame * CFrame.new((math.random() - 0.5) * 2, math.random() * 1.2, (math.random() - 0.5) * 2)
		part.Parent = folder
		local target = part.CFrame * CFrame.new((math.random() - 0.5) * 5, math.random() * 2.5 + 1, (math.random() - 0.5) * 5)
		TweenService:Create(part, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			CFrame = target,
			Transparency = 1,
			Size = Vector3.new(1.4, 1.4, 1.4),
		}):Play()
		Debris:AddItem(part, 0.55)
	end
	Debris:AddItem(anchor, 0.6)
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
		-- ASCII only: Roblox default fonts render "★"/"✨" as missing-glyph squares on some clients.
		label.Text = (i % 2 == 0) and "*" or "+"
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

local contractRing = nil

function Effects.highlightContract(lane, contractId)
	if contractRing then
		contractRing:Destroy()
		contractRing = nil
	end
	if not lane or not contractId then
		return
	end
	local origin = lane:FindFirstChild("Static")
	local deck = origin and origin:FindFirstChild("ControlDeck")
	local zone = deck and deck:FindFirstChild("LauncherZone")
	local baseCF = (zone and zone.CFrame) or (lane:GetPivot())
	if not baseCF then
		return
	end
	local dist = contractId == "pinShot" and Config.Course.pins.frontD or 72
	local pos = baseCF:PointToWorldSpace(Vector3.new(0, 0.4, -dist))
	local ring = Instance.new("Part")
	ring.Name = "ContractTargetHighlight"
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanTouch = false
	ring.CanQuery = false
	ring.Material = Enum.Material.Neon
	ring.Shape = Enum.PartType.Cylinder
	ring.Size = Vector3.new(0.5, 22, 22)
	ring.Color = contractId == "pinShot" and Color3.fromRGB(110, 220, 255) or Color3.fromRGB(255, 195, 55)
	ring.Transparency = 0.45
	ring.CFrame = CFrame.new(pos) * CFrame.Angles(0, 0, math.pi / 2)
	ring.Parent = Workspace
	contractRing = ring
end

return Effects
