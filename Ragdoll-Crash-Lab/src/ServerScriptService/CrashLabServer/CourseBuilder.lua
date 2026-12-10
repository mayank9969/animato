--!nocheck
-- CourseBuilder.lua (ModuleScript)
-- Builds one private Egg Retrieval expedition lane from primitive parts (no paid assets):
--   buildStatic(lane) : hub, cannon, dispenser, nests, guardians, safe gate, treadmill, hatchery
--   buildProps(lane)  : intentionally empty; there are no breakable crash targets in this mode.
-- Distances are studs forward of the cannon; lane-local forward is -Z.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CrashLab = ReplicatedStorage:WaitForChild("CrashLab")
local Config = require(CrashLab:WaitForChild("Config"))
local LaunchMath = require(CrashLab:WaitForChild("LaunchMath"))
local Build = require(script.Parent.Build)

local C = Build.Colors
local CourseBuilder = {}

local function at(lane, x, y, d)
	return lane.cf * CFrame.new(x, y, -d)
end

---------------------------------------------------------------------
-- Launcher and vending machine
---------------------------------------------------------------------
local function buildLauncher(root, lane)
	local L = Config.Launcher
	local launcher = Instance.new("Model")
	launcher.Name = "Launcher"
	launcher.Parent = root
	local solid = { CollisionGroup = "Launcher" }

	-- static base
	Build.part(launcher, "Plinth", Vector3.new(16, 2, 16), at(lane, 0, 1, 0), C.Blue, Enum.Material.Metal, solid)
	Build.part(launcher, "PlinthTrim", Vector3.new(16.4, 0.4, 16.4), at(lane, 0, 1.9, 0), C.Yellow, Enum.Material.Metal, solid)
	Build.upright(launcher, "TurretRing", 1.4, 10, at(lane, 0, 2.7, 0), C.DarkBlue, Enum.Material.Metal, solid)
	for _, side in ipairs({ -1, 1 }) do
		Build.part(launcher, "Yoke", Vector3.new(1.4, 6, 4), at(lane, side * 3.8, 5.4, 0), C.Blue, Enum.Material.Metal, solid)
		Build.part(launcher, "YokeCap", Vector3.new(1.6, 1, 4.4), at(lane, side * 3.8, 8.4, 0), C.Yellow, Enum.Material.Metal, solid)
	end
	-- air tank, gauge and hose (pneumatic look)
	Build.alongZ(launcher, "AirTank", 9, 4.2, at(lane, 0, 4.6, -5.5), C.Teal, Enum.Material.Metal, solid)
	for i = 0, 2 do
		Build.alongZ(launcher, "TankBand", 0.7, 4.5, at(lane, 0, 4.6, -2.5 - i * 2.8), C.Yellow, Enum.Material.Metal, solid)
	end
	Build.alongZ(launcher, "Gauge", 0.5, 2, at(lane, 0, 7.1, -8.3), C.White, Enum.Material.SmoothPlastic, solid)
	Build.alongZ(launcher, "GaugeRim", 0.3, 2.3, at(lane, 0, 7.1, -8.5), C.Red, Enum.Material.SmoothPlastic, solid)
	Build.part(launcher, "Hose", Vector3.new(0.9, 0.9, 5), at(lane, 2.6, 5.2, -2.5), C.Red, Enum.Material.SmoothPlastic, Build.decor())

	-- Operator deck boundary. The concrete floor already runs from the back wall to the end wall and
	-- is walkable, so exploring needed no new ground -- what it needed was a limit. A waist-high line
	-- of railing posts across the floor a few studs downrange of the muzzle gives the player something
	-- to see and stop at, and a matching invisible wall (taller than a jump, non-colliding for Buster
	-- and debris) makes it hold even if they try to vault it.
	local deck = Instance.new("Model")
	deck.Name = "ControlDeck"
	deck.Parent = root
	lane.deck = deck
	local course = Config.Course
	local railD = 13 -- the barrel tip is at d = 10, so this is clear of the launch itself
	local railHalf = course.halfWidth - 1
	local launcherHalf = 10 -- the launcher's own yoke is 16 wide; leave its slot visually clear
	local postH = 2.8
	-- Visible rails only on the two side spans. Nothing crosses the centre, so the elevated aiming
	-- camera keeps an unobstructed view of the barrel, the loaded Buster and the first crates.
	for _, span in ipairs({ { -railHalf, -launcherHalf }, { launcherHalf, railHalf } }) do
		local x0, x1 = span[1], span[2]
		for x = x0, x1, 9 do
			Build.part(deck, "RailPost", Vector3.new(0.7, postH, 0.7), at(lane, x, postH / 2, railD), C.Yellow, Enum.Material.Metal, Build.decor())
		end
		local w = x1 - x0 + 1
		Build.part(deck, "RailBar", Vector3.new(w, 0.5, 0.5), at(lane, (x0 + x1) / 2, postH, railD), C.Yellow, Enum.Material.Metal, Build.decor())
		Build.part(deck, "RailBarLow", Vector3.new(w, 0.35, 0.35), at(lane, (x0 + x1) / 2, postH * 0.55, railD), C.Blue, Enum.Material.Metal, Build.decor())
	end
	-- Invisible enforcement across the full width. It lives in the Launcher collision group, so
	-- Buster and debris pass through it untouched; only characters collide. Taller than a jump.
	-- Pet Dispenser vending machine beside the starter launch area, outside the crash lane
	local dispenser = Instance.new("Model")
	dispenser.Name = "PetDispenser"
	local dispCF = at(lane, -18, 4.5, course.startD + 4)
	local body = Build.part(dispenser, "Body", Vector3.new(5, 9, 4), dispCF, Color3.fromRGB(42, 118, 224), Enum.Material.SmoothPlastic, { CanCollide = true })
	Build.part(dispenser, "Trim", Vector3.new(5.3, 1.0, 4.3), dispCF * CFrame.new(0, 4.6, 0), Color3.fromRGB(250, 200, 40), Enum.Material.SmoothPlastic, { CanCollide = false })
	Build.part(dispenser, "Window", Vector3.new(3.8, 3.6, 0.3), dispCF * CFrame.new(0, 1.2, -2.0), Color3.fromRGB(190, 235, 255), Enum.Material.Glass, { CanCollide = false, Transparency = 0.25 })
	local signPart = Build.part(dispenser, "Sign", Vector3.new(5.2, 1.4, 0.4), dispCF * CFrame.new(0, 5.8, 0), Color3.fromRGB(28, 34, 48), Enum.Material.SmoothPlastic, { CanCollide = false })
	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Front
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 32
	sg.Parent = signPart
	local sl = Instance.new("TextLabel")
	sl.Size = UDim2.fromScale(1, 1)
	sl.BackgroundTransparency = 1
	sl.Text = "PET DISPENSER"
	sl.TextColor3 = Color3.fromRGB(250, 210, 50)
	sl.Font = Enum.Font.GothamBlack
	sl.TextScaled = true
	sl.Parent = sg
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "DispenserPrompt"
	prompt.ActionText = "Open"
	prompt.ObjectText = "Pet Dispenser"
	prompt.KeyboardKeyCode = Enum.KeyCode.G
	prompt.MaxActivationDistance = 14
	prompt.Parent = body
	dispenser.PrimaryPart = body
	dispenser.Parent = root

	local barrier = Build.part(deck, "LaneBarrier", Vector3.new(railHalf * 2 + 4, 24, 1), at(lane, 0, 12, railD + 0.6), C.White, Enum.Material.SmoothPlastic, { Transparency = 1, CanCollide = true, CollisionGroup = "Launcher" })
	barrier.CastShadow = false

	-- the interaction zone: a non-colliding trigger volume covering the operator side of the deck.
	-- The client only uses it to decide whether to show the "Use Launcher" prompt; touching it
	-- awards nothing and changes nothing.
	local zoneD0, zoneD1 = course.startD + 2, railD - 2
	local zone = Instance.new("Part")
	zone.Name = "LauncherZone"
	zone.Anchored = true
	zone.CanCollide = false
	zone.CanQuery = false
	zone.CanTouch = true
	zone.Transparency = 1
	zone.Size = Vector3.new(railHalf * 2, 14, zoneD1 - zoneD0)
	zone.CFrame = at(lane, 0, 7, (zoneD0 + zoneD1) / 2)
	zone.Parent = deck
	lane.zone = zone

	lane.launcherUpgrades = Instance.new("Folder")
	lane.launcherUpgrades.Name = "LauncherUpgrades"
	lane.launcherUpgrades.Parent = launcher

	-- the moving barrel (a separate model, aimed with PivotTo)
	local barrel = Instance.new("Model")
	barrel.Name = "Barrel"
	barrel.Parent = launcher
	local pivotCF = at(lane, 0, L.pivotHeight, 0)
	local pivot = Build.ball(barrel, "Pivot", 3.4, pivotCF, C.Yellow, Enum.Material.Metal, solid)
	Build.alongZ(barrel, "Breech", 2.2, 7.2, pivotCF * CFrame.new(0, 0, 0.6), C.DarkBlue, Enum.Material.Metal, solid)
	Build.alongZ(barrel, "Tube", L.barrelLength, L.barrelDiameter, pivotCF * CFrame.new(0, 0, -L.barrelLength / 2), C.Blue, Enum.Material.Metal, solid)
	Build.alongZ(barrel, "StripeA", 0.6, L.barrelDiameter + 0.3, pivotCF * CFrame.new(0, 0, -3), C.Yellow, Enum.Material.Metal, solid)
	Build.alongZ(barrel, "StripeB", 0.6, L.barrelDiameter + 0.3, pivotCF * CFrame.new(0, 0, -7), C.Yellow, Enum.Material.Metal, solid)
	Build.alongZ(barrel, "MuzzleRing", 1, L.barrelDiameter + 1, pivotCF * CFrame.new(0, 0, -L.barrelLength + 0.5), C.Yellow, Enum.Material.Metal, solid)
	Build.alongZ(barrel, "MuzzleHole", 0.2, L.barrelDiameter - 1.4, pivotCF * CFrame.new(0, 0, -L.barrelLength - 0.1), C.Black, Enum.Material.SmoothPlastic, solid)
	barrel.PrimaryPart = pivot
	lane.barrel = barrel
