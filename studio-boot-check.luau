--!nocheck
-- studio-boot-check.luau - run from the Studio COMMAND BAR while the place is RUNNING (Play mode).
--
-- The last Studio Play session failed on two startup errors:
--   1. CourseBuilder:62  invalid argument #1 to 'lookAt' (Vector3 expected, got CFrame)
--   2. UI:787            attempt to call a nil value  (layoutStats -> px)
-- Both are fixed. This script answers "did it actually boot this time?" without a human having to
-- squint at Output.
--
-- IMPORTANT: run it in Play mode, not Edit mode. Half of what it checks (lanes, Buster, HUD)
-- only exists while the game is running.
--
-- It is read-only: it inspects the tree, prints a report, and changes nothing.

local Players = game:GetService("Players")

local problems = {}
local function fail(msg)
	problems[#problems + 1] = msg
	print("  FAIL  " .. msg)
end
local function ok(msg)
	print("  ok    " .. msg)
end
local function check(cond, label)
	if cond then
		ok(label)
	else
		fail(label)
	end
end

print("== CRASHLAB BOOT CHECK ==")

-------------------------------------------------------------------------------------------------
-- 1. The server modules loaded (a runtime error in buildStatic would show up here as a missing
--    lane, because the whole assign aborted).
-------------------------------------------------------------------------------------------------
local lanesRoot = workspace:FindFirstChild("CrashLabLanes")
check(lanesRoot ~= nil, "Workspace.CrashLabLanes exists (LaneService got far enough to make it)")

local localPlayer = Players.LocalPlayer
local index = localPlayer and localPlayer:GetAttribute("LaneIndex")
check(index ~= nil, "this player has a LaneIndex attribute (LaneService.assign completed)")

local lane = nil
if lanesRoot then
	if index then
		lane = lanesRoot:FindFirstChild("Lane" .. index)
	end
	if not lane then
		for _, child in ipairs(lanesRoot:GetChildren()) do
			if child:GetAttribute("OwnerUserId") == (localPlayer and localPlayer.UserId) then
				lane = child
				break
			end
		end
	end
end
check(lane ~= nil, "this player's lane folder exists")

if lane then
	----------------------------------------------------------------------------------------------
	-- 2. buildStatic got all the way through: the static folder and its key parts.
	----------------------------------------------------------------------------------------------
	local static = lane:FindFirstChild("Static")
	check(static ~= nil, "lane.Static exists (buildStatic finished; this is what crashed before)")

	local function findIn(where, name)
		if not where then
			return nil
		end
		if where.Name == name then
			return where
		end
		for _, d in ipairs(where:GetDescendants()) do
			if d.Name == name then
				return d
			end
		end
		return nil
	end

	check(findIn(static, "ControlSpawn") ~= nil, "a ControlSpawn exists (you can spawn in)")
	check(findIn(static, "Plinth") ~= nil, "launcher Plinth exists")
	check(findIn(static, "MuzzleHole") ~= nil, "barrel MuzzleHole exists (the blast origin)")
	check(findIn(static, "Floor1") ~= nil, "floor exists")

	----------------------------------------------------------------------------------------------
	-- 3. Zone boards: present, roadside, facing the player. This is the exact code that crashed.
	----------------------------------------------------------------------------------------------
	local boards = {}
	for _, d in ipairs(static and static:GetDescendants() or {}) do
		if d.Name == "ZoneBoard" and d:IsA("BasePart") then
			boards[#boards + 1] = d
		end
	end
	check(#boards > 0, string.format("zone boards were built (%d found)", #boards))

	local origin = lane:GetAttribute("Origin")
	if origin and #boards > 0 then
		local hw = 45 -- Config.Course.halfWidth
		local onRoad, wrongWay = 0, 0
		for _, b in ipairs(boards) do
			local p = origin:PointToObjectSpace(b.Position)
			-- the board's printed face is its -Z (NormalId.Front); it must point back up-course
			local look = origin:VectorToObjectSpace(b.CFrame.LookVector)
			if look.Z < 0.9 then
				wrongWay = wrongWay + 1
			end
			if math.abs(p.X) < hw + 2 then
				onRoad = onRoad + 1
			end
		end
		check(onRoad == 0, "no zone board sits over the road surface")
		check(wrongWay == 0, "every zone board's printed face points at the approaching player")
	end

	----------------------------------------------------------------------------------------------
	-- 4. Buster and the targets.
	----------------------------------------------------------------------------------------------
	local dummy = lane:FindFirstChild("Dummy")
	local buster = dummy and (dummy:FindFirstChild("Buster") or dummy:FindFirstChildWhichIsA("Model"))
	check(buster ~= nil, "Buster is loaded in the lane")
	local torso = nil
	if buster then
		torso = buster:FindFirstChild("Torso") or buster.PrimaryPart
	end
	check(torso ~= nil, "Buster has a Torso")
	if torso then
		local parts = 0
		for _, d in ipairs(buster:GetDescendants()) do
			if d:IsA("BasePart") then
				parts = parts + 1
			end
		end
		check(parts >= 6, string.format("Buster still has his parts (%d; the six-Part rig plus decals)", parts))
	end

	local props = lane:FindFirstChild("Props")
	local propCount = 0
	if props then
		for _, d in ipairs(props:GetDescendants()) do
			if d:IsA("BasePart") then
				propCount = propCount + 1
			end
		end
	end
	check(propCount > 20, string.format("targets exist in Props (%d parts)", propCount))
end

-------------------------------------------------------------------------------------------------
-- 5. The HUD. This is the second startup failure: UI.create died in applyLayout.
-------------------------------------------------------------------------------------------------
local pg = localPlayer and localPlayer:FindFirstChild("PlayerGui")
local gui = pg and pg:FindFirstChild("CrashLabUI")
check(gui ~= nil, "the CrashLabUI ScreenGui was created (UI.create did not die part-way)")

if gui then
	local texts, hugeOrZero = 0, 0
	local function scan(root)
		for _, d in ipairs(root:GetDescendants()) do
			if d:IsA("TextLabel") or d:IsA("TextButton") then
				if d.Text ~= "" then
					texts = texts + 1
					-- the crash left TextSize unusable; a sane HUD always has readable text
					if not d.TextSize or d.TextSize < 8 or d.TextSize > 200 then
						hugeOrZero = hugeOrZero + 1
						print(string.format("        suspicious TextSize %s on %s", tostring(d.TextSize), d:GetFullName()))
					end
				end
			end
		end
	end
	scan(gui)
	check(texts >= 10, string.format("the HUD has real text (%d non-empty labels/buttons)", texts))
	check(hugeOrZero == 0, "every visible label has a sane TextSize (nil/0 was the crash symptom)")

	-- the three readouts the brief cares about must exist and be populated
	local coins, score, dist = nil, nil, nil
	for _, d in ipairs(gui:GetDescendants()) do
		if d:IsA("TextLabel") and d.Text ~= "" then
			local t = d.Text
			if t:match("^%d[%d,]*$") then
				coins = coins or d
				score = score or d
			elseif t:match("^%d+%.%d$") then
				dist = d
			end
		end
	end
	check(coins ~= nil, "a coin value is displayed")
	check(dist ~= nil, "a distance value is displayed")
end

-------------------------------------------------------------------------------------------------
-- 6. Camera: the ready view must be SCRIPTABLE and pointing down the course, not at the floor.
-------------------------------------------------------------------------------------------------
local cam = workspace.CurrentCamera
if cam and lane then
	check(cam.CameraType == Enum.CameraType.Scriptable or cam.CameraType == Enum.CameraType.Custom,
		"the camera is in a normal mode (not left in some other controller's state)")
	local origin = lane:GetAttribute("Origin")
	if origin then
		local camPos = origin:PointToObjectSpace(cam.CFrame.Position)
		-- ready view: BEHIND the launcher (+Z), ABOVE the deck, and off to one side
		check(camPos.Z > 10, string.format("camera sits BEHIND the launcher (lane Z = %.1f, want > 10)", camPos.Z))
		check(camPos.Y > 8, string.format("camera sits ABOVE the deck (lane Y = %.1f, want > 8)", camPos.Y))
		-- and it should be looking down the course: the look direction must have a negative Z part
		local look = origin:VectorToObjectSpace(cam.CFrame.LookVector)
		check(look.Z < -0.3, string.format("camera looks DOWN the course (look.Z = %.2f, want < -0.3)", look.Z))
	end
end

-------------------------------------------------------------------------------------------------
print("")
if #problems == 0 then
	print("BOOT CHECK PASSED - no startup problems found.")
	print("Next: launch twice, finish a run, wait 30 s on the result, retry, reset mid-flight.")
	print("The full list is in TESTING.md section 0 and sections 1-9.")
else
	print(string.format("BOOT CHECK FOUND %d PROBLEM(S):", #problems))
	for _, msg in ipairs(problems) do
		print("  - " .. msg)
	end
	print("")
	print("If CourseBuilder or UI is in the list, check that the place was rebuilt after the fix:")
	print("  node tools/build-rbxlx.mjs")
end
