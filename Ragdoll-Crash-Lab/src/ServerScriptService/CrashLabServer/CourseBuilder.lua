--!nocheck
-- CourseBuilder.lua (ModuleScript)
-- Programmatically builds one lane of CRASHYARD from primitives (no paid assets):
--   buildStatic(lane)  : floor, walls, launcher, spawn, boards, roadside zone boards, cones, pads (built once per lane)
--   buildProps(lane)   : the breakable stuff (15 crates, 10 pins, the sign) - rebuilt on every reset
-- All distances are "d" = studs forward of the launch origin; lane-local forward is -Z.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CrashLab = ReplicatedStorage:WaitForChild("CrashLab")
local Config = require(CrashLab:WaitForChild("Config"))
local LaunchMath = require(CrashLab:WaitForChild("LaunchMath"))
local Build = require(script.Parent.Build)

local C = Build.Colors
local CourseBuilder = {}

-- Forward declaration: buildStatic calls this, but it is DEFINED further down next to the other
-- decor helpers. A `local function` later in the file would not be visible at the call site, so the
-- call would silently hit a nil global.
local buildAbsurdProps

local function at(lane, x, y, d)
	return lane.cf * CFrame.new(x, y, -d)
end

-- Unit vector pointing down the course (direction of travel) for a lane.
-- The lane looks along -Z, so this is -LookVector. Used to face roadside signage.
local function laneForward(lane)
	local cf = lane.cf
	return cf, -cf.LookVector
end

local function physProps(p)
	return PhysicalProperties.new(p.density, p.friction, p.elasticity, 1, 1)
end

---------------------------------------------------------------------
-- Cones, zone boards, info boards
---------------------------------------------------------------------
local function buildCone(parent, lane, x, d)
	local deco = Build.decor
	Build.part(parent, "ConeBase", Vector3.new(2.6, 0.3, 2.6), at(lane, x, 0.15, d), C.Orange, Enum.Material.SmoothPlastic, deco())
	Build.upright(parent, "ConeLow", 1.3, 2.0, at(lane, x, 0.95, d), C.Orange, Enum.Material.SmoothPlastic, deco())
	Build.upright(parent, "ConeBand", 0.6, 1.6, at(lane, x, 1.9, d), C.White, Enum.Material.SmoothPlastic, deco())
	Build.upright(parent, "ConeTop", 1.2, 1.1, at(lane, x, 2.8, d), C.Orange, Enum.Material.SmoothPlastic, deco())
end

-- Zone name board, roadside only: OUTSIDE the side wall (setback >= 2 clears the 2-stud wall
-- footprint), tall enough to read over it, and turned to face the incoming player. Nothing
-- decorative may cross the chase camera's line of sight down the course (brief §6).
--
-- FACING (this was a live startup bug, so the type is stated explicitly):
--   * at(lane, x, y, d) returns a CFrame, not a Vector3. CFrame.lookAt requires POSITIONS.
--     Passing a CFrame raised "invalid argument #1 to 'lookAt' (Vector3 expected, got CFrame)"
--     and killed the whole lane build, so nothing spawned.
--   * Part.Front is the part's -Z. The board's -Z must point back up the course, i.e. against
--     the direction of travel, so that NormalId.Front (where the text is) faces the player who
--     is approaching from behind. So the lookAt target is boardPos PLUS the travel direction.
--   * A board left unrotated already satisfies this (lane.cf * CFrame.new(...) inherits the lane
--     orientation, whose -Z is down-course, so its +Z points back at the launcher). lookAt
--     states the same rotation explicitly; both produce the identical CFrame here, which
--     tests/coursebuilder_test_body.lua asserts.
local function buildZoneBoard(parent, lane, d, text, color, side)
	local ZB = Config.Course.zoneBoardSize
	local hw = Config.Course.halfWidth
	local sideSign = side or -1 -- -1 = left of the course, +1 = right
	-- x is measured OUTWARD from the road edge: the board never overlaps the playable surface
	local x = sideSign * (hw + ZB.setback + ZB.width / 2)
	local y = ZB.height / 2 + 4
	local laneCF, forward = laneForward(lane) -- forward = down-course unit vector (Vector3)
	local boardPos = (laneCF * CFrame.new(x, y, -d)).Position -- world position, Vector3
	-- lookAt makes the part's -Z point AT the target. Aiming at boardPos + forward turns -Z back
	-- up the course, which puts the printed Front face towards the approaching player.
	local faceCF = CFrame.lookAt(boardPos, boardPos + forward)
	Build.part(parent, "ZonePostA", Vector3.new(1.2, ZB.postHeight, 1.2), at(lane, x - ZB.width / 2 + 2, ZB.postHeight / 2, d), C.DarkBlue, Enum.Material.Metal)
	Build.part(parent, "ZonePostB", Vector3.new(1.2, ZB.postHeight, 1.2), at(lane, x + ZB.width / 2 - 2, ZB.postHeight / 2, d), C.DarkBlue, Enum.Material.Metal)
	Build.part(parent, "ZoneBoardTrim", Vector3.new(ZB.width + 1.2, ZB.height + 1.2, 0.5), faceCF, color, Enum.Material.Metal)
	local face = Build.part(parent, "ZoneBoard", Vector3.new(ZB.width, ZB.height, 0.8), faceCF, C.DarkBlue, Enum.Material.SmoothPlastic)
	local label = Build.surfaceText(face, Enum.NormalId.Front, text, 40, color, Enum.Font.GothamBold)
	label.TextWrapped = true
	return label