end

function CourseBuilder.aimLauncher(lane, yaw, pitch)
	if lane.barrel and lane.barrel.Parent then
		lane.barrel:PivotTo(LaunchMath.pivotCFrame(lane.cf, yaw, pitch))
	end
end

-- Cannon Power visibly adds orange coil segments; Luck affects the preview band in the aim UI.
function CourseBuilder.updateLauncherVisuals(lane, tiers)
	if not lane.barrel or not lane.barrel.Parent then
		return
	end
	for _, child in ipairs(lane.barrel:GetChildren()) do
		if string.sub(child.Name, 1, 4) == "Upg_" then
			child:Destroy()
		end
	end
	lane.launcherUpgrades:ClearAllChildren()

	local pivotCF = lane.barrel.PrimaryPart.CFrame
	for i = 1, (tiers.power or 0) * 3 do
		Build.alongZ(
			lane.barrel,
			"Upg_Coil" .. i,
			0.55,
			6.9,
			pivotCF * CFrame.new(0, 0, -1.2 - i * 0.85),
			C.Orange,
			Enum.Material.Metal,
			{ CollisionGroup = "Launcher" }
		)
	end

end

---------------------------------------------------------------------
-- Boards (text updated from player state)
---------------------------------------------------------------------
function CourseBuilder.updateBoards(_lane, _snap)
	-- No crash score boards exist in the redesigned hub.
