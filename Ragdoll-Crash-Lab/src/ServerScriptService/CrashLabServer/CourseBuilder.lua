--!nocheck
-- CourseBuilder.lua (ModuleScript)
-- Builds the shared Egg Retrieval course and community hub from primitive parts (no paid assets):
--   buildStatic(lane) : hub, cannon, dispenser, nests, guardians, safe gate, treadmill, hatchery
--   buildProps(lane)  : intentionally empty; there are no breakable crash targets in this mode.
-- Distances are studs forward of the cannon; lane-local forward is -Z.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local CrashLab = ReplicatedStorage:WaitForChild("CrashLab")
local Config = require(CrashLab:WaitForChild("Config"))
local LaunchMath = require(CrashLab:WaitForChild("LaunchMath"))
local Build = require(script.Parent.Build)
local ModelImport = require(script.Parent.ModelImport)
local AssetVisuals = require(script.Parent.AssetVisuals)

local C = Build.Colors
local CourseBuilder = {}

local function at(lane, x, y, d)
	return lane.cf * CFrame.new((lane.stationX or 0) + x, y, -d)
end

---------------------------------------------------------------------
-- Launcher and vending machine
---------------------------------------------------------------------
local function buildLauncher(root, worldLane, stationId, stationX)
	local lane = { cf = worldLane.cf, stationX = stationX }
	local L = Config.Launcher
	local launcher = Instance.new("Model")
	launcher.Name = "Launcher_" .. stationId
	launcher.Parent = root
	local solid = { CollisionGroup = "Launcher" }

	-- Static base and an approachable station sign: players choose by position, not a long settings menu.
	local plinth = Build.part(launcher, "Plinth", Vector3.new(16, 2, 16), at(lane, 0, 1, 0), C.Blue, Enum.Material.Metal, solid)
	Build.part(launcher, "PlinthTrim", Vector3.new(16.4, 0.4, 16.4), at(lane, 0, 1.9, 0), C.Yellow, Enum.Material.Metal, solid)
	local stationGui = Instance.new("BillboardGui")
	stationGui.Name = "CannonNameplate"
	stationGui.Size = UDim2.fromOffset(190, 44)
	stationGui.StudsOffset = Vector3.new(0, 6.5, 0)
	stationGui.MaxDistance = 90
	stationGui.AlwaysOnTop = false
	stationGui.Adornee = plinth
	stationGui.Parent = plinth
	local stationLabel = Instance.new("TextLabel")
	stationLabel.Name = "Status"
	stationLabel.Size = UDim2.fromScale(1, 1)
	stationLabel.BackgroundColor3 = Color3.fromRGB(31, 55, 48)
	stationLabel.BackgroundTransparency = 0.08
	stationLabel.TextColor3 = Color3.fromRGB(244, 255, 219)
	stationLabel.Text = string.upper(stationId) .. " CANNON  |  FREE"
	stationLabel.TextScaled = true
	stationLabel.Font = Enum.Font.GothamBlack
	stationLabel.Parent = stationGui
	local stationCorner = Instance.new("UICorner")
	stationCorner.CornerRadius = UDim.new(0, 8)
	stationCorner.Parent = stationLabel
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
	deck.Name = "ControlDeck_" .. stationId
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
	-- One shared dispenser sits behind the center cannon, not one copy at each station.
	if stationId == "center" then
	local dispenser = Instance.new("Model")
	dispenser.Name = "PetDispenser"
	local dispCF = at(worldLane, 46, 4.5, -25)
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
	end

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
	zone.Size = Vector3.new(24, 14, zoneD1 - zoneD0)
	zone.CFrame = at(lane, 0, 7, (zoneD0 + zoneD1) / 2)
	zone:SetAttribute("CannonId", stationId)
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
	ModelImport.attachLauncher(launcher, barrel)
	return {
		id = stationId,
		x = stationX,
		cf = lane.cf * CFrame.new(stationX, 0, 0),
		launcher = launcher,
		barrel = barrel,
		launcherUpgrades = lane.launcherUpgrades,
		zone = zone,
		statusLabel = stationLabel,
		queue = {},
	}
end

function CourseBuilder.aimLauncher(lane, yaw, pitch)
	if lane.barrel and lane.barrel.Parent then
		lane.barrel:PivotTo(LaunchMath.pivotCFrame(lane.launchCF or lane.cf, yaw, pitch))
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