end

local function buildBoard(parent, lane, name, x, d, title)
	Build.part(parent, name .. "Post1", Vector3.new(1.2, 8, 1.2), at(lane, x - 6, 4, d + 1), C.DarkBlue, Enum.Material.Metal)
	Build.part(parent, name .. "Post2", Vector3.new(1.2, 8, 1.2), at(lane, x + 6, 4, d + 1), C.DarkBlue, Enum.Material.Metal)
	Build.part(parent, name .. "Frame", Vector3.new(17.4, 11.4, 0.6), at(lane, x, 11, d + 0.5), C.Yellow, Enum.Material.Metal)
	local face = Build.part(parent, name, Vector3.new(16, 10, 0.8), at(lane, x, 11, d), C.DarkBlue, Enum.Material.SmoothPlastic)
	local label = Build.surfaceText(face, Enum.NormalId.Back, title, 40, C.White, Enum.Font.GothamBold)
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextYAlignment = Enum.TextYAlignment.Top
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 24)
	pad.PaddingTop = UDim.new(0, 18)
	pad.PaddingRight = UDim.new(0, 18)
	pad.PaddingBottom = UDim.new(0, 12)
	pad.Parent = label
	return label
end

---------------------------------------------------------------------
-- Launcher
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
	prompt.KeyboardKeyCode = Enum.KeyCode.F
	prompt.MaxActivationDistance = 14
	prompt.Parent = body
	dispenser.PrimaryPart = body
	dispenser.Parent = static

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

-- Upgrades visibly change the launcher: orange spring coils, red bumpers, yellow gears.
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
	for i = 1, (tiers.spring or 0) * 3 do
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
	for i = 1, (tiers.rubber or 0) do
		for _, side in ipairs({ -1, 1 }) do
			Build.ball(
				lane.launcherUpgrades,
				"RubberBumper",
				3,
				at(lane, side * 9.8, 1.5, 2.5 + (i - 1) * 3.3),
				C.Red,
				Enum.Material.SmoothPlastic,
				{ CollisionGroup = "Launcher" }
			)
		end
	end
	for i = 1, (tiers.bearings or 0) do
		for _, side in ipairs({ -1, 1 }) do
			Build.cylinder(
				lane.launcherUpgrades,
				"BearingGear",
				1,
				3.2,
				at(lane, side * 8.5, 1.8, -6.5 + (i - 1) * 3.4),
				C.Yellow,
				Enum.Material.Metal,
				{ CollisionGroup = "Launcher" }
			)
		end
	end
end

