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
	local dispCF = at(lane, 34, 4.5, -6)
	local body = Build.part(dispenser, "Body", Vector3.new(5, 9, 4), dispCF, Color3.fromRGB(42, 118, 224), Enum.Material.SmoothPlastic, { CanCollide = true })
	Build.part(dispenser, "Trim", Vector3.new(5.3, 1.0, 4.3), dispCF * CFrame.new(0, 4.6, 0), Color3.fromRGB(250, 200, 40), Enum.Material.SmoothPlastic, { CanCollide = false })
	Build.part(dispenser, "Window", Vector3.new(3.8, 3.6, 0.3), dispCF * CFrame.new(0, 1.2, -2.0), Color3.fromRGB(190, 235, 255), Enum.Material.Glass, { CanCollide = false, Transparency = 0.25 })
	for index, tint in ipairs({ Color3.fromRGB(110, 243, 161), Color3.fromRGB(255, 209, 91), Color3.fromRGB(145, 197, 255) }) do
		local capsule = Build.ball(dispenser, "Capsule", 1, dispCF * CFrame.new(-1.1 + (index - 1) * 1.1, 1.2, -2.3), tint, Enum.Material.Neon, Build.decor())
		capsule.Size = Vector3.new(0.72, 1.15, 0.65)
	end
	Build.part(dispenser, "CanvasAwning", Vector3.new(8.5, 0.45, 6.8), dispCF * CFrame.new(0, 6.5, 0.8) * CFrame.Angles(math.rad(-8), 0, 0), Color3.fromRGB(194, 156, 105), Enum.Material.Fabric, Build.decor())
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
	-- A compact forest camp with a direct spawn-to-cannon sightline. The route remains private
	-- per lane because eggs/guardians are lane-owned; streaming stays disabled until the route has
	-- been validated under real Studio streaming and physics.
	local hub = worldPart(root, "HubGround", Vector3.new(132, 2, 142), at(lane, 0, -1, -2), Color3.fromRGB(82, 125, 84), Enum.Material.Grass)
	hub:SetAttribute("Region", "Hub")
	hub:SetAttribute("WorldBounds", "x=-66..66,d=-73..69")
	local starterGround = worldPart(root, "StarterClearing", Vector3.new(100, 1, 76), at(lane, 0, -0.5, 98), Color3.fromRGB(103, 148, 91), Enum.Material.Grass)
	starterGround:SetAttribute("Region", "Mossy Nest")
	starterGround:SetAttribute("PlayableLandingBounds", "x=-50..50,d=60..136")
	local ridge = worldPart(root, "OuterRidgeGround", Vector3.new(132, 1.5, 116), at(lane, 10, -0.75, 145), Color3.fromRGB(124, 111, 89), Enum.Material.Ground)
	ridge:SetAttribute("Region", "Outer Ridge")
	ridge:SetAttribute("PlayableLandingBounds", "x=-56..76,d=88..202")
	local farGround = worldPart(root, "FarClearing", Vector3.new(74, 1, 62), at(lane, 18, -0.5, 176), Color3.fromRGB(82, 126, 119), Enum.Material.Grass)
	farGround:SetAttribute("Region", "Skyline Nest")
	farGround:SetAttribute("PlayableLandingBounds", "x=-19..55,d=145..207")

	-- Plank approach ends at the cannon deck; the green route is offset to the right and returns
	-- from Mossy Nest to the distinct gate, never cutting across the launcher sightline.
	worldPart(root, "SpawnApproach", Vector3.new(12, 0.35, 32), at(lane, 0, 0.15, -11), Color3.fromRGB(119, 83, 54), Enum.Material.WoodPlanks, false)
	worldPart(root, "TimberLaunchDeck", Vector3.new(34, 0.7, 32), at(lane, 0, 0.25, 0), Color3.fromRGB(105, 72, 49), Enum.Material.WoodPlanks)
	local routePoints = { { 8, 87 }, { 14, 70 }, { 17, 48 }, { 17, 24 }, { 17, 0 }, { 17, -22 }, { 17, -39 } }
	for i = 1, #routePoints - 1 do
		local a, b = routePoints[i], routePoints[i + 1]
		local dx, dd = b[1] - a[1], b[2] - a[2]
		local length = math.sqrt(dx * dx + dd * dd)
		local midX, midD = (a[1] + b[1]) / 2, (a[2] + b[2]) / 2
		local yaw = math.atan2(dx, -dd)
		worldPart(root, "ReturnTrailPlanks", Vector3.new(9, 0.4, length + 1), at(lane, midX, 0.2, midD) * CFrame.Angles(0, yaw, 0), Color3.fromRGB(135, 94, 59), Enum.Material.WoodPlanks, false)
	end
	-- A short timber spur joins the landing clearing to the marked route.
	worldPart(root, "NestTrailJoin", Vector3.new(9, 0.4, 18), at(lane, 8, 0.2, 96), Color3.fromRGB(135, 94, 59), Enum.Material.WoodPlanks, false)

	-- Directional green lanterns repeat the safe gate's arch silhouette. Simple emissive parts keep
	-- decorative light count low while remaining readable from the nest during a chase.
	for index, point in ipairs({ { 14, 72 }, { 17, 46 }, { 17, 18 }, { 17, -12 }, { 17, -32 } }) do
		for _, side in ipairs({ -1, 1 }) do
			local x, d = point[1] + side * 6, point[2]
			worldPart(root, "ReturnMarkerPost", Vector3.new(0.8, 4.4, 0.8), at(lane, x, 2.2, d), Color3.fromRGB(69, 91, 66), Enum.Material.Wood, false)
			local marker = worldPart(root, "ReturnMarkerLantern", Vector3.new(1.4, 1.4, 1.4), at(lane, x, 4.6, d), Color3.fromRGB(85, 255, 153), Enum.Material.Neon, false)
			marker.Shape = Enum.PartType.Ball
			marker.CastShadow = false
		end
	end

	-- Restrained forest dressing frames the playable line rather than covering it: low rocks near
	-- the path, tall trunks and layered crowns well outside each landing/escape corridor.
	for _, tree in ipairs({
		{ -58, 38, 18 }, { 58, 34, 20 }, { -62, 76, 24 }, { 62, 78, 20 },
		{ -58, 112, 22 }, { 59, 119, 25 }, { -61, 152, 26 }, { 70, 160, 24 },
		{ -45, 198, 21 }, { 60, 203, 26 }, { -70, 55, 17 }, { 74, 95, 18 },
	}) do
		local x, d, h = tree[1], tree[2], tree[3]
		Build.upright(root, "PineTrunk", h, 2.4, at(lane, x, h / 2, d), Color3.fromRGB(92, 64, 43), Enum.Material.Wood, Build.decor())
		for tier = 1, 3 do
			local crown = Build.ball(root, "PineCrown", 1, at(lane, x, h * (0.52 + tier * 0.19), d), tier == 2 and Color3.fromRGB(50, 107, 68) or Color3.fromRGB(63, 129, 76), Enum.Material.Grass, Build.decor())
			crown.Size = Vector3.new(7.5 - tier * 0.8, 7.5 - tier * 0.8, 7.5 - tier * 0.8)
		end
	end
	for _, rock in ipairs({ { -36, 62 }, { 38, 64 }, { -42, 137 }, { 52, 132 }, { -43, 177 }, { 56, 184 } }) do
		local boulder = Build.ball(root, "RidgeBoulder", 1, at(lane, rock[1], 2.2, rock[2]), Color3.fromRGB(103, 97, 83), Enum.Material.Slate, Build.decor())
		boulder.Size = Vector3.new(8, 4.5, 6)
	end
	-- Skyline's stone arch is off the playable landing oval and is visible from the cannon.
	for _, side in ipairs({ -1, 1 }) do
		Build.upright(root, "SkylineLandmarkPillar", 18, 4.5, at(lane, 51 + side * 4, 9, 176), Color3.fromRGB(103, 101, 87), Enum.Material.Slate, Build.decor())
	end
	worldPart(root, "SkylineLandmarkBridge", Vector3.new(12, 3, 4), at(lane, 51, 19, 176), Color3.fromRGB(103, 101, 87), Enum.Material.Slate, false)
	for d = 118, 184, 22 do
		for _, side in ipairs({ -1, 1 }) do
			local cliff = Build.ball(root, "OuterRidgeCliff", 1, at(lane, side * 64, 8, d), Color3.fromRGB(111, 102, 84), Enum.Material.Slate, Build.decor())
			cliff.Size = Vector3.new(30, 18, 38)
		end
	end

	-- Raised station plinths and a few warm, low-power lantern shapes make the hub read as a camp.
	worldPart(root, "TreadmillStoneFoundation", Vector3.new(20, 0.8, 15), at(lane, -34, 0.15, -5), Color3.fromRGB(94, 91, 80), Enum.Material.Slate)
	worldPart(root, "DispenserStoneFoundation", Vector3.new(18, 0.8, 16), at(lane, 34, 0.15, -6), Color3.fromRGB(94, 91, 80), Enum.Material.Slate)
	worldPart(root, "HatcheryStoneFoundation", Vector3.new(34, 0.8, 22), at(lane, 17, 0.15, -61), Color3.fromRGB(94, 91, 80), Enum.Material.Slate)
	for _, point in ipairs({ { -48, -28 }, { 48, -28 }, { -48, 18 }, { 48, 18 } }) do
		Build.upright(root, "CampLanternPost", 5.5, 0.7, at(lane, point[1], 2.75, point[2]), Color3.fromRGB(91, 70, 50), Enum.Material.Wood, Build.decor())
		local lamp = Build.ball(root, "WarmCampLantern", 1.2, at(lane, point[1], 5.8, point[2]), Color3.fromRGB(255, 202, 115), Enum.Material.Neon, Build.decor())
		lamp.Size = Vector3.new(1.2, 1.5, 1.2)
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
		local platform = worldPart(nest, "NestRing", Vector3.new(spec.radius * 2, 0.5, spec.radius * 2), center * CFrame.new(0, 0.35, 0), id == "starter" and Color3.fromRGB(78, 118, 78) or Color3.fromRGB(76, 155, 160), Enum.Material.Slate)
		platform.Shape = Enum.PartType.Cylinder
		platform.CFrame = platform.CFrame * CFrame.Angles(0, 0, math.rad(90))
		if id == "starter" then
			local rim = worldPart(nest, "MossyEggRimGlow", Vector3.new(spec.radius * 2 + 2, 0.18, spec.radius * 2 + 2), center * CFrame.new(0, 0.72, 0), Color3.fromRGB(102, 244, 141), Enum.Material.Neon, false)
			rim.Shape = Enum.PartType.Cylinder
			rim.CFrame = rim.CFrame * CFrame.Angles(0, 0, math.rad(90))
			rim.Transparency = 0.82
			for rootIndex = 1, 8 do
				local angle = (rootIndex / 8) * math.pi * 2
				local x, z = math.cos(angle) * (spec.radius - 2), math.sin(angle) * (spec.radius - 2)
				local stone = Build.ball(nest, "RootAndStoneRim", 1, center * CFrame.new(x, 1.2, z), rootIndex % 2 == 0 and Color3.fromRGB(113, 112, 89) or Color3.fromRGB(91, 67, 46), Enum.Material.Wood, Build.decor())
				stone.Size = Vector3.new(5, 2.6, 4)
			end
		end
		local egg = worldPart(nest, "Egg", Vector3.new(5, 6, 4.5), center * CFrame.new(0, 3.5, 0), id == "starter" and Color3.fromRGB(123, 238, 139) or Color3.fromRGB(116, 220, 245), Enum.Material.Neon, false)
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
		for _, side in ipairs({ -1, 1 }) do
			local eye = Build.ball(guardian, "AmberEye", 1, body.CFrame * CFrame.new(side * 0.82, 0.8, -1.92), Color3.fromRGB(255, 220, 105), Enum.Material.Neon, Build.decor())
			eye.Size = Vector3.new(0.78, 0.9, 0.34)
			local pupil = Build.ball(guardian, "GuardianPupil", 1, body.CFrame * CFrame.new(side * 0.82, 0.78, -2.13), Color3.fromRGB(35, 31, 28), Enum.Material.SmoothPlastic, Build.decor())
			pupil.Size = Vector3.new(0.23, 0.35, 0.18)
			worldPart(guardian, "GuardianBrow", Vector3.new(1.05, 0.2, 0.25), body.CFrame * CFrame.new(side * 0.82, 1.35, -2.03) * CFrame.Angles(0, 0, side * math.rad(12)), Color3.fromRGB(77, 49, 38), Enum.Material.Wood, false)
		end
		local snout = Build.ball(guardian, "GuardianSnout", 1, body.CFrame * CFrame.new(0, -0.45, -2.05), Color3.fromRGB(198, 139, 87), Enum.Material.Wood, Build.decor())
		snout.Size = Vector3.new(1.35, 0.9, 0.65)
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
	-- The arch is the unmistakable end of the lantern route; its opening stays clear for a run-through.
	for _, side in ipairs({ -1, 1 }) do
		worldPart(root, "GatePost", Vector3.new(1.4, 9, 1.4), at(lane, 17 + side * 6, 4.5, -42), Color3.fromRGB(70, 176, 109), Enum.Material.Wood, false)
		local cap = worldPart(root, "GateLantern", Vector3.new(2.2, 2.2, 2.2), at(lane, 17 + side * 6, 10, -42), Color3.fromRGB(91, 255, 158), Enum.Material.Neon, false)
		cap.Shape = Enum.PartType.Ball
	end
	worldPart(root, "GateArch", Vector3.new(14, 1.8, 1.4), at(lane, 17, 9, -42), Color3.fromRGB(91, 255, 158), Enum.Material.Wood, false)
	local gate = worldPart(root, "SafeReturnGate", Vector3.new(12, 8, 1), at(lane, 17, 4, -42), Color3.fromRGB(66, 220, 155), Enum.Material.Neon, false)
	gate.Transparency = 1
	gate:SetAttribute("ExpeditionAction", "return")
	local gateSign = worldPart(root, "SafeReturnSign", Vector3.new(10, 2.2, 0.5), at(lane, 17, 12, -42), Color3.fromRGB(17, 67, 54), Enum.Material.Wood, false)
	Build.surfaceText(gateSign, Enum.NormalId.Front, "SAFE GATE", 28, Color3.fromRGB(225, 255, 235), Enum.Font.GothamBlack)
	addPrompt(gate, "Bank Egg", "GREEN SAFE GATE", 0)

	-- Training occupies a side bay to the player's left. The belt, rails and compact sign read as
	-- a treadmill instead of another generic flat pad.
	local treadmill = worldPart(root, "Treadmill", Vector3.new(14, 1, 9), at(lane, -34, 0.5, -5), Color3.fromRGB(46, 62, 80), Enum.Material.Metal)
	Build.surfaceText(treadmill, Enum.NormalId.Top, "TRAIN", 26, Color3.fromRGB(255, 255, 255), Enum.Font.GothamBold)
	for _, side in ipairs({ -1, 1 }) do
		worldPart(root, "TreadmillRail", Vector3.new(0.7, 2, 10), at(lane, -34 + side * 7, 1.5, -5), Color3.fromRGB(103, 120, 139), Enum.Material.Metal, false)
	end
	local trainSign = worldPart(root, "TrainingSign", Vector3.new(10, 2.2, 0.5), at(lane, -34, 4, -12), Color3.fromRGB(41, 61, 58), Enum.Material.Wood, false)
	Build.surfaceText(trainSign, Enum.NormalId.Front, "TRAINING", 24, Color3.fromRGB(236, 255, 228), Enum.Font.GothamBold)
	local treadmillGui = Instance.new("BillboardGui")
	treadmillGui.Name = "TreadmillStatus"
	treadmillGui.Size = UDim2.fromOffset(220, 44)
	treadmillGui.StudsOffset = Vector3.new(0, 5.5, 0)
	treadmillGui.MaxDistance = 32
	treadmillGui.Enabled = false
	treadmillGui.Parent = treadmill
	local treadmillLabel = Instance.new("TextLabel")
	treadmillLabel.Name = "Status"
	treadmillLabel.Size = UDim2.fromScale(1, 1)
	treadmillLabel.BackgroundColor3 = Color3.fromRGB(33, 57, 52)
	treadmillLabel.BackgroundTransparency = 0.12
	treadmillLabel.TextColor3 = Color3.fromRGB(244, 255, 230)
	treadmillLabel.TextScaled = true
	treadmillLabel.Font = Enum.Font.GothamBold
	treadmillLabel.Text = "RUN SPEED | TRAIN +0.5"
	treadmillLabel.Parent = treadmillGui
	lane.treadmillGui = treadmillGui
	lane.treadmillLabel = treadmillLabel
	treadmill:SetAttribute("ExpeditionAction", "train")
	addPrompt(treadmill, "Train", "TREADMILL", 1)

	-- Just beyond the safe gate, the glass-front incubator and coin collector share one small base.
	local hatchX, hatchD = 17, -61
	local plot = worldPart(root, "HatcheryPlot", Vector3.new(28, 0.5, 18), at(lane, hatchX, 0.25, hatchD), Color3.fromRGB(115, 78, 50), Enum.Material.WoodPlanks)
	local plotSign = worldPart(root, "HatcherySign", Vector3.new(12, 2, 0.5), at(lane, hatchX, 4, hatchD - 8), Color3.fromRGB(41, 70, 55), Enum.Material.Wood, false)
	Build.surfaceText(plotSign, Enum.NormalId.Front, "HATCHERY", 24, Color3.fromRGB(255, 239, 193), Enum.Font.GothamBold)
	plot:SetAttribute("ExpeditionAction", "hatchery")
	local incubator = worldPart(root, "Incubator", Vector3.new(7, 5, 6), at(lane, hatchX - 5, 2.75, hatchD), Color3.fromRGB(90, 196, 218), Enum.Material.Glass, false)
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
	addPrompt(incubator, "Start / Collect", "INCUBATOR", 0.2)
	local coinCollector = worldPart(root, "CoinCollector", Vector3.new(5, 3, 5), at(lane, hatchX + 7, 1.5, hatchD), Color3.fromRGB(205, 157, 62), Enum.Material.Metal, false)
	coinCollector:SetAttribute("ExpeditionAction", "collect")
	Build.surfaceText(coinCollector, Enum.NormalId.Front, "COINS", 24, Color3.fromRGB(255, 244, 210), Enum.Font.GothamBold)
	addPrompt(coinCollector, "Collect", "HATCHERY COINS", 0)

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