-- Shared, visible camp cosmetics unlock as the group returns more eggs. These decorations are
-- server-built once per shared world; players contribute progress but cannot overwrite each other.
function CourseBuilder.updateCampDecorations(world, milestone)
	local root = world and world.static
	if not root then return end
	local folder = root:FindFirstChild("CommunityPennants")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "CommunityPennants"
		folder.Parent = root
	end
	folder:ClearAllChildren()
	folder:SetAttribute("Milestone", milestone)
	if milestone <= 0 then return end
	local palettes = {
		{ Color3.fromRGB(93, 207, 139), Color3.fromRGB(255, 211, 102) },
		{ Color3.fromRGB(91, 170, 237), Color3.fromRGB(250, 162, 116) },
		{ Color3.fromRGB(176, 122, 220), Color3.fromRGB(250, 215, 117) },
	}
	local palette = palettes[((milestone - 1) % #palettes) + 1]
	local count = math.min(5, 2 + milestone)
	for index = 1, count do
		local x = (index - (count + 1) / 2) * 5
		local poleCF = world.cf * CFrame.new(x, 4, 69)
		Build.part(folder, "CommunityFlagPole", Vector3.new(0.35, 8, 0.35), poleCF, Color3.fromRGB(111, 82, 54), Enum.Material.Wood, { CanCollide = false })
		local flag = Build.part(folder, "CommunityPennant", Vector3.new(3.4, 2.4, 0.18), poleCF * CFrame.new(1.65, 2.2, 0), index % 2 == 0 and palette[2] or palette[1], Enum.Material.Fabric, { CanCollide = false })
		flag:SetAttribute("CampStyle", milestone)
	end
end

---------------------------------------------------------------------
-- Static course
---------------------------------------------------------------------
function CourseBuilder.buildStatic(lane)
	-- Egg retrieval world: one shared expedition course with visible destinations.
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

	local function placePackVisual(parent, assetName, x, y, d, yaw)
		local origin = at(lane, x, y, d) * CFrame.Angles(0, math.rad(yaw or 0), 0)
		return AssetVisuals.place(parent, assetName, origin)
	end

	-- Optional models from the supplied asset pack add non-colliding scenery around
	-- the existing course. The world builder's route, hitboxes and physics stay authoritative.
	local assetScenery = Instance.new("Folder")
	assetScenery.Name = "ImportedAssetScenery"
	assetScenery.Parent = root
	for _, prop in ipairs({
		{ "RCL_Bush_Cover", -45, 0, 78, 0 },
		{ "RCL_Bush_Cover", 45, 0, 89, 180 },
		{ "RCL_Fern_Plant", -47, 0, 152, 0 },
		{ "RCL_Fern_Plant", 47, 0, 174, 180 },
		{ "RCL_Decor_GlowMushrooms", -43, 0, 184, 0 },
	}) do
		placePackVisual(assetScenery, prop[1], prop[2], prop[3], prop[4], prop[5])
	end

	-- A real, low-detail stone-and-timber courtyard frames the camp without closing the route to
	-- either nest. The front wall has a broad central passage; the rear wall has a spawn-side entry.
	-- Side walls sit outside the useful landing corridors, so they define the world rather than
	-- becoming obstacles in play. Eight wall panels plus simple caps/piers stay inexpensive per lane.
	local courtyard = Instance.new("Model")
	courtyard.Name = "CourtyardWalls"
	courtyard.Parent = root
	local wallStone = Color3.fromRGB(101, 115, 104)
	local wallTimber = Color3.fromRGB(153, 103, 61)
	local wallHeight = 11
	local wallCenterY = 5
	local wallPanels = {
		-- Side walls run between the front and rear edges; d=0 centers their 138-stud length.
		-- Using d=-69 here shifted them entirely behind the camp and left the playable courtyard open.
		{ "WestWall", 3.2, 138, -63, 0 },
		{ "EastWall", 3.2, 138, 63, 0 },
		{ "RearWallLeft", 50, 3.2, -39, -69 },
		{ "RearWallRight", 50, 3.2, 39, -69 },
		{ "FrontWallLeft", 39, 3.2, -44.5, 69 },
		{ "FrontWallRight", 39, 3.2, 44.5, 69 },
	}
	for _, panel in ipairs(wallPanels) do
		local name, sx, sz, x, d = table.unpack(panel)
		local wallCF = at(lane, x, wallCenterY, d)
		local wall = worldPart(courtyard, name, Vector3.new(sx, wallHeight, sz), wallCF, wallStone, Enum.Material.Slate)
		wall:SetAttribute("Boundary", true)
		local cap = worldPart(courtyard, "TimberWallCap", Vector3.new(sx + 0.9, 0.7, sz + 0.9), wallCF * CFrame.new(0, wallHeight / 2 + 0.35, 0), wallTimber, Enum.Material.WoodPlanks, false)
		cap:SetAttribute("BoundaryTrim", true)
	end
	-- Broad corner piers make the wall line legible from the spawn and give the camp a finished edge.
	for _, pier in ipairs({
		{ -63, -69 }, { -63, 0 }, { -63, 69 }, { 63, -69 }, { 63, 0 }, { 63, 69 },
		{ -64, -69 }, { -14, -69 }, { 14, -69 }, { 64, -69 },
		{ -64, 69 }, { -25, 69 }, { 25, 69 }, { 64, 69 },
	}) do
		local block = worldPart(courtyard, "StoneWallPier", Vector3.new(4.2, wallHeight + 1, 4.2), at(lane, pier[1], wallCenterY, pier[2]), Color3.fromRGB(96, 105, 96), Enum.Material.Slate)
		block:SetAttribute("Boundary", true)
	end
	-- Warm threshold lamps mark both openings. They are decorative, non-colliding and shadowless.
	for _, point in ipairs({ { -14, -69 }, { 14, -69 }, { -25, 69 }, { 25, 69 } }) do
		local post = worldPart(courtyard, "GateLampPost", Vector3.new(0.65, 4.5, 0.65), at(lane, point[1], 2.25, point[2]), wallTimber, Enum.Material.Wood, false)
		post.CastShadow = false
		local lamp = Build.ball(courtyard, "GateLamp", 1.1, at(lane, point[1], 4.9, point[2]), Color3.fromRGB(255, 194, 112), Enum.Material.Neon, Build.decor())
		lamp.CastShadow = false
	end
	worldPart(courtyard, "CampEntryArch", Vector3.new(53, 1.5, 2.6), at(lane, 0, 13, 69), wallTimber, Enum.Material.WoodPlanks, false)
	worldPart(courtyard, "CampBackArch", Vector3.new(30, 1.5, 2.6), at(lane, 0, 12.5, -69), wallTimber, Enum.Material.WoodPlanks, false)
	local runSign = worldPart(courtyard, "RunTrailSign", Vector3.new(26, 2.4, 0.45), at(lane, 0, 10.9, 69), Color3.fromRGB(31, 74, 50), Enum.Material.Wood, false)
	Build.surfaceText(runSign, Enum.NormalId.Front, "RUN TRAIL  |  NESTS AHEAD", 25, Color3.fromRGB(241, 255, 220), Enum.Font.GothamBlack)
	local campSign = worldPart(courtyard, "SafeCampSign", Vector3.new(20, 2.2, 0.45), at(lane, 0, 10.4, -69), Color3.fromRGB(32, 63, 55), Enum.Material.Wood, false)
	Build.surfaceText(campSign, Enum.NormalId.Front, "SAFE CAMP", 25, Color3.fromRGB(240, 255, 223), Enum.Font.GothamBlack)

	-- One continuous floor avoids equal-height overlapping pads (which z-fight and look like
	-- disconnected floating rectangles). Region identity comes from landmarks and route dressing.
	-- The floor spans spawn, both nest clearings, the route detour and the far landing margin.
	local groundMinD, groundMaxD = -86, Config.Course.endD + Config.Run.boundsMargin + 2
	local worldGround = worldPart(root, "WorldGround", Vector3.new(180, 2, groundMaxD - groundMinD), at(lane, 0, -1, (groundMinD + groundMaxD) / 2), Color3.fromRGB(105, 169, 88), Enum.Material.Grass)
	worldGround:SetAttribute("Region", "Shared Expedition Course")
	worldGround:SetAttribute("WorldBounds", string.format("x=-90..90,d=%d..%d", groundMinD, groundMaxD))
	worldGround:SetAttribute("PlayableLandingBounds", string.format("x=-80..80,d=20..%d", Config.Course.endD + 2))

	-- A continuous, collision-solid outer wall gives the playable course a clear footprint and
	-- stops players from walking off the edges. The wall sits outside all authored landing bounds,
	-- tree crowns, and the safe-route turn; the inner courtyard remains the camp's second boundary.
	local boundary = Instance.new("Folder")
	boundary.Name = "CourseBoundaryWalls"
	boundary.Parent = root
	local boundaryX, boundaryMinD, boundaryMaxD = 88, groundMinD + 1, groundMaxD - 1
	local boundaryCenterD = (boundaryMinD + boundaryMaxD) / 2
	local boundaryLength = boundaryMaxD - boundaryMinD
	local boundaryY, boundaryHeight, boundaryThickness = 9, 18, 3
	local hasPackWalls = AssetVisuals.available("RCL_Hub_PaddedWall_16x10")
	for _, side in ipairs({ -1, 1 }) do
		local x = side * boundaryX
		local wall = worldPart(boundary, side < 0 and "WestBoundaryWall" or "EastBoundaryWall", Vector3.new(boundaryThickness, boundaryHeight, boundaryLength), at(lane, x, boundaryY, boundaryCenterD), Color3.fromRGB(86, 101, 94), Enum.Material.Slate)
		wall:SetAttribute("Boundary", true)
		if hasPackWalls then
			wall.Transparency = 1 -- imported padded panels provide the wall skin; this part stays as the invisible collision shell.
			local d = boundaryMinD + 8
			while d < boundaryMaxD - 8 do
				for _, rowY in ipairs({ 0, 9.5 }) do
					placePackVisual(boundary, "RCL_Hub_PaddedWall_16x10", x, rowY, d, 90)
				end
				d += 16
			end
			for _, rowY in ipairs({ 0, 9.5 }) do
				placePackVisual(boundary, "RCL_Hub_PaddedWall_16x10", x, rowY, boundaryMaxD - 8, 90)
			end
		end
		worldPart(boundary, "BoundaryTimberCap", Vector3.new(boundaryThickness + 0.8, 0.8, boundaryLength + 1), at(lane, x, boundaryY + boundaryHeight / 2 + 0.4, boundaryCenterD), Color3.fromRGB(137, 97, 60), Enum.Material.WoodPlanks, false)
	end
	for _, d in ipairs({ boundaryMinD, boundaryMaxD }) do
		local wall = worldPart(boundary, d < 0 and "SpawnEndBoundaryWall" or "NestEndBoundaryWall", Vector3.new(boundaryX * 2, boundaryHeight, boundaryThickness), at(lane, 0, boundaryY, d), Color3.fromRGB(86, 101, 94), Enum.Material.Slate)
		wall:SetAttribute("Boundary", true)
		if hasPackWalls then
			wall.Transparency = 1
			for x = -boundaryX + 8, boundaryX - 8, 16 do
				for _, rowY in ipairs({ 0, 9.5 }) do
					placePackVisual(boundary, "RCL_Hub_PaddedWall_16x10", x, rowY, d, 0)
				end
			end
		end
		worldPart(boundary, "BoundaryTimberCap", Vector3.new(boundaryX * 2 + 1, 0.8, boundaryThickness + 0.8), at(lane, 0, boundaryY + boundaryHeight / 2 + 0.4, d), Color3.fromRGB(137, 97, 60), Enum.Material.WoodPlanks, false)
	end
	for _, x in ipairs({ -boundaryX, boundaryX }) do
		for _, d in ipairs({ boundaryMinD, -25, 35, 95, 155, boundaryMaxD }) do
			local pier = worldPart(boundary, "BoundaryPier", Vector3.new(4.5, boundaryHeight + 1.5, 4.5), at(lane, x, boundaryY, d), Color3.fromRGB(97, 111, 103), Enum.Material.Slate)
			pier:SetAttribute("Boundary", true)
			local lantern = Build.ball(boundary, "BoundaryLantern", 0.95, at(lane, x, boundaryY + boundaryHeight / 2 + 1.7, d), Color3.fromRGB(113, 226, 172), Enum.Material.Neon, Build.decor())
			lantern.Size = Vector3.new(1.1, 1.25, 1.1)
			lantern.CastShadow = false
		end
	end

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

	-- Use the supplied launch-lane modules along the same cannon-to-nest axis. They are render-only
	-- and sit over the continuous ground; the existing course remains the collision authority.
	if AssetVisuals.available("RCL_Lane_FloorSection_16x16") then
		for d = 24, 184, 16 do
			placePackVisual(assetScenery, "RCL_Lane_FloorSection_16x16", 0, 0, d, 0)
			for _, side in ipairs({ -1, 1 }) do
				placePackVisual(assetScenery, "RCL_Lane_SideRail_16", side * 9.4, 0, d, 0)
			end
		end
		for _, d in ipairs({ 40, 88, 136, 184 }) do
			placePackVisual(assetScenery, "RCL_Lane_Chevron_Floor", 0, 0.05, d, 0)
		end
		for _, marker in ipairs({ { "RCL_Lane_DistanceMarker_25", 25 }, { "RCL_Lane_DistanceMarker_50", 50 }, { "RCL_Lane_DistanceMarker_100", 100 }, { "RCL_Lane_DistanceMarker_150", 150 } }) do
			for _, side in ipairs({ -1, 1 }) do
				placePackVisual(assetScenery, marker[1], side * 12.4, 0, marker[2], 0)
			end
		end
	end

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
	for treeIndex, tree in ipairs({
		{ -58, 38, 18 }, { 58, 34, 20 }, { -62, 76, 24 }, { 62, 78, 20 },
		{ -58, 112, 22 }, { 59, 119, 25 }, { -61, 152, 26 }, { 70, 160, 24 },
		{ -45, 198, 21 }, { 60, 203, 26 }, { -70, 55, 17 }, { 74, 95, 18 },
	}) do
		local x, d, h = tree[1], tree[2], tree[3]
		local treeAsset = treeIndex % 3 == 0 and "RCL_Tree_Round" or "RCL_Tree_Pine"
		local importedTree = AssetVisuals.place(assetScenery, treeAsset, at(lane, x, 0, d))
		if not importedTree then
			Build.upright(root, "PineTrunk", h, 2.4, at(lane, x, h / 2, d), Color3.fromRGB(92, 64, 43), Enum.Material.Wood, Build.decor())
			for tier = 1, 3 do
				local crown = Build.ball(root, "PineCrown", 1, at(lane, x, h * (0.52 + tier * 0.19), d), tier == 2 and Color3.fromRGB(50, 107, 68) or Color3.fromRGB(63, 129, 76), Enum.Material.Grass, Build.decor())
				crown.Size = Vector3.new(7.5 - tier * 0.8, 7.5 - tier * 0.8, 7.5 - tier * 0.8)
			end
		end
	end
	for rockIndex, rock in ipairs({ { -36, 62 }, { 38, 64 }, { -42, 137 }, { 52, 132 }, { -43, 177 }, { 56, 184 } }) do
		local rockAsset = rockIndex % 3 == 1 and "RCL_Rock_Large" or "RCL_Rock_Medium"
		local importedRock = AssetVisuals.place(assetScenery, rockAsset, at(lane, rock[1], 0, rock[2]))
		if not importedRock then
			local boulder = Build.ball(root, "RidgeBoulder", 1, at(lane, rock[1], 2.2, rock[2]), Color3.fromRGB(103, 97, 83), Enum.Material.Slate, Build.decor())
			boulder.Size = Vector3.new(8, 4.5, 6)
		end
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
	worldPart(root, "TreadmillStoneFoundation", Vector3.new(20, 0.8, 15), at(lane, -47, 0.15, -25), Color3.fromRGB(94, 91, 80), Enum.Material.Slate)
	worldPart(root, "DispenserStoneFoundation", Vector3.new(18, 0.8, 16), at(lane, 46, 0.15, -25), Color3.fromRGB(94, 91, 80), Enum.Material.Slate)
	worldPart(root, "HatcheryStoneFoundation", Vector3.new(34, 0.8, 22), at(lane, 17, 0.15, -61), Color3.fromRGB(94, 91, 80), Enum.Material.Slate)
	for _, point in ipairs({ { -48, -28 }, { 48, -28 }, { -48, 18 }, { 48, 18 } }) do
		Build.upright(root, "CampLanternPost", 5.5, 0.7, at(lane, point[1], 2.75, point[2]), Color3.fromRGB(91, 70, 50), Enum.Material.Wood, Build.decor())
		local lamp = Build.ball(root, "WarmCampLantern", 1.2, at(lane, point[1], 5.8, point[2]), Color3.fromRGB(255, 202, 115), Enum.Material.Neon, Build.decor())
		lamp.Size = Vector3.new(1.2, 1.5, 1.2)
	end

	-- A little lived-in camp corner, set off the cannon approach. The fire and stump seats add a
	-- warm focal point so the hub reads as a place to return to, not only a row of service prompts.
	local fireX, fireD = -43, 39
	local fireBase = Build.ball(root, "CampfireAshBed", 1, at(lane, fireX, 0.18, fireD), Color3.fromRGB(60, 54, 46), Enum.Material.Slate, Build.decor())
	fireBase.Size = Vector3.new(7.4, 0.38, 7.4)
	for stoneIndex = 1, 9 do
		local angle = stoneIndex / 9 * math.pi * 2
		local stone = Build.ball(root, "CampfireRingStone", 1, at(lane, fireX + math.cos(angle) * 2.8, 0.58, fireD + math.sin(angle) * 2.8), Color3.fromRGB(117, 111, 94), Enum.Material.Slate, Build.decor())
		stone.Size = Vector3.new(1.45, 0.9, 1.25)
	end
	worldPart(root, "CampfireLog", Vector3.new(3.2, 0.48, 0.58), at(lane, fireX, 0.63, fireD) * CFrame.Angles(0, math.rad(36), 0), Color3.fromRGB(111, 70, 43), Enum.Material.Wood, false)
	worldPart(root, "CampfireLog", Vector3.new(3.2, 0.48, 0.58), at(lane, fireX, 0.72, fireD) * CFrame.Angles(0, math.rad(-36), 0), Color3.fromRGB(135, 82, 47), Enum.Material.Wood, false)
	local flame = Build.ball(root, "CampfireGlow", 1, at(lane, fireX, 1.55, fireD), Color3.fromRGB(255, 125, 42), Enum.Material.Neon, Build.decor())
	flame.Size = Vector3.new(1.5, 2.1, 1.5)
	local flameCore = Build.ball(root, "CampfireCore", 1, at(lane, fireX, 1.25, fireD), Color3.fromRGB(255, 226, 114), Enum.Material.Neon, Build.decor())
	flameCore.Size = Vector3.new(0.9, 1.45, 0.9)
	local fireLight = Instance.new("PointLight")
	fireLight.Name = "CampfireLight"
	fireLight.Color = Color3.fromRGB(255, 165, 88)
	fireLight.Brightness = 1.2
	fireLight.Range = 18
	fireLight.Shadows = false
	fireLight.Parent = flameCore
	TweenService:Create(flame, TweenInfo.new(0.62, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), {
		Size = Vector3.new(1.35, 2.45, 1.35),
		CFrame = flame.CFrame * CFrame.new(0, 0.12, 0),
	}):Play()
	TweenService:Create(flameCore, TweenInfo.new(0.48, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), {
		Size = Vector3.new(1.05, 1.2, 1.05),
		CFrame = flameCore.CFrame * CFrame.new(0, 0.08, 0),
	}):Play()
	TweenService:Create(fireLight, TweenInfo.new(0.7, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), {
		Brightness = 1.55,
	}):Play()
	for _, seat in ipairs({ { -49, 39 }, { -37, 31 }, { -36, 47 } }) do
		Build.upright(root, "CampStumpSeat", 1.4, 1.55, at(lane, seat[1], 0.7, seat[2]), Color3.fromRGB(123, 83, 50), Enum.Material.Wood, Build.decor())
		local seatTop = Build.upright(root, "CampStumpTop", 0.2, 1.65, at(lane, seat[1], 1.43, seat[2]), Color3.fromRGB(174, 124, 74), Enum.Material.Wood, Build.decor())
		seatTop.CastShadow = false
	end

	lane.stations = {}
	for _, stationSpec in ipairs(Config.Cannons.stations) do
		lane.stations[stationSpec.id] = buildLauncher(root, lane, stationSpec.id, stationSpec.x)
	end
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
			-- The red lane is a narrow near-direct sprint past the Skyline guardian. The green outer
			-- fork moves laterally around the guardian, then follows the far-right edge back to camp.
			-- Both the parts and the server's route classifier are generated from Config.ReturnRoutes.
			local routeParts = {}
			for routeId, route in pairs(Config.ReturnRoutes) do
				if routeId == "risky" or routeId == "safe" then
					for _, segment in ipairs(route.segments) do
						local color = routeId == "risky" and Color3.fromRGB(221, 111, 68) or Color3.fromRGB(94, 190, 146)
						local part = worldPart(root, segment.name, Vector3.new(segment.sizeX, 0.35, segment.sizeD), at(lane, segment.x, 0.35, segment.d) * CFrame.Angles(0, math.rad(segment.yaw or 0), 0), color, Enum.Material.WoodPlanks, true)
						part:SetAttribute("ReturnRoute", routeId)
						if (routeId == "risky" and AssetVisuals.available("RCL_Route_Inner_Path_6x16")) or (routeId == "safe" and AssetVisuals.available("RCL_Route_Outer_Boardwalk_12x24_Rails")) then
							part.Transparency = 1 -- keep the authored walk/collision footprint; show the imported route skin.
						end
						routeParts[segment.name] = part
					end
				end
			end
			lane.returnRouteParts = routeParts
			-- Match the pack's route language to the existing server-classified footprints: narrow
			-- stone stepping path + hazard markers for the risky shortcut, railed boardwalk + corner
			-- pieces for the safer detour. Imported pieces are non-colliding; route physics stay here.
			if AssetVisuals.available("RCL_Route_Inner_Path_6x16") then
				for d = 166, -26, -16 do
					placePackVisual(assetScenery, "RCL_Route_Inner_Path_6x16", 17.5, 0, d, 0)
				end
				for _, d in ipairs({ 142, 102, 62, 22 }) do
					placePackVisual(assetScenery, "RCL_Route_Inner_HazardMarker_Cone", 12, 0, d, 0)
					placePackVisual(assetScenery, "RCL_Route_Inner_HazardMarker_Triangle", 23, 0, d, 0)
				end
			end
			if AssetVisuals.available("RCL_Route_Outer_Boardwalk_12x24_Rails") then
				for d = 154, -6, -24 do
					placePackVisual(assetScenery, "RCL_Route_Outer_Boardwalk_12x24_Rails", 36, 0, d, 0)
				end
				placePackVisual(assetScenery, "RCL_Route_Outer_Boardwalk_Corner_12x12", 31, 0, 154, 0)
				placePackVisual(assetScenery, "RCL_Route_Outer_Boardwalk_Corner_12x12", 31, 0, -10, -30.7)
				for _, d in ipairs({ 136, 64, 4 }) do
					placePackVisual(assetScenery, "RCL_Route_Outer_CoverPost", 29.5, 0, d, 0)
					placePackVisual(assetScenery, "RCL_Route_Outer_CoverPost", 42.5, 0, d, 0)
				end
			end
			local riskySign = worldPart(root, "RiskyRouteSign", Vector3.new(10, 3.4, 0.4), at(lane, 8, 2, 168), Color3.fromRGB(117, 52, 35), Enum.Material.SmoothPlastic, false)
			Build.surfaceText(riskySign, Enum.NormalId.Front, "SHORT / RISKY\nGUARDIAN RUNS FASTER", 18, Color3.fromRGB(255, 224, 160), Enum.Font.GothamBold)
			local safeSign = worldPart(root, "SafeRouteSign", Vector3.new(10, 3.4, 0.4), at(lane, 37, 2, 168), Color3.fromRGB(35, 110, 76), Enum.Material.SmoothPlastic, false)
			Build.surfaceText(safeSign, Enum.NormalId.Front, "LONGER / SAFER\nGUARDIAN LOSES TRAIL", 18, Color3.fromRGB(220, 255, 220), Enum.Font.GothamBold)
			-- Optional green trail lamps mark the existing safe return fork; they are visual-only.
			placePackVisual(assetScenery, "RCL_Route_Outer_LanternMarker", 31, 0, 151, 0)
			placePackVisual(assetScenery, "RCL_Route_Outer_LanternMarker", 37, 0, 82, 0)
		end
		local ringColor = id == "starter" and Color3.fromRGB(78, 118, 78) or (id == "bramble" and Color3.fromRGB(138, 99, 59) or Color3.fromRGB(76, 155, 160))
		local platform = worldPart(nest, "NestRing", Vector3.new(spec.radius * 2, 0.5, spec.radius * 2), center * CFrame.new(0, 0.35, 0), ringColor, Enum.Material.Slate)
		platform.Shape = Enum.PartType.Cylinder
		platform.CFrame = platform.CFrame * CFrame.Angles(0, 0, math.rad(90))
		local nestRingAsset = ({
			starter = "RCL_Nest_Twig_Ring",
			bramble = "RCL_Nest_Stone_Ring",
			farther = "RCL_Nest_Moss_Bowl",
		})[id]
		local importedNestRing = AssetVisuals.place(nest, nestRingAsset, center * CFrame.new(0, 0.6, 0))
		if importedNestRing then
			-- Keep the original collidable disk as the nest landing surface, but let the authored ring show.
			platform.Transparency = 1
		end
		if id == "starter" then
			placePackVisual(nest, "RCL_Nest_Log_Hollow", spec.x - 15, 0, spec.d + 5, 90)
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
		elseif id == "bramble" then
			local halo = worldPart(nest, "BrambleEggHalo", Vector3.new(spec.radius * 2 + 1, 0.12, spec.radius * 2 + 1), center * CFrame.new(0, 0.68, 0), Color3.fromRGB(255, 190, 91), Enum.Material.Neon, false)
			halo.Shape = Enum.PartType.Cylinder
			halo.CFrame = halo.CFrame * CFrame.Angles(0, 0, math.rad(90))
			halo.Transparency = 0.78
			for thorn = 1, 5 do
				local angle = thorn * math.pi * 2 / 5
				local spike = worldPart(nest, "BrambleThorn", Vector3.new(1.2, 3.8, 1.2), center * CFrame.new(math.cos(angle) * (spec.radius + 2), 1.8, math.sin(angle) * (spec.radius + 2)) * CFrame.Angles(0, 0, math.rad((thorn % 2 == 0) and 12 or -12)), Color3.fromRGB(119, 91, 55), Enum.Material.Wood, false)
				spike:SetAttribute("LandmarkIndex", thorn)
			end
		else
			-- A cool, faint halo and three glassy standing stones give the farther reward its own
			-- distant silhouette. All accents sit outside the landing circle and remain non-colliding.
			local halo = worldPart(nest, "SkylineEggHalo", Vector3.new(spec.radius * 2 + 1, 0.12, spec.radius * 2 + 1), center * CFrame.new(0, 0.68, 0), Color3.fromRGB(112, 231, 255), Enum.Material.Neon, false)
			halo.Shape = Enum.PartType.Cylinder
			halo.CFrame = halo.CFrame * CFrame.Angles(0, 0, math.rad(90))
			halo.Transparency = 0.88
			for shardIndex, shard in ipairs({ { -21, 0, -0.18 }, { 21, 0, 0.18 }, { 0, 21, -0.12 } }) do
				local shardCF = center * CFrame.new(shard[1], 2.6, shard[2]) * CFrame.Angles(0, shard[3], shard[3] * 0.5)
				local crystal = worldPart(nest, "SkyglassShard", Vector3.new(1.5, 5.2, 1.5), shardCF, Color3.fromRGB(87, 183, 190), Enum.Material.Glass, false)
				crystal.Transparency = 0.28
				crystal.CastShadow = false
				crystal:SetAttribute("LandmarkIndex", shardIndex)
			end
		end
		local eggColor = id == "starter" and Color3.fromRGB(143, 220, 131) or (id == "bramble" and Color3.fromRGB(246, 179, 92) or Color3.fromRGB(123, 207, 233))
		-- Eggs should read as crafted shells, not bare neon spheres. The halo keeps them easy to
		-- spot at range; the matte shell and small raised flecks give the close-up a real model read.
		local egg = worldPart(nest, "Egg", Vector3.new(5, 6, 4.5), center * CFrame.new(0, 3.5, 0), eggColor, Enum.Material.SmoothPlastic, false)
		egg.Shape = Enum.PartType.Ball
		egg:SetAttribute("NestId", id)
		local eggAssetName = ({
			starter = "RCL_Egg_MossyPatch",
			bramble = "RCL_Egg_BrassStitched",
			farther = "RCL_Egg_GlowRibbed",
		})[id]
		local importedEgg = AssetVisuals.place(nest, eggAssetName, center * CFrame.new(0, 0.6, 0))
		if importedEgg then
			-- The invisible anchor retains the existing pickup prompt and server-owned egg state.
			egg.Transparency = 1
			egg.CastShadow = false
		end
		local eggFleckColor = id == "starter" and Color3.fromRGB(255, 226, 135) or (id == "bramble" and Color3.fromRGB(255, 237, 191) or Color3.fromRGB(220, 245, 255))
		local eggDetails = {}
		for detailIndex, detail in ipairs({
			{ -0.82, 0.82, -2.13, 0.62 },
			{ 0.72, 0.46, -2.22, 0.48 },
			{ -0.25, -0.58, -2.29, 0.54 },
			{ 0.91, -0.60, -2.12, 0.36 },
		}) do
			local fleck = Build.ball(nest, "EggShellFleck", 1, egg.CFrame * CFrame.new(detail[1], detail[2], detail[3]), eggFleckColor, Enum.Material.SmoothPlastic, Build.decor())
			fleck.Name = "EggShellFleck_" .. detailIndex
			fleck.Size = Vector3.new(detail[4], detail[4] * 0.72, 0.16)
			if importedEgg then fleck.Transparency = 1 end
			table.insert(eggDetails, fleck)
		end
		local prompt = addPrompt(egg, "Pick Up", spec.eggName, 0.25)
		prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
		prompt.MaxActivationDistance = 14
		local pickupHint = Instance.new("BillboardGui")
		pickupHint.Name = "EggPickupHint"
		pickupHint.Size = UDim2.fromOffset(190, 48)
		pickupHint.StudsOffset = Vector3.new(0, 5.1, 0)
		-- Keep the hint local to the actual approach; distant nests otherwise stack duplicate
		-- labels with the ballistic landing tag in the aiming camera.
		pickupHint.AlwaysOnTop = false
		pickupHint.MaxDistance = 32
		pickupHint.Parent = egg
		local pickupLabel = Instance.new("TextLabel")
		pickupLabel.Name = "Hint"
		pickupLabel.Size = UDim2.fromScale(1, 1)
		pickupLabel.BackgroundColor3 = Color3.fromRGB(25, 48, 39)
		pickupLabel.BackgroundTransparency = 0.08
		pickupLabel.Text = string.upper(spec.eggName) .. " | PICK UP"
		pickupLabel.TextColor3 = Color3.fromRGB(246, 255, 220)
		pickupLabel.TextStrokeTransparency = 0.65
		pickupLabel.TextScaled = true
		pickupLabel.Font = Enum.Font.GothamBlack
		pickupLabel.Parent = pickupHint
		local hintCorner = Instance.new("UICorner")
		hintCorner.CornerRadius = UDim.new(0, 10)
		hintCorner.Parent = pickupLabel
		local guardian = Instance.new("Model")
		guardian.Name = "Guardian_" .. id
		guardian:SetAttribute("NestId", id)
		guardian.Parent = root
		local guardianD = spec.d + 16
		placePackVisual(assetScenery, "RCL_Guardian_ZoneMarker_Ring", spec.x, 0, guardianD, 0)
		placePackVisual(assetScenery, "RCL_Guardian_PerchRock", spec.x + 11, 0, guardianD + 2, -10)
		for _, side in ipairs({ -1, 1 }) do
			placePackVisual(assetScenery, "RCL_Guardian_LanternPost", spec.x + side * 8, 0, guardianD + 5, 0)
		end
		-- Each nest has its own chunky, toy-like guardian silhouette. These decorative
		-- face/limb details move with the guardian model; the original chase timing and hitbox stay put.
		local guardianNames = { starter = "MOSS BEAR", bramble = "BRAMBLE FOX", farther = "SKY OWL" }
		local guardianPalette = {
			starter = { body = Color3.fromRGB(157, 103, 64), head = Color3.fromRGB(184, 127, 78), muzzle = Color3.fromRGB(247, 215, 163), accent = Color3.fromRGB(111, 190, 88) },
			bramble = { body = Color3.fromRGB(216, 115, 57), head = Color3.fromRGB(245, 157, 73), muzzle = Color3.fromRGB(255, 225, 173), accent = Color3.fromRGB(111, 71, 47) },
			farther = { body = Color3.fromRGB(82, 157, 202), head = Color3.fromRGB(122, 198, 225), muzzle = Color3.fromRGB(255, 206, 84), accent = Color3.fromRGB(101, 94, 175) },
		}
		local palette = guardianPalette[id] or guardianPalette.starter
		local body = worldPart(guardian, "Body", Vector3.new(4.8, 4.6, 3.6), center * CFrame.new(0, 3, -9), palette.body, Enum.Material.SmoothPlastic, false)
		body.Shape = Enum.PartType.Ball
		body.CanTouch, body.CanQuery = false, false
		guardian.PrimaryPart = body
		local head = Build.ball(guardian, "GuardianHead", 1, body.CFrame * CFrame.new(0, 1.85, -1.05), palette.head, Enum.Material.SmoothPlastic, Build.decor())
		head.Size = Vector3.new(3.5, 3.0, 2.5)
		local belly = Build.ball(guardian, "GuardianBelly", 1, body.CFrame * CFrame.new(0, -0.55, -1.62), palette.muzzle, Enum.Material.SmoothPlastic, Build.decor())
		belly.Size = Vector3.new(2.6, 2.4, 0.5)
		for _, side in ipairs({ -1, 1 }) do
			local arm = Build.ball(guardian, "GuardianPaw", 1, body.CFrame * CFrame.new(side * 2.15, -0.15, -0.45), palette.head, Enum.Material.SmoothPlastic, Build.decor())
			arm.Size = Vector3.new(1.25, 1.9, 1.35)
			local foot = Build.ball(guardian, "GuardianFoot", 1, body.CFrame * CFrame.new(side * 1.15, -2.0, -0.3), palette.accent, Enum.Material.SmoothPlastic, Build.decor())
			foot.Size = Vector3.new(1.4, 0.75, 1.35)
			local eyeWhite = Build.ball(guardian, "GuardianEyeWhite", 1, body.CFrame * CFrame.new(side * 0.72, 2.0, -2.05), Color3.fromRGB(255, 247, 220), Enum.Material.SmoothPlastic, Build.decor())
			eyeWhite.Size = Vector3.new(0.72, 0.82, 0.3)
			local iris = Build.ball(guardian, "AmberEye", 1, body.CFrame * CFrame.new(side * 0.72, 1.98, -2.25), Color3.fromRGB(255, 194, 63), Enum.Material.Neon, Build.decor())
			iris.Size = Vector3.new(0.42, 0.52, 0.18)
			local pupil = Build.ball(guardian, "GuardianPupil", 1, body.CFrame * CFrame.new(side * 0.72, 1.97, -2.36), Color3.fromRGB(35, 31, 28), Enum.Material.SmoothPlastic, Build.decor())
			pupil.Size = Vector3.new(0.19, 0.31, 0.1)
			local browColor = id == "farther" and Color3.fromRGB(59, 100, 142) or Color3.fromRGB(93, 56, 40)
			local brow = worldPart(guardian, "GuardianBrow", Vector3.new(1.05, 0.22, 0.24), body.CFrame * CFrame.new(side * 0.76, 2.58, -2.09) * CFrame.Angles(0, 0, side * math.rad(12)), browColor, Enum.Material.SmoothPlastic, false)
			brow.CanTouch, brow.CanQuery = false, false
		end
		local snout = Build.ball(guardian, "GuardianSnout", 1, body.CFrame * CFrame.new(0, 1.05, -2.12), palette.muzzle, Enum.Material.SmoothPlastic, Build.decor())
		snout.Size = Vector3.new(1.55, 0.92, 0.72)
		local nose = Build.ball(guardian, "GuardianNose", 1, body.CFrame * CFrame.new(0, 1.28, -2.54), id == "farther" and Color3.fromRGB(255, 154, 50) or Color3.fromRGB(74, 46, 40), Enum.Material.SmoothPlastic, Build.decor())
		nose.Size = Vector3.new(0.38, 0.26, 0.18)
		local tail = Build.ball(guardian, "GuardianTail", 1, body.CFrame * CFrame.new(0, -0.05, 1.95), palette.accent, Enum.Material.SmoothPlastic, Build.decor())
		tail.Size = id == "bramble" and Vector3.new(1.25, 1.2, 2.2) or Vector3.new(0.9, 0.9, 1.5)
		if id == "starter" then
			for _, side in ipairs({ -1, 1 }) do
				local ear = Build.ball(guardian, "BearEar", 1, body.CFrame * CFrame.new(side * 1.25, 3.0, -0.95), palette.body, Enum.Material.SmoothPlastic, Build.decor())
				ear.Size = Vector3.new(0.92, 0.95, 0.58)
				local inner = Build.ball(guardian, "BearEarInner", 1, body.CFrame * CFrame.new(side * 1.25, 3.0, -1.28), Color3.fromRGB(239, 158, 143), Enum.Material.SmoothPlastic, Build.decor())
				inner.Size = Vector3.new(0.42, 0.48, 0.14)
			end
			for tuft = -1, 1 do
				local leaf = Build.ball(guardian, "MossTuft", 1, body.CFrame * CFrame.new(tuft * 0.42, 3.05 + math.abs(tuft) * 0.12, -0.88), palette.accent, Enum.Material.SmoothPlastic, Build.decor())
				leaf.Size = Vector3.new(0.55, 0.8, 0.35)
			end
		elseif id == "bramble" then
			for _, side in ipairs({ -1, 1 }) do
				local ear = Build.ball(guardian, "FoxEar", 1, body.CFrame * CFrame.new(side * 1.12, 3.12, -0.88) * CFrame.Angles(0, 0, side * math.rad(15)), palette.body, Enum.Material.SmoothPlastic, Build.decor())
				ear.Size = Vector3.new(0.8, 1.55, 0.48)
				local inner = Build.ball(guardian, "FoxEarInner", 1, body.CFrame * CFrame.new(side * 1.12, 3.13, -1.15), Color3.fromRGB(255, 190, 145), Enum.Material.SmoothPlastic, Build.decor())
				inner.Size = Vector3.new(0.36, 0.92, 0.16)
			end
			local tailTip = Build.ball(guardian, "FoxTailTip", 1, body.CFrame * CFrame.new(0, 0.05, 2.85), palette.muzzle, Enum.Material.SmoothPlastic, Build.decor())
			tailTip.Size = Vector3.new(0.98, 0.92, 0.95)
		else
			for _, side in ipairs({ -1, 1 }) do
				local wing = Build.ball(guardian, "SkyOwlWing", 1, body.CFrame * CFrame.new(side * 2.35, 0.45, -0.15), palette.accent, Enum.Material.SmoothPlastic, Build.decor())
				wing.Size = Vector3.new(1.45, 2.75, 0.82)
				local feather = Build.ball(guardian, "SkyOwlFeather", 1, body.CFrame * CFrame.new(side * 2.43, -0.45, -0.6), Color3.fromRGB(144, 228, 246), Enum.Material.SmoothPlastic, Build.decor())
				feather.Size = Vector3.new(0.66, 1.2, 0.3)
				local tuft = Build.ball(guardian, "SkyOwlTuft", 1, body.CFrame * CFrame.new(side * 0.9, 3.0, -0.85), palette.accent, Enum.Material.SmoothPlastic, Build.decor())
				tuft.Size = Vector3.new(0.6, 1.15, 0.5)
			end
		end
		local nameGui = Instance.new("BillboardGui")
		nameGui.Name = "GuardianNameplate"
		nameGui.Size = UDim2.fromOffset(180, 34)
		nameGui.StudsOffset = Vector3.new(0, 4.4, 0)
		nameGui.MaxDistance = 85
		nameGui.AlwaysOnTop = false
		nameGui.Parent = body
		local nameText = Instance.new("TextLabel")
		nameText.Name = "Name"
		nameText.Size = UDim2.fromScale(1, 1)
		nameText.BackgroundColor3 = palette.body
		nameText.BackgroundTransparency = 0.05
		nameText.Text = guardianNames[id] or guardianNames.starter
		nameText.TextColor3 = Color3.fromRGB(255, 248, 218)
		nameText.TextStrokeColor3 = Color3.fromRGB(36, 36, 40)
		nameText.TextStrokeTransparency = 0.12
		nameText.TextScaled = true
		nameText.Font = Enum.Font.FredokaOne
		nameText.Parent = nameGui
		local nameCorner = Instance.new("UICorner")
		nameCorner.CornerRadius = UDim.new(0, 10)
		nameCorner.Parent = nameText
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
		Build.surfaceText(sign, Enum.NormalId.Front, string.format("%s | %s\nDIST %d ST | SAFE BANK +%d\nHATCHERY %d COINS/MIN\n%s RISK | %.1fs HEAD START", string.upper(spec.name), string.upper(spec.eggName), spec.d, spec.eggValue, spec.coinRate * 60, spec.danger, spec.alertDelay), 22, Color3.new(1,1,1), Enum.Font.GothamBold)
		local nestSignAsset = ({ starter = "RCL_Sign_Nest_Near", bramble = "RCL_Sign_Nest_Mid", farther = "RCL_Sign_Nest_Far" })[id]
		local importedNestSign = AssetVisuals.place(nest, nestSignAsset, at(lane, spec.x + spec.radius + 5, 0, spec.d + 1) * CFrame.Angles(0, math.rad(90), 0))
		if importedNestSign then
			sign.Transparency = 1
			for _, child in ipairs(sign:GetChildren()) do
				if child:IsA("SurfaceGui") then child.Enabled = false end
			end
		end
		lane.nests[id] = { model = nest, egg = egg, eggVisual = importedEgg, nestRingVisual = importedNestRing, eggDetails = eggDetails, prompt = prompt, pickupHint = pickupHint, guardian = guardian, alert = alertGui, spec = spec, available = true }
	end

	-- Safe return gate, treadmill, and incubator plot are part of the shared camp.
	-- The arch is the unmistakable end of the lantern route; its opening stays clear for a run-through.
	local gateRoute = Config.ReturnRoutes.gate
	for _, side in ipairs({ -1, 1 }) do
		worldPart(root, "GatePost", Vector3.new(1.4, 9, 1.4), at(lane, gateRoute.x + side * 6, 4.5, gateRoute.d), Color3.fromRGB(70, 176, 109), Enum.Material.Wood, false)
		local cap = worldPart(root, "GateLantern", Vector3.new(2.2, 2.2, 2.2), at(lane, gateRoute.x + side * 6, 10, gateRoute.d), Color3.fromRGB(91, 255, 158), Enum.Material.Neon, false)
		cap.Shape = Enum.PartType.Ball
	end
	local gateArch = worldPart(root, "GateArch", Vector3.new(14, 1.8, 1.4), at(lane, gateRoute.x, 9, gateRoute.d), Color3.fromRGB(91, 255, 158), Enum.Material.Wood, false)
	local importedGateArch = AssetVisuals.place(assetScenery, "RCL_SafeGate_Arch", at(lane, gateRoute.x, 0, gateRoute.d))
	if importedGateArch then
		gateArch.Transparency = 1
		for _, child in ipairs(root:GetChildren()) do
			if child.Name == "GatePost" or child.Name == "GateLantern" then
				if child:IsA("BasePart") then child.Transparency = 1 end
			end
		end
		placePackVisual(assetScenery, "RCL_SafeGate_BankPad_12x8", gateRoute.x, 0, gateRoute.d, 0)
		placePackVisual(assetScenery, "RCL_Route_GatePlaza_Tile_20x20", gateRoute.x, 0, gateRoute.d, 0)
	end
	local gate = worldPart(root, "SafeReturnGate", Vector3.new(12, 8, 1), at(lane, gateRoute.x, 4, gateRoute.d), Color3.fromRGB(66, 220, 155), Enum.Material.Neon, false)
	gate.Transparency = 1
	gate:SetAttribute("ExpeditionAction", "return")
	local gateSign = worldPart(root, "SafeReturnSign", Vector3.new(10, 2.2, 0.5), at(lane, gateRoute.x, 12, gateRoute.d), Color3.fromRGB(17, 67, 54), Enum.Material.Wood, false)
	Build.surfaceText(gateSign, Enum.NormalId.Front, "SAFE GATE", 28, Color3.fromRGB(225, 255, 235), Enum.Font.GothamBlack)
	addPrompt(gate, "Bank Egg", "GREEN SAFE GATE", 0)

	-- Training occupies a side bay to the player's left. The belt, rails and compact sign read as
	-- a treadmill instead of another generic flat pad.
	local treadmill = worldPart(root, "Treadmill", Vector3.new(14, 1, 9), at(lane, -47, 0.5, -25), Color3.fromRGB(46, 62, 80), Enum.Material.Metal)
	Build.surfaceText(treadmill, Enum.NormalId.Top, "TRAIN", 26, Color3.fromRGB(255, 255, 255), Enum.Font.GothamBold)
	for _, side in ipairs({ -1, 1 }) do
		worldPart(root, "TreadmillRail", Vector3.new(0.7, 2, 10), at(lane, -47 + side * 7, 1.5, -25), Color3.fromRGB(103, 120, 139), Enum.Material.Metal, false)
	end
	local trainSign = worldPart(root, "TrainingSign", Vector3.new(10, 2.2, 0.5), at(lane, -47, 4, -32), Color3.fromRGB(41, 61, 58), Enum.Material.Wood, false)
	Build.surfaceText(trainSign, Enum.NormalId.Front, "TRAINING", 24, Color3.fromRGB(236, 255, 228), Enum.Font.GothamBold)
	local treadmillGui = Instance.new("BillboardGui")
	treadmillGui.Name = "TreadmillStatus"
	treadmillGui.Size = UDim2.fromOffset(220, 44)
	treadmillGui.StudsOffset = Vector3.new(0, 5.5, 0)
	treadmillGui.MaxDistance = 32
	treadmillGui.Enabled = true
	treadmillGui.Parent = treadmill
	local treadmillLabel = Instance.new("TextLabel")
	treadmillLabel.Name = "Status"
	treadmillLabel.Size = UDim2.fromScale(1, 1)
	treadmillLabel.BackgroundColor3 = Color3.fromRGB(33, 57, 52)
	treadmillLabel.BackgroundTransparency = 0.12
	treadmillLabel.TextColor3 = Color3.fromRGB(244, 255, 230)
	treadmillLabel.TextScaled = true
	treadmillLabel.Font = Enum.Font.GothamBold
	treadmillLabel.Text = "TRAIN TO GET FASTER"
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
	-- Supplied hatchery props extend the existing interactive incubator rather than replacing its
	-- prompt/display or hatch state. Imported meshes are render-only and arranged around the plot.
	placePackVisual(assetScenery, "RCL_Hatchery_Incubator", hatchX + 6.5, 0, hatchD, 0)
	placePackVisual(assetScenery, "RCL_Hatchery_EggDisplayStand", hatchX - 12, 0, hatchD, 0)
	placePackVisual(assetScenery, "RCL_Hatchery_HeatLampRack", hatchX + 6.5, 0, hatchD - 7, 0)
	placePackVisual(assetScenery, "RCL_Hatchery_Workbench_8x3", hatchX + 10, 0, hatchD + 7, 180)
	placePackVisual(assetScenery, "RCL_Hatchery_NestBox_Warmer", hatchX - 10, 0, hatchD + 7, 0)
	local incubatorCF = at(lane, hatchX - 5, 3.05, hatchD)
	local incubator = worldPart(root, "Incubator", Vector3.new(7, 5, 6), incubatorCF, Color3.fromRGB(90, 196, 218), Enum.Material.Glass, false)
	incubator.Transparency = 0.58
	incubator:SetAttribute("ExpeditionAction", "hatchery")
	-- Give the glass pod a crafted silhouette: metal feet, slim corner rails, a bright crown and
	-- an egg-shaped sample suspended inside. All parts are non-colliding around the same prompt.
	worldPart(root, "IncubatorFoot", Vector3.new(9, 0.45, 8), at(lane, hatchX - 5, 0.72, hatchD), Color3.fromRGB(43, 77, 87), Enum.Material.Metal, false)
	worldPart(root, "IncubatorCrown", Vector3.new(8.1, 0.38, 7.1), incubatorCF * CFrame.new(0, 2.68, 0), Color3.fromRGB(72, 205, 218), Enum.Material.Metal, false)
	for _, side in ipairs({ -1, 1 }) do
		for _, front in ipairs({ -1, 1 }) do
			worldPart(root, "IncubatorFrame", Vector3.new(0.28, 4.8, 0.28), incubatorCF * CFrame.new(side * 3.35, 0, front * 2.85), Color3.fromRGB(41, 113, 128), Enum.Material.Metal, false)
		end
	end
	local sampleEgg = Build.ball(root, "IncubatorEggDisplay", 1, incubatorCF * CFrame.new(0, 0.1, -0.25), Color3.fromRGB(169, 235, 201), Enum.Material.SmoothPlastic, Build.decor())
	sampleEgg.Size = Vector3.new(2.15, 2.9, 1.75)
	local sampleHalo = Build.upright(root, "IncubatorEggHalo", 0.16, 3.5, incubatorCF * CFrame.new(0, -1.45, -0.15), Color3.fromRGB(98, 255, 214), Enum.Material.Neon, Build.decor())
	sampleHalo.Transparency = 0.18
	TweenService:Create(sampleEgg, TweenInfo.new(1.8, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), {
		CFrame = sampleEgg.CFrame * CFrame.new(0, 0.18, 0) * CFrame.Angles(0, math.rad(7), 0),
	}):Play()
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
	local collectorCF = at(lane, hatchX + 7, 1.5, hatchD)
	local coinCollector = worldPart(root, "CoinCollector", Vector3.new(5, 3, 5), collectorCF, Color3.fromRGB(205, 157, 62), Enum.Material.Metal, false)
	coinCollector:SetAttribute("ExpeditionAction", "collect")
	Build.surfaceText(coinCollector, Enum.NormalId.Front, "COINS", 24, Color3.fromRGB(255, 244, 210), Enum.Font.GothamBold)
	local coinBadge = Build.alongZ(root, "CoinCollectorBadge", 0.32, 2.1, collectorCF * CFrame.new(0, 0, -2.65), Color3.fromRGB(255, 219, 97), Enum.Material.Metal, Build.decor())
	Build.surfaceText(coinBadge, Enum.NormalId.Front, "C", 30, Color3.fromRGB(100, 70, 29), Enum.Font.GothamBlack)
	for index = 1, 3 do
		Build.alongZ(root, "CollectorCoinStack", 0.32, 0.9, collectorCF * CFrame.new(-1.5 + (index - 1) * 1.5, 1.66, -1.45), Color3.fromRGB(255, 220, 92), Enum.Material.Metal, Build.decor())
	end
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