---------------------------------------------------------------------
-- Boards (text updated from player state)
---------------------------------------------------------------------
function CourseBuilder.updateBoards(lane, snap)
	if not lane.boards or not snap then
		return
	end
	local lines = { "COINS: " .. snap.coins }
	for _, id in ipairs(Config.Upgrades.order) do
		local item = Config.Upgrades.items[id]
		local tier = snap.tiers[id] or 0
		local nextCost = item.costs[tier + 1]
		lines[#lines + 1] = string.format("%s  T%d/%d  %s", item.name, tier, Config.Upgrades.maxTier, nextCost and ("next: " .. nextCost) or "MAX")
	end
	lines[#lines + 1] = "Buy in the UPGRADES menu"
	lane.boards.upgrade.Text = table.concat(lines, "\n")

	local b = snap.best
	lane.boards.best.Text = table.concat({
		"PERSONAL BESTS",
		string.format("Distance: %.1f studs", b.distance),
		string.format("Props hit: %d", b.props),
		string.format("Score: %d", b.score),
		snap.hat and "Golden Hardhat: UNLOCKED" or "Break the sign for a Golden Hardhat",
	}, "\n")
end

---------------------------------------------------------------------
-- Static course
---------------------------------------------------------------------
function CourseBuilder.buildStatic(lane)
	local course = Config.Course
	local hw = course.halfWidth
	local root = Instance.new("Folder")
	root.Name = "Static"
	root.Parent = lane.folder
	lane.static = root

	local g = Config.Physics.ground
	local groundProps = PhysicalProperties.new(g.density, g.friction, g.elasticity, 1, 1)
	local decor = Build.decor

	-- floor segments (top surface at y = 0)
	for i, seg in ipairs(course.floorSegments) do
		Build.part(
			root,
			"Floor" .. i,
			Vector3.new(hw * 2, 2, seg.to - seg.from),
			at(lane, 0, -1, (seg.from + seg.to) / 2),
			seg.color,
			seg.material,
			{ CustomPhysicalProperties = groundProps }
		)
	end

	-- side walls with yellow caps, back walls
	local length = course.endD - course.startD
	local midD = (course.startD + course.endD) / 2
	for _, side in ipairs({ -1, 1 }) do
		Build.part(root, "Wall", Vector3.new(2, course.wallHeight, length), at(lane, side * (hw + 1), course.wallHeight / 2, midD), C.Blue, Enum.Material.Metal)
		Build.part(root, "WallCap", Vector3.new(2.4, 1, length), at(lane, side * (hw + 1), course.wallHeight + 0.5, midD), C.Yellow, Enum.Material.Metal)
		-- painted yellow edge line + dashed centre line segments
		Build.part(root, "EdgeLine", Vector3.new(1, 0.1, length - 2), at(lane, side * (hw - 3), 0.05, midD), C.Yellow, Enum.Material.SmoothPlastic, decor())
	end
	Build.part(root, "EndWall", Vector3.new(hw * 2 + 4, 16, 2), at(lane, 0, 8, course.endD + 2), C.Blue, Enum.Material.Metal)
	Build.part(root, "EndWallCap", Vector3.new(hw * 2 + 4, 1, 2.4), at(lane, 0, 16.5, course.endD + 2), C.Yellow, Enum.Material.Metal)
	Build.part(root, "DeckBackWall", Vector3.new(hw * 2 + 4, 10, 2), at(lane, 0, 5, course.startD - 1), C.Blue, Enum.Material.Metal)
	for d = 48, 330, 14 do
		Build.part(root, "CentreDash", Vector3.new(0.8, 0.1, 6), at(lane, 0, 0.06, d), C.Yellow, Enum.Material.SmoothPlastic, decor())
	end

	-- control deck: launcher, spawn, console, boards
	buildLauncher(root, lane)

	-- Stage 5 absurd decor. Built with the STATIC layer, not the props layer, because it must
	-- survive a retry rather than be torn down and rebuilt with the breakables.
	buildAbsurdProps(root, lane)

	local L = Config.Launcher
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "ControlSpawn"
	spawn.Size = Vector3.new(10, 1, 10)
	spawn.CFrame = at(lane, L.spawnX, 0.5, L.spawnD)
	spawn.Anchored = true
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Color = C.Yellow
	spawn.Material = Enum.Material.Metal
	spawn.TopSurface = Enum.SurfaceType.Smooth
	for _, child in ipairs(spawn:GetChildren()) do
		if child:IsA("Decal") or child:IsA("Texture") then
			child:Destroy()
		end
	end
	spawn.Parent = root
	lane.spawnPart = spawn
	lane.spawnCF = spawn.CFrame * CFrame.new(0, 3.5, 0)

	Build.part(root, "ConsoleBody", Vector3.new(8, 3, 3.5), at(lane, L.spawnX, 2.5, 1.5), C.Blue, Enum.Material.Metal)
	local screen = Build.part(root, "ConsoleScreen", Vector3.new(7, 3.2, 0.4), at(lane, L.spawnX, 5, 1.2), C.Black, Enum.Material.SmoothPlastic, decor())
	local hint = Build.surfaceText(screen, Enum.NormalId.Back, "BUSTER CONTROLS\nAim, then LAUNCH!", 40, C.Green, Enum.Font.GothamBold)
	hint.TextWrapped = true

	-- Information boards: at the spawn end, LEFT of the launcher, angled to face the player.
	-- The Shop UI is the authoritative purchase interface, so these only summarise.
	lane.boards = {
		upgrade = buildBoard(root, lane, "UpgradeBoard", -(course.halfWidth - 12), -16, "UPGRADE BAY"),
		best = buildBoard(root, lane, "BestBoard", -(course.halfWidth - 12), -6, "PERSONAL BESTS"),
	}
	local safety = Build.part(root, "SafetyThird", Vector3.new(24, 6, 0.6), at(lane, 0, 4, course.startD + 1), C.Yellow, Enum.Material.Metal, decor())
	Build.surfaceText(safety, Enum.NormalId.Front, "SAFETY THIRD!", 30, C.Black)

	-- zone name boards, roadside only (no decorative structure over the flight path)
	for i, board in ipairs(course.zoneBoards) do
		-- alternate sides: left, right, left. Keeps both walls legible and never crowds one edge.
		local side = (i % 2 == 0) and 1 or -1
		buildZoneBoard(root, lane, board.d, board.text, board.color, side)
	end

	-- cones along both sides
	for _, side in ipairs({ -1, 1 }) do
		for d = 10, 330, 30 do
			buildCone(root, lane, side * (hw - 6), d)
		end
	end


	-- Bowling Yard: painted lane
	Build.part(root, "PinLane", Vector3.new(30, 0.1, 80), at(lane, 0, 0.06, 196), Color3.fromRGB(235, 195, 135), Enum.Material.SmoothPlastic, decor())
	for i = 0, 3 do
		Build.part(root, "PinLaneArrow", Vector3.new(1.2, 0.1, 8), at(lane, 0, 0.08, 158 + i * 5) , C.Red, Enum.Material.SmoothPlastic, decor())
	end

	-- Bullseye Basin: landing pads + beacons
	for _, pad in ipairs(course.pads) do
		local bonus = Config.Scoring.landing[pad.name]
		Build.upright(root, pad.name .. "Pad", 0.5, pad.radius * 2, at(lane, 0, 0.25, pad.d), pad.color, Enum.Material.SmoothPlastic)
		Build.upright(root, pad.name .. "PadRing", 0.6, pad.radius * 1.1, at(lane, 0, 0.3, pad.d), C.White, Enum.Material.SmoothPlastic, decor())
		Build.upright(root, pad.name .. "PadCore", 0.7, pad.radius * 0.45, at(lane, 0, 0.35, pad.d), pad.color, Enum.Material.SmoothPlastic, decor())
		local poleX = pad.radius + 3
		Build.part(root, pad.name .. "Pole", Vector3.new(1, 30, 1), at(lane, poleX, 15, pad.d), C.Concrete, Enum.Material.Metal, decor())
		Build.part(root, pad.name .. "Flag", Vector3.new(8, 4, 0.4), at(lane, poleX - 4.5, 28, pad.d), pad.color, Enum.Material.Fabric, decor())
		-- compact pad name on the pad itself: readable, never in the camera's way
		local padLabel = Build.surfaceText(
			Build.part(root, pad.name .. "Sign", Vector3.new(10, 3, 0.4), at(lane, -(pad.radius + 7), 2.4, pad.d), C.DarkBlue, Enum.Material.SmoothPlastic),
			Enum.NormalId.Right,
			string.upper(pad.name),
			30,
			pad.color,
			Enum.Font.GothamBold
		)
		padLabel.TextWrapped = true
	end
end

---------------------------------------------------------------------
-- Breakable props (rebuilt each reset). Everything starts anchored so the lane is perfectly still
-- until a launch; crates and pins are released at launch, the sign stays put until it is broken.
---------------------------------------------------------------------

---------------------------------------------------------------------
-- Absurd decor (Stage 5): roadside nonsense for the crash lab's identity.
--
-- EVERY part here is decorative: Massless, CanCollide false, outside the playable width, and
-- NOT added to lane.props. Nothing in this section can be hit, scored, or stepped on, so it
-- cannot interfere with a launch, a retry or the physics of a run.
---------------------------------------------------------------------
local function box(parent, name, size, cf, color, material)
	return Build.part(parent, name, size, cf, color, material or Enum.Material.SmoothPlastic,
		{ Massless = true, CanCollide = false, CanQuery = false })
end

function buildAbsurdProps(root, lane)
	-- the playable edge, so nothing here can ever be touched
	local edge = Config.Course.halfWidth + 4

	-- 1. a stack of "safety inspection" traffic cones that fell over, on the left
	box(root, "ConePile_A", Vector3.new(2.6, 0.5, 2.6), at(lane, -edge, 0.25, 52), C.Orange)
	box(root, "ConePile_B", Vector3.new(2.2, 0.5, 2.2), at(lane, -edge - 1.2, 0.25, 54), C.Orange)
	box(root, "ConePile_C", Vector3.new(1.8, 0.5, 1.8), at(lane, -edge + 0.8, 0.7, 53), C.Yellow)

	-- 2. a "PREMIUM TECHNOLOGY" crate that is obviously just a box with a sticker, on the right
	box(root, "PremiumCrate", Vector3.new(3.0, 3.0, 3.0), at(lane, edge, 1.5, 88), Color3.fromRGB(184, 138, 84))
	box(root, "PremiumSticker", Vector3.new(1.6, 0.5, 0.1), at(lane, edge, 2.4, 88 - 1.52), Color3.fromRGB(245, 76, 86))
	box(root, "PremiumCrateLid", Vector3.new(3.2, 0.25, 3.2), at(lane, edge, 3.1, 88), Color3.fromRGB(200, 154, 96))

	-- 3. a "do not touch" button on a plinth, with the button missing, on the left
	box(root, "Plinth", Vector3.new(2.6, 3.2, 2.6), at(lane, -edge, 1.6, 112), C.Concrete)
	box(root, "PlinthTop", Vector3.new(3.0, 0.25, 3.0), at(lane, -edge, 3.3, 112), C.Black)
	box(root, "ButtonHole", Vector3.new(1.2, 0.3, 1.2), at(lane, -edge, 3.45, 112), Color3.fromRGB(60, 60, 66))

	-- 4. a giant inflatable banana, slightly deflated, on the right
	local banana = Instance.new("Model")
	banana.Name = "InflatableBanana"
	banana.Parent = root
	local bx, bd = edge, 146
	box(banana, "BananaBody", Vector3.new(1.8, 5.4, 1.8), at(lane, bx, 3.0, bd) * CFrame.Angles(0, 0, math.rad(-12)), C.Yellow)
	box(banana, "BananaBend", Vector3.new(1.6, 2.2, 1.6), at(lane, bx - 0.8, 6.2, bd) * CFrame.Angles(0, 0, math.rad(-38)), C.Yellow)
	box(banana, "BananaTip", Vector3.new(0.7, 0.9, 0.7), at(lane, bx - 1.9, 7.2, bd), Color3.fromRGB(107, 71, 26))
	box(banana, "BananaMelt", Vector3.new(5.0, 0.35, 4.4), at(lane, bx - 0.7, 0.2, bd + 1.6), C.Yellow)

	-- 5. a "CLIPBOARD" leaning on the wall at the end, someone's lost paperwork
	box(root, "LostClipboard", Vector3.new(2.4, 3.2, 0.2), at(lane, -edge, 1.7, 200) * CFrame.Angles(0, 0, math.rad(8)), C.White)
	box(root, "LostClipboardClip", Vector3.new(1.0, 0.4, 0.25), at(lane, -edge, 3.2, 200), C.Black)
	box(root, "LostClipboardNote", Vector3.new(1.8, 2.0, 0.05), at(lane, -edge, 1.6, 200 + 0.12), Color3.fromRGB(230, 230, 224))

	-- 6. a single traffic cone, upright, in the middle of nowhere, as a landmark
	box(root, "LonelyCone", Vector3.new(2.4, 0.4, 2.4), at(lane, edge, 0.2, 232), C.Orange)
	box(root, "LonelyConeBody", Vector3.new(1.4, 2.4, 1.4), at(lane, edge, 1.4, 232), C.Orange)
	box(root, "LonelyConeBand", Vector3.new(1.5, 0.4, 1.5), at(lane, edge, 1.8, 232), C.White)
end

function CourseBuilder.buildProps(lane)
	local P = Config.Props
	local folder = lane.propsFolder
	lane.props = {}

	-- 15 crates in three pyramid stacks (3 + 2 each), one stack per REWARD TIER (Stage 3).
	--
	-- The tier is resolved here, server-side, from the stack's position on the course, and its
	-- value is stamped onto the model as an attribute. RunController reads that attribute back on
	-- impact, so the reward for a crate is decided by where the crate IS, not by anything a client
	-- sends. A mistyped stack falls back to the nearest tier rather than to a free crate.
	local size = P.crateSize
	local layout = { { -1, 0 }, { 0, 0 }, { 1, 0 }, { -0.5, 1 }, { 0.5, 1 } }
	local tiers = Config.Scoring.crateTiers
	local n = 0
	for si, stack in ipairs(Config.Course.crateStacks) do
		local tierIndex = math.clamp(stack.tier or si, 1, #tiers)
		local tier = tiers[tierIndex]
		local tierColor = C[tier.color] or C.Red
		for _, slot in ipairs(layout) do
			n = n + 1
			local id = string.format("Crate_%d_%d", si, n)
			local x = stack.x + slot[1] * (size + 0.04)
			local y = size / 2 + 0.02 + slot[2] * (size + 0.04)
			local cf = at(lane, x, y, stack.d)
			local model = Instance.new("Model")
			model.Name = id
			-- COLOUR IS THE TIER. A near crate is red, a mid crate orange, a far crate purple, so
			-- the value is readable across the yard before impact, with the band count as a second
			-- cue for anyone who cannot rely on colour alone.
			local body = Build.part(
				model,
				"Body",
				Vector3.new(size, size, size),
				cf,
				tierColor,
				Enum.Material.SmoothPlastic,
				{ CustomPhysicalProperties = physProps(P.crate) }
			)
			local band = Build.part(model, "Band", Vector3.new(size + 0.1, size * 0.22, size + 0.1), cf, C.Yellow, Enum.Material.SmoothPlastic, { CanCollide = false, Massless = true })
			Build.weld(body, band)
			-- one yellow stripe per tier: 1 = near, 2 = mid, 3 = far
			for k = 2, tierIndex do
				local stripe = Build.part(
					model,
					"Stripe" .. k,
					Vector3.new(size + 0.12, size * 0.12, size + 0.12),
					cf * CFrame.new(0, (k - 2) * size * 0.34 - size * 0.24, 0),
					C.White,
					Enum.Material.SmoothPlastic,
					{ CanCollide = false, Massless = true }
				)
				Build.weld(body, stripe)
			end
			model.PrimaryPart = body
			model:SetAttribute("PropId", id)
			-- The authoritative reward, plus the readable tier for the client's impact feedback.
			model:SetAttribute("Tier", tier.id)
			model:SetAttribute("Points", tier.points)
			model.Parent = folder
			lane.props[#lane.props + 1] = {
				id = id,
				kind = "Crate",
				model = model,
				minSpeed = P.crateMinHitSpeed,
				tier = tier.id,
				points = tier.points,
				scored = false,
			}
		end
	end

	-- One floating value label per stack, so the payout is visible BEFORE impact.
	for si, stack in ipairs(Config.Course.crateStacks) do
		local tierIndex = math.clamp(stack.tier or si, 1, #tiers)
		local tier = tiers[tierIndex]
		Build.floatingLabel(
			folder,
			"TierLabel" .. si,
			at(lane, stack.x, size * 2.6 + 2, stack.d).Position,
			Vector2.new(7, 2.2),
			tier.label .. " PTS",
			C[tier.color] or C.White
		)
	end

	-- 10 oversized pins (4-3-2-1)
	local pins = Config.Course.pins
	local pn = 0
	for row = 0, pins.rows - 1 do
		local count = row + 1
		for i = 0, count - 1 do
			pn = pn + 1
			local id = "Pin_" .. pn
			local x = (i - (count - 1) / 2) * pins.lateralSpacing
			local d = pins.frontD + row * pins.rowSpacing
			local model = Instance.new("Model")
			model.Name = id
			local props = { CustomPhysicalProperties = physProps(P.pin) }
			local base = Build.upright(model, "Base", 4, 4.4, at(lane, x, 2, d), C.White, Enum.Material.SmoothPlastic, props)
			local neck = Build.upright(model, "Neck", 3, 2.4, at(lane, x, 5.5, d), C.White, Enum.Material.SmoothPlastic, props)
			local head = Build.ball(model, "Head", 2.8, at(lane, x, 8, d), C.White, Enum.Material.SmoothPlastic, props)
			local stripe = Build.upright(model, "Stripe", 0.7, 2.6, at(lane, x, 5.5, d), C.Red, Enum.Material.SmoothPlastic, { CanCollide = false, Massless = true })
			local stripe2 = Build.upright(model, "Stripe2", 0.5, 4.5, at(lane, x, 3, d), C.Red, Enum.Material.SmoothPlastic, { CanCollide = false, Massless = true })
			Build.weld(base, neck)
			Build.weld(base, head)
			Build.weld(base, stripe)
			Build.weld(base, stripe2)
			model.PrimaryPart = base
			model:SetAttribute("PropId", id)
			model.Parent = folder
			lane.props[#lane.props + 1] = { id = id, kind = "Pin", model = model, minSpeed = P.pinMinHitSpeed, scored = false }
		end
	end

	-- The giant sign: "CERTIFIED / UNBREAKABLE" (anchored until broken)
	local S = Config.Course.sign
	local sign = Instance.new("Model")
	sign.Name = "Sign"
	local panelProps = { CustomPhysicalProperties = PhysicalProperties.new(0.3, 0.5, 0.2, 1, 1) }
	local lower = Build.part(sign, "PanelLower", Vector3.new(S.width, S.panelHeight, S.thickness), at(lane, 0, 6 + S.panelHeight / 2, S.d), C.Yellow, Enum.Material.SmoothPlastic, panelProps)
	local upper = Build.part(sign, "PanelUpper", Vector3.new(S.width, S.panelHeight, S.thickness), at(lane, 0, 6 + S.panelHeight * 1.5, S.d), C.Yellow, Enum.Material.SmoothPlastic, panelProps)
	Build.surfaceText(upper, Enum.NormalId.Back, "CERTIFIED", 28, C.Black)
	Build.surfaceText(lower, Enum.NormalId.Back, "UNBREAKABLE", 28, C.Red)
	local postH = 6 + S.panelHeight * 2
	for _, side in ipairs({ -1, 1 }) do
		local px = side * (S.width / 2 - 2)
		local post = Build.part(sign, "Post", Vector3.new(2.4, postH, 2.4), at(lane, px, postH / 2, S.d + S.thickness / 2 + 1.3), C.Blue, Enum.Material.Metal, panelProps)
		local foot = Build.part(sign, "Foot", Vector3.new(6, 1, 8), at(lane, px, 0.5, S.d + 2), C.Yellow, Enum.Material.Metal, panelProps)
		Build.weld(lower, post)
		Build.weld(lower, foot)
	end
	Build.weld(lower, upper)
	sign.PrimaryPart = lower
	sign:SetAttribute("PropId", "Sign")
	sign.Parent = folder
	lane.props[#lane.props + 1] = { id = "Sign", kind = "Sign", model = sign, minSpeed = P.signBreakSpeed, scored = false }
end

function CourseBuilder.clearProps(lane)
	if lane.propsFolder then
		for _, child in ipairs(lane.propsFolder:GetChildren()) do
			child:Destroy()
		end
	end
	lane.props = {}
end

-- Called at launch: crates and pins become dynamic and are simulated by the server.
function CourseBuilder.releaseProps(lane)
	for _, entry in ipairs(lane.props) do
		if entry.kind ~= "Sign" and entry.model.Parent then
			for _, d in ipairs(entry.model:GetDescendants()) do
				if d:IsA("BasePart") then
					d.Anchored = false
				end
			end
			pcall(function()
				entry.model.PrimaryPart:SetNetworkOwner(nil)
			end)
		end
	end
end

return CourseBuilder