end

---------------------------------------------------------------------
-- Static course
---------------------------------------------------------------------
function CourseBuilder.buildStatic(lane)
	-- Egg retrieval world: a compact, private expedition lane with visible destinations.
	local root = Instance.new("Folder")
	root.Name = "Static"
	root.Parent = lane.folder
	lane.static = root
	lane.nests = {}
	lane.expedition = { carried = {}, state = "Hub" }

	local function worldPart(parent, name, size, cf, color, material, collide)
		return Build.part(parent, name, size, cf, color, material or Enum.Material.SmoothPlastic, {
			CanCollide = collide ~= false,
			Anchored = true,
		})
	end
	local floorColor = Color3.fromRGB(90, 145, 112)
	worldPart(root, "HubGround", Vector3.new(100, 2, 76), at(lane, 0, -1, 0), Color3.fromRGB(105, 155, 118), Enum.Material.Grass)
	worldPart(root, "Trail", Vector3.new(26, 0.25, 245), at(lane, 0, 0.1, 126), Color3.fromRGB(190, 166, 115), Enum.Material.Ground)
	worldPart(root, "StarterClearing", Vector3.new(84, 0.3, 60), at(lane, 0, 0.15, 96), Color3.fromRGB(115, 166, 126), Enum.Material.Grass)
	worldPart(root, "FarClearing", Vector3.new(56, 0.3, 48), at(lane, 12, 0.15, 176), Color3.fromRGB(86, 137, 151), Enum.Material.Grass)
	-- Low trail-edge stones keep the path readable without trapping a near miss.
	for _, d in ipairs({ 40, 70, 110, 145, 190, 210 }) do
		for _, x in ipairs({ -17, 17 }) do
			worldPart(root, "TrailStone", Vector3.new(2, 1.2, 5), at(lane, x, 0.55, d), Color3.fromRGB(110, 112, 102), Enum.Material.Slate, false)
		end
	end
	-- Continuous green, non-colliding beacons make the starter escape route obvious from Mossy
	-- Nest to the return gate. The trail and hub floor meet beneath them, so there are no jumps.
	for d = 80, -25, -15 do
		for _, x in ipairs({ -6, 6 }) do
			local beacon = worldPart(root, "ReturnPathBeacon", Vector3.new(0.8, 2.4, 0.8), at(lane, x, 1.2, d), Color3.fromRGB(72, 255, 156), Enum.Material.Neon, false)
			beacon.CastShadow = false
		end
	end

	buildLauncher(root, lane)
	local L = Config.Launcher
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "HubSpawn"
	spawn.Size = Vector3.new(10, 1, 10)
	spawn.CFrame = at(lane, L.spawnX, 0.5, L.spawnD)
	spawn.Anchored, spawn.Neutral, spawn.Duration = true, true, 0
	spawn.Color, spawn.Material = Color3.fromRGB(252, 210, 70), Enum.Material.Metal
	spawn.Parent = root
	lane.spawnPart = spawn
	lane.spawnCF = spawn.CFrame * CFrame.new(0, 3.5, 0)

	local function addPrompt(part, action, object, hold)
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = action
		prompt.ObjectText = object
		prompt.KeyboardKeyCode = Enum.KeyCode.E
		prompt.HoldDuration = hold or 0
		prompt.MaxActivationDistance = 11
		prompt.RequiresLineOfSight = false
		prompt.Parent = part
		return prompt
	end
	-- Starter and distant nests, with large readable landmarks, visible eggs, and individual guardians.
	for _, id in ipairs(Config.Nests.order) do
		local spec = Config.Nests.items[id]
		local nest = Instance.new("Model")
		nest.Name = "Nest_" .. id
		nest:SetAttribute("NestId", id)
		nest.Parent = root
		local center = at(lane, spec.x, 0, spec.d)
		if id == "farther" then
			-- Two readable exits: the direct narrow crossing is quickest and exposes the carrier to
			-- the guardian; the outer loop takes longer but gives room to dodge and recover.
			local risky = worldPart(root, "RiskyExitPath", Vector3.new(5, 0.35, 42), at(lane, 9, 0.35, 155) * CFrame.Angles(0, math.rad(31), 0), Color3.fromRGB(221, 111, 68), Enum.Material.WoodPlanks, false)
			local safeA = worldPart(root, "SafeExitOuter", Vector3.new(8, 0.35, 24), at(lane, 25, 0.35, 165), Color3.fromRGB(94, 190, 146), Enum.Material.WoodPlanks, false)
			local safeB = worldPart(root, "SafeExitReturn", Vector3.new(8, 0.35, 44), at(lane, 15, 0.35, 140) * CFrame.Angles(0, math.rad(-25), 0), Color3.fromRGB(94, 190, 146), Enum.Material.WoodPlanks, false)
			for _, item in ipairs({ risky, safeA, safeB }) do item.CanCollide = true end
			local riskySign = worldPart(root, "RiskyRouteSign", Vector3.new(8, 3, 0.4), at(lane, 3, 2, 134), Color3.fromRGB(117, 52, 35), Enum.Material.SmoothPlastic, false)
			Build.surfaceText(riskySign, Enum.NormalId.Front, "SHORT / RISKY", 18, Color3.fromRGB(255, 224, 160), Enum.Font.GothamBold)
			local safeSign = worldPart(root, "SafeRouteSign", Vector3.new(8, 3, 0.4), at(lane, 25, 2, 140), Color3.fromRGB(35, 110, 76), Enum.Material.SmoothPlastic, false)
			Build.surfaceText(safeSign, Enum.NormalId.Front, "LONG / SAFER", 18, Color3.fromRGB(220, 255, 220), Enum.Font.GothamBold)
		end
		local platform = worldPart(nest, "NestRing", Vector3.new(spec.radius * 2, 0.5, spec.radius * 2), center * CFrame.new(0, 0.35, 0), id == "starter" and Color3.fromRGB(78, 174, 102) or Color3.fromRGB(76, 155, 200), Enum.Material.Slate)
		platform.Shape = Enum.PartType.Cylinder
		platform.CFrame = platform.CFrame * CFrame.Angles(0, 0, math.rad(90))
		local egg = worldPart(nest, "Egg", Vector3.new(4, 5, 4), center * CFrame.new(0, 3, 0), id == "starter" and Color3.fromRGB(105, 222, 134) or Color3.fromRGB(116, 220, 245), Enum.Material.Neon, false)
		egg.Shape = Enum.PartType.Ball
		egg:SetAttribute("NestId", id)
		local prompt = addPrompt(egg, "Take Egg", spec.eggName, 0.3)
		local guardian = Instance.new("Model")
		guardian.Name = "Guardian_" .. id
		guardian:SetAttribute("NestId", id)
		guardian.Parent = root
		-- The starter guardian begins behind the egg, away from the direct gate route. Its alert
		-- gives the carrier time to turn toward the marked route before the chase starts.
		local body = worldPart(guardian, "Body", Vector3.new(5, 6, 4), center * CFrame.new(0, 3, -9), Color3.fromRGB(145, 92, 62), Enum.Material.Wood, false)
		body.Shape = Enum.PartType.Ball
		guardian.PrimaryPart = body
		worldPart(guardian, "Eyes", Vector3.new(3, 0.7, 0.5), body.CFrame * CFrame.new(0, 0.7, -2.0), Color3.fromRGB(255, 218, 70), Enum.Material.Neon, false)
		local alertGui = Instance.new("BillboardGui")
		alertGui.Name = "GuardianAlert"
		alertGui.Size = UDim2.fromOffset(210, 54)
		alertGui.StudsOffset = Vector3.new(0, 5.5, 0)
		alertGui.AlwaysOnTop = true
		alertGui.MaxDistance = 140
		alertGui.Enabled = false
		alertGui.Parent = body
		local alertText = Instance.new("TextLabel")
		alertText.Name = "AlertText"
		alertText.Size = UDim2.fromScale(1, 1)
		alertText.BackgroundColor3 = Color3.fromRGB(118, 34, 24)
		alertText.BackgroundTransparency = 0.12
		alertText.Text = "GUARDIAN ALERTED!\nRUN TO GREEN LIGHTS"
		alertText.TextColor3 = Color3.fromRGB(255, 245, 210)
		alertText.TextStrokeTransparency = 0.35
		alertText.TextScaled = true
		alertText.TextWrapped = true
		alertText.Font = Enum.Font.GothamBlack
		alertText.Parent = alertGui
		local sign = worldPart(nest, "NestSign", Vector3.new(12, 3, 0.5), center * CFrame.new(0, 5, spec.radius - 2), Color3.fromRGB(25, 46, 69), Enum.Material.SmoothPlastic, false)
		Build.surfaceText(sign, Enum.NormalId.Front, string.format("%s\n%s  |  %d coins/min", spec.name, spec.eggName, spec.coinRate * 60), 22, Color3.new(1,1,1), Enum.Font.GothamBold)
		lane.nests[id] = { model = nest, egg = egg, prompt = prompt, guardian = guardian, alert = alertGui, spec = spec, available = true }
	end

	-- Safe return gate, treadmill, and one personal incubator plot are part of this private lane.
	local gate = worldPart(root, "SafeReturnGate", Vector3.new(14, 9, 2), at(lane, 0, 4.5, -30), Color3.fromRGB(66, 220, 155), Enum.Material.Neon, false)
	gate:SetAttribute("ExpeditionAction", "return")
	local gateSign = worldPart(root, "SafeReturnSign", Vector3.new(14, 2.4, 0.5), at(lane, 0, 10.2, -30), Color3.fromRGB(17, 67, 54), Enum.Material.SmoothPlastic, false)
	Build.surfaceText(gateSign, Enum.NormalId.Front, "SAFE RETURN GATE\nFOLLOW GREEN LIGHTS", 28, Color3.fromRGB(225, 255, 235), Enum.Font.GothamBlack)
	addPrompt(gate, "Bank Eggs", "SAFE RETURN GATE", 0)
	local treadmill = worldPart(root, "Treadmill", Vector3.new(12, 1, 7), at(lane, 26, 0.5, -4), Color3.fromRGB(46, 62, 80), Enum.Material.Metal)
	Build.surfaceText(treadmill, Enum.NormalId.Top, "TREADMILL | TRAIN RUN SPEED", 18, Color3.fromRGB(255, 255, 255), Enum.Font.GothamBold)
	treadmill:SetAttribute("ExpeditionAction", "train")
	addPrompt(treadmill, "Train", "TREADMILL (+0.5 SPEED)", 1)
	local plot = worldPart(root, "HatcheryPlot", Vector3.new(22, 0.5, 16), at(lane, -30, 0.25, -4), Color3.fromRGB(142, 111, 76), Enum.Material.WoodPlanks)
	Build.surfaceText(plot, Enum.NormalId.Top, "PERSONAL HATCHERY | BANK EGG -> INCUBATE -> COLLECT", 16, Color3.fromRGB(255, 245, 208), Enum.Font.GothamBold)
	plot:SetAttribute("ExpeditionAction", "hatchery")
	local incubator = worldPart(root, "Incubator", Vector3.new(6, 5, 6), at(lane, -30, 2.75, -4), Color3.fromRGB(90, 196, 218), Enum.Material.Glass, false)
	incubator:SetAttribute("ExpeditionAction", "hatchery")
	local hatchGui = Instance.new("BillboardGui")
	hatchGui.Name = "HatcheryDisplay"
	hatchGui.Size = UDim2.fromOffset(220, 54)
	hatchGui.StudsOffset = Vector3.new(0, 4, 0)
	hatchGui.AlwaysOnTop = false
	hatchGui.Parent = incubator
	local hatchText = Instance.new("TextLabel")
	hatchText.Name = "Status"
	hatchText.Size = UDim2.fromScale(1, 1)
	hatchText.BackgroundColor3 = Color3.fromRGB(22, 38, 56)
	hatchText.BackgroundTransparency = 0.15
	hatchText.TextColor3 = Color3.fromRGB(230, 250, 255)
	hatchText.TextScaled = true
	hatchText.Font = Enum.Font.GothamBold
	hatchText.Text = "INCUBATOR EMPTY"
	hatchText.Parent = hatchGui
	addPrompt(incubator, "Start / Collect", "PERSONAL INCUBATOR", 0.2)
	local coinCollector = worldPart(root, "CoinCollector", Vector3.new(5, 3, 5), at(lane, -39, 1.5, -4), Color3.fromRGB(255, 205, 45), Enum.Material.Metal, false)
	coinCollector:SetAttribute("ExpeditionAction", "collect")
	addPrompt(coinCollector, "Collect Coins", "HATCHERY INCOME", 0)

	lane.boards = nil -- old score boards are not built in the redesign.
end

function CourseBuilder.buildProps(lane)
	lane.props = {}
end

function CourseBuilder.clearProps(lane)
	if lane.propsFolder then lane.propsFolder:ClearAllChildren() end
	lane.props = {}
end

function CourseBuilder.releaseProps(_lane)
	-- The redesign has no breakable props; flights only land at egg nests.
end

return CourseBuilder
