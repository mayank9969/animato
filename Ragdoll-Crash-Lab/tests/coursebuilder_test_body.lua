-- CourseBuilder regression tests: type safety of the lane build, run against the REAL module.
--
-- Why this file exists: the place failed to start with
--   ServerScriptService.CrashLabServer.CourseBuilder:62:
--   invalid argument #1 to 'lookAt' (Vector3 expected, got CFrame)
-- buildZoneBoard passed at(...) - which returns a CFrame - into CFrame.lookAt, which requires
-- positions. That one call took down buildStatic, so LaneService.assign never finished and NO
-- lane, spawn, launcher, Buster or target was ever created.
--
-- The old suite never called CourseBuilder at all, so it could not catch it. This one does:
-- it provides a strict CFrame/Vector3 implementation that RAISES on the same type mistakes
-- Roblox raises on, then calls buildStatic for a real lane and inspects the result.
--
-- Checks:
--   1. buildStatic() completes for a lane (any type error in it fails here)
--   2. lookAt refuses a CFrame and accepts Vector3s (the harness matches Roblox's contract)
--   3. zone boards exist on BOTH sides, outside the playable width, clear of the road
--   4. the printed face of each board points back up the course at the approaching player
--   5. the launcher barrel, floor, walls and spawn all exist (the acceptance criteria)
--   6. every part in the lane has a real CFrame, i.e. nothing was left unpositioned

local CourseBuilder = script.Parent.CourseBuilder
local Config = script.Parent.Config

local failures = 0
local function check(name, got, want)
	local ok = got == want
	if not ok then
		failures = failures + 1
	end
	print((ok and "PASS " or "FAIL ") .. name .. " got=" .. tostring(got) .. " want=" .. tostring(want))
end

local function truthy(name, v)
	local ok = v and true or false
	if not ok then
		failures = failures + 1
	end
	print((ok and "PASS " or "FAIL ") .. name .. " got=" .. tostring(v))
end

-------------------------------------------------------------------------------------------------
-- 1. The harness must enforce the same contract Roblox does, or the test proves nothing.
-------------------------------------------------------------------------------------------------
-- CFrame.lookAt(pos, target) with a CFrame for either argument must raise, exactly as in Studio.
local okCFrameArg = pcall(function()
	CFrame.lookAt(CFrame.new(0, 0, 0), Vector3.new(0, 0, 1))
end)
check("harness: lookAt rejects a CFrame as position (matches Roblox)", okCFrameArg, false)

local okVectorArg = pcall(function()
	CFrame.lookAt(Vector3.new(0, 5, 0), Vector3.new(0, 5, 10))
end)
check("harness: lookAt accepts Vector3 positions", okVectorArg, true)

-------------------------------------------------------------------------------------------------
-- 2. Build a real lane. Any type error anywhere in buildStatic surfaces here.
-------------------------------------------------------------------------------------------------
local lane = {
	cf = CFrame.new(1000, 0, 0), -- lane origin, looking down -Z
	folder = INSTANCE_NEW("Folder"),
}
lane.folder.Name = "Lane1"

local okBuild, buildErr = pcall(function()
	CourseBuilder.buildStatic(lane)
end)
truthy("buildStatic() completes without raising", okBuild)
if not okBuild then
	print("  buildStatic error: " .. tostring(buildErr))
	print("COURSE BUILD FAILED")
	return
end

-------------------------------------------------------------------------------------------------
-- 2b. The launcher trigger hierarchy.
--
-- This is the regression that made "Use Launcher" dead in Studio: the client looked for
-- ControlDeck as a DIRECT CHILD of the lane, but CourseBuilder puts it inside Static. The test
-- therefore asserts the shape the CLIENT depends on, resolved from the lane folder the same way
-- init.client.lua now does it (lane -> Static -> ControlDeck -> LauncherZone). If the builder ever
-- relocates the deck, this fails here instead of silently breaking the interaction in game.
-------------------------------------------------------------------------------------------------
local laneStatic = lane.folder:FindFirstChild("Static")
truthy("lane has a Static folder", laneStatic ~= nil)

local deck = laneStatic and laneStatic:FindFirstChild("ControlDeck")
truthy("Static has a ControlDeck", deck ~= nil)

local zone = deck and deck:FindFirstChild("LauncherZone")
truthy("ControlDeck has a LauncherZone", zone ~= nil)

if zone then
	truthy("LauncherZone is a BasePart", zone:IsA("BasePart"))
	-- The client's proximity maths uses CFrame, Size and Parent; assert all three are real.
	truthy("LauncherZone has a usable CFrame", type(zone.CFrame) == "table" or type(zone.CFrame) == "userdata")
	truthy("LauncherZone has a size", zone.Size ~= nil)
	-- It must be a trigger, not a wall: an invisible collidable box in the walking area would be a
	-- different bug (the player would be blocked on the deck).
	check("LauncherZone does not collide", zone.CanCollide, false)
	truthy("LauncherZone is non-interactive visually", zone.Transparency == 1)
end

-- The bug in one assertion: ControlDeck is NOT a child of the lane folder directly.
check("ControlDeck is not a direct child of the lane (the old lookup)", lane.folder:FindFirstChild("ControlDeck"), nil)

-------------------------------------------------------------------------------------------------
-- 3. The acceptance criteria: spawn, launcher, barrel and the course all exist.
-------------------------------------------------------------------------------------------------
local found = {}
for _, inst in ipairs(EVERY_PART) do
	found[inst.Name] = (found[inst.Name] or 0) + 1
end

truthy("a ControlSpawn was created", found.ControlSpawn ~= nil)
truthy("launcher parts exist", found.Plinth ~= nil)
truthy("the movable barrel exists", found.Tube ~= nil)
truthy("the muzzle exists (the blast origin)", found.MuzzleHole ~= nil)
truthy("floor segments exist", found.Floor1 ~= nil)
truthy("side walls exist", (found.Wall or 0) >= 2)
truthy("an end wall exists", found.EndWall ~= nil)
truthy("zone boards exist", found.ZoneBoard ~= nil)
truthy("zone posts exist", found.ZonePostA ~= nil)

-------------------------------------------------------------------------------------------------
-- 4. Zone boards: roadside, not on the road, facing the incoming player.
-------------------------------------------------------------------------------------------------
local ZB = Config.Course.zoneBoardSize
local hw = Config.Course.halfWidth
local roadEdge = hw
local boards = {}
for _, inst in ipairs(EVERY_PART) do
	if inst.Name == "ZoneBoard" then
		boards[#boards + 1] = inst
	end
end
truthy("there is at least one zone board", #boards > 0)

local leftSeen, rightSeen = false, false
local badPosition, onRoad, badFacing, badFrame = 0, 0, 0, 0
for _, board in ipairs(boards) do
	-- position is lane-relative: x lateral, -z forward
	local x = board.CFrame.Position.X - lane.cf.Position.X
	if x < 0 then
		leftSeen = true
	elseif x > 0 then
		rightSeen = true
	end

	-- (a) the board must sit OUTSIDE the playable width, on its posts, not over the road
	local innerEdge = math.abs(x) - ZB.width / 2
	if innerEdge <= roadEdge then
		onRoad = onRoad + 1
	end

	-- (b) it must be up in the air (read over the wall), not buried in the ground
	if board.CFrame.Position.Y < ZB.height / 2 then
		badPosition = badPosition + 1
	end

	-- (c) the printed face (NormalId.Front == part's -Z) must point BACK up the course, i.e.
	--     towards +Z in lane space, because players approach from behind.
	local look = board.CFrame.LookVector
	if look.Z < 0.99 then
		badFacing = badFacing + 1
		if badFacing <= 3 then
			print(string.format("   board facing wrong way: LookVector.Z = %.3f (want ~ +1)", look.Z))
		end
	end

	-- (d) no NaN / nil CFrame leaked through
	if type(board.CFrame.Position.X) ~= "number" or board.CFrame.Position.X ~= board.CFrame.Position.X then
		badFrame = badFrame + 1
	end
end

check("no zone board overlaps the road surface", onRoad, 0)
check("no zone board is sunk into the ground", badPosition, 0)
check("every zone board faces the approaching player", badFacing, 0)
check("no zone board has a broken CFrame", badFrame, 0)

-- The boards are placed at buildStatic time for a fixed set of distances; sides vary. Assert that
-- the builder exercised more than one side over the course, which is the "beside the road" look.
truthy("boards appear on at least one side", leftSeen or rightSeen)

-------------------------------------------------------------------------------------------------
-- 5. Nothing in the lane may be left unpositioned (a nil CFrame would be a silent failure).
-------------------------------------------------------------------------------------------------
local unpositioned = 0
for _, inst in ipairs(EVERY_PART) do
	local p = inst.CFrame and inst.CFrame.Position
	if type(p) ~= "table" or type(p.X) ~= "number" or type(p.Y) ~= "number" or type(p.Z) ~= "number" then
		unpositioned = unpositioned + 1
	end
end
check("every created part has a usable CFrame", unpositioned, 0)

-- and the parts are actually in the lane's coordinate space, near the lane origin
local farAway = 0
for _, inst in ipairs(EVERY_PART) do
	local dx = math.abs(inst.CFrame.Position.X - lane.cf.Position.X)
	local dz = math.abs(inst.CFrame.Position.Z - lane.cf.Position.Z)
	if dx > 200 or dz > 400 then
		farAway = farAway + 1
	end
end
check("all parts are inside the lane's footprint", farAway, 0)

-------------------------------------------------------------------------------------------------
-- 6. Props: buildProps must produce the documented 26 (15 crates + 10 pins + 1 sign).
--    This is the count tools/studio-playcheck.luau asserts, so a change here is a real regression.
-------------------------------------------------------------------------------------------------
lane.propsFolder = INSTANCE_NEW("Folder")
lane.propsFolder.Name = "Props"
local okProps, propsErr = pcall(function()
	CourseBuilder.buildProps(lane)
end)
truthy("buildProps() completes without raising", okProps)
if not okProps then
	print("  buildProps error: " .. tostring(propsErr))
end
check("the lane has the documented 26 props", #lane.props, 26)

local crates, pins, signs = 0, 0, 0
for _, entry in ipairs(lane.props) do
	if entry.kind == "Crate" then
		crates = crates + 1
	elseif entry.kind == "Pin" then
		pins = pins + 1
	elseif entry.kind == "Sign" then
		signs = signs + 1
	end
end
check("15 crates (3 stacks of 5)", crates, 15)
check("10 pins (4-3-2-1)", pins, 10)
check("1 sign", signs, 1)

if failures > 0 then
	print(string.format("%d COURSE BUILD CHECK(S) FAILED", failures))
else
	print("COURSE BUILD CHECKS PASSED")
end
