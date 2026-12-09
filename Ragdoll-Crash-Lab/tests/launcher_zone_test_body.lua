-- Launcher entry: the trigger hierarchy, the proximity test, and the binding lifecycle.
--
-- What went wrong in Studio at 4cfdc9e: walking worked, the shop was fixed, the aim controls were
-- visible -- but pressing E near the launcher did nothing and Launch was unavailable. The client
-- looked for the trigger as lane.ControlDeck, while CourseBuilder creates it at
-- lane.Static.ControlDeck. So the prompt could never show and nearLauncher was permanently false.
--
-- These checks use the SAME resolution path init.client.lua uses (lane -> Static -> ControlDeck ->
-- LauncherZone). They deliberately do not invent a shallower tree, because a mock with the original
-- wrong hierarchy would "pass" while the real game stayed broken.

local function check(name, got, want)
	local ok = got == want
	print((ok and "PASS " or "FAIL ") .. name .. " got=" .. tostring(got) .. " want=" .. tostring(want))
	return ok
end

local function truthy(name, v)
	return check(name, v and true or false, true)
end

local failures = 0
local function expect(name, got, want)
	if not check(name, got, want) then
		failures = failures + 1
	end
end
local function expectTrue(name, v)
	if not truthy(name, v) then
		failures = failures + 1
	end
end

-------------------------------------------------------------------------------------------------
-- A faithful instance tree: Parent/Parenting, FindFirstChild, IsA with superclasses, Destroy.
-------------------------------------------------------------------------------------------------
local INSTANCES = 0
local PARENT_OF = {
	Part = "BasePart", SpawnLocation = "BasePart", MeshPart = "BasePart",
	BasePart = "PVInstance", Model = "PVInstance", Folder = "Instance",
}

local function isA(self, class)
	if self.ClassName == class then
		return true
	end
	local node = self.ClassName
	while PARENT_OF[node] do
		node = PARENT_OF[node]
		if node == class then
			return true
		end
	end
	return false
end

local function newInst(className, name)
	INSTANCES = INSTANCES + 1
	local o = {
		ClassName = className,
		Name = name or className,
		Parent = nil,
		children = {},
		Destroyed = false,
		CanCollide = true,
		Transparency = 0,
		CFrame = { X = 0, Y = 0, Z = 0 },
		Size = { X = 10, Y = 10, Z = 10 },
	}
	function o:IsA(c)
		return isA(self, c)
	end
	function o:FindFirstChild(n)
		for _, c in ipairs(self.children) do
			if c.Name == n and not c.Destroyed then
				return c
			end
		end
		return nil
	end
	function o:GetChildren()
		local out = {}
		for _, c in ipairs(self.children) do
			if not c.Destroyed then
				out[#out + 1] = c
			end
		end
		return out
	end
	function o:Destroy()
		self.Destroyed = true
		if self.Parent then
			for i, c in ipairs(self.Parent.children) do
				if c == self then
					table.remove(self.Parent.children, i)
					break
				end
			end
		end
		-- a destroyed part no longer has a usable parent, exactly as in Roblox
		self.Parent = nil
	end
	function o:GetFullName()
		local parts = { self.Name }
		local p = self.Parent
		while p do
			table.insert(parts, 1, p.Name)
			p = p.Parent
		end
		return table.concat(parts, ".")
	end
	return o
end

local function parent(child, p)
	child.Parent = p
	table.insert(p.children, child)
	return child
end

-------------------------------------------------------------------------------------------------
-- 1. The real hierarchy, built the way CourseBuilder builds it.
-------------------------------------------------------------------------------------------------
local workspaceFolder = newInst("Folder", "CrashLabLanes")
local lane = parent(newInst("Model", "Lane1"), workspaceFolder)
local staticFolder = parent(newInst("Folder", "Static"), lane)
local deckModel = parent(newInst("Model", "ControlDeck"), staticFolder)
local zone = parent(newInst("Part", "LauncherZone"), deckModel)
zone.CanCollide = false
zone.Transparency = 1
zone.Size = { X = 88, Y = 14, Z = 20 }

-- The client's resolution, copied from init.client.lua:findZone()
local function resolveZone(laneFolder)
	if not laneFolder then
		return nil
	end
	local s = laneFolder:FindFirstChild("Static")
	local d = s and s:FindFirstChild("ControlDeck")
	local z = d and d:FindFirstChild("LauncherZone")
	if z and z:IsA("BasePart") then
		return z
	end
	return nil
end

expectTrue("the real tree resolves a LauncherZone", resolveZone(lane) == zone)
-- The old, broken lookup, stated as a test so it can never come back:
expect("lane:FindFirstChild('ControlDeck') is nil (the bug)", lane:FindFirstChild("ControlDeck"), nil)
expect("Static is required to reach the deck", staticFolder:FindFirstChild("ControlDeck"), deckModel)

-------------------------------------------------------------------------------------------------
-- 2. Proximity: the pure predicate, mirroring init.client.lua:isInsideZone.
-------------------------------------------------------------------------------------------------
local PAD_XZ, PAD_Y = 2, 6
local function inside(zonePart, root)
	if not (zonePart and zonePart.Parent and zonePart:IsA("BasePart")) then
		return false
	end
	if not (root and root:IsA("BasePart")) then
		return false
	end
	-- the stub CFrame is an identity-ish frame at the part's position; emulate object space
	local rx = root.Position.X - zonePart.CFrame.X
	local ry = root.Position.Y - zonePart.CFrame.Y
	local rz = root.Position.Z - zonePart.CFrame.Z
	return math.abs(rx) <= zonePart.Size.X / 2 + PAD_XZ
		and math.abs(rz) <= zonePart.Size.Z / 2 + PAD_XZ
		and math.abs(ry) <= zonePart.Size.Y / 2 + PAD_Y
end

local root = newInst("Part", "HumanoidRootPart")

root.Position = { X = 0, Y = 0, Z = 0 }
expectTrue("standing in the middle of the deck is near", inside(zone, root))

root.Position = { X = 40, Y = 0, Z = 0 }
expectTrue("near the +X edge is still near", inside(zone, root))

root.Position = { X = 60, Y = 0, Z = 0 }
expect("far down the deck is not near", inside(zone, root), false)

root.Position = { X = 0, Y = 30, Z = 0 }
expect("high above the deck is not near", inside(zone, root), false)

expect("no character root is not near", inside(zone, nil), false)

-- A destroyed zone must read as "not near" rather than erroring.
zone.Parent = nil
expect("a destroyed zone is not near", inside(zone, root), false)
parent(zone, deckModel) -- restore

-------------------------------------------------------------------------------------------------
-- 3. Binding lifecycle: the nil-vs-nil bug and rebinding.
-------------------------------------------------------------------------------------------------
-- The original: `if zone == zonePart then return end` with both nil returned early, so the first
-- call before the lane replicated skipped setup. The fixed form only short-circuits when there is
-- a live part to compare against.
local function unchanged(zoneNow, bound, boundParent)
	return (zoneNow ~= nil) and (zoneNow == bound) and boundParent ~= nil
end

expect("nil vs nil is NOT 'unchanged' (the bug)", unchanged(nil, nil, nil), false)
expect("a live identical binding IS unchanged", unchanged(zone, zone, deckModel), true)
expect("a difference part is NOT unchanged", unchanged(zone, nil, nil), false)

-- A "watcher" that models the retry loop: it must bind once the zone appears.
local function simulate(maxTicks, appearAtTick)
	local bound, binds, unbinds = nil, 0, 0
	for tick = 1, maxTicks do
		local available = (tick >= appearAtTick)
		local zoneNow = available and zone or nil
		local needRebind = (zoneNow ~= nil and zoneNow ~= bound) or (zoneNow == nil and bound ~= nil)
		if needRebind then
			if bound then
				unbinds = unbinds + 1
			end
			bound = zoneNow
			if bound then
				binds = binds + 1
			end
		end
	end
	return bound, binds, unbinds
end

local b1, binds1 = simulate(20, 5)
expectTrue("the watcher binds once the zone appears late", b1 == zone)
expect("it binds exactly once", binds1, 1)

local b2, binds2 = simulate(20, 1)
expectTrue("an already-present zone binds on the first tick", b2 == zone)
expect("and still binds only once", binds2, 1)

-------------------------------------------------------------------------------------------------
-- 4. Replacement: destroying the zone must unbind and rebind to the replacement.
-------------------------------------------------------------------------------------------------
local function simulateReplacement()
	local bound, binds, unbinds = nil, 0, 0
	local function step(zoneNow)
		local needRebind = (zoneNow ~= nil and zoneNow ~= bound) or (zoneNow == nil and bound ~= nil)
		if needRebind then
			if bound then
				unbinds = unbinds + 1
			end
			bound = zoneNow
			if bound then
				binds = binds + 1
			end
		end
	end
	step(zone)                 -- binds the original
	local replacement = parent(newInst("Part", "LauncherZone"), deckModel)
	zone:Destroy()             -- the old one is gone
	step(resolveZone(lane))    -- resolves the replacement
	return bound, binds, unbinds, replacement
end

local finalBound, rBinds, rUnbinds, replacement = simulateReplacement()
expectTrue("after replacement the binding points at the new zone", finalBound == replacement)
expect("rebinding happened (2 binds)", rBinds, 2)
expect("the old connection was dropped (1 unbind)", rUnbinds, 1)

-- With no zone at all the binding must end nil, not a dangling reference.
local function simulateGone()
	local bound, unbinds = zone, 0
	replacement:Destroy()
	local function step(zoneNow)
		if (zoneNow == nil and bound ~= nil) then
			unbinds = unbinds + 1
			bound = nil
		end
	end
	step(resolveZone(lane))
	return bound, unbinds
end
local goneBound, goneUnbinds = simulateGone()
expect("no zone leaves no binding", goneBound, nil)
expect("and disconnects exactly once", goneUnbinds, 1)

-------------------------------------------------------------------------------------------------
-- 5. The visibility contract the UI must honour.
-------------------------------------------------------------------------------------------------
-- Mirrors ui.aimVisible(): the aim controls are visible ONLY in Ready + aiming.
local function aimVisible(state, launcherMode)
	if state ~= "Ready" then
		return false
	end
	return launcherMode == true
end

expect("exploring hides the aim controls", aimVisible("Ready", false), false)
expect("aiming shows them", aimVisible("Ready", true), true)
expect("flying hides them", aimVisible("Flying", false), false)
expect("resolved hides them", aimVisible("Resolved", false), false)
expect("exploring never shows them even if a stale mode says aiming", aimVisible("Flying", true), false)

if failures > 0 then
	print(string.format("%d LAUNCHER ZONE CHECK(S) FAILED", failures))
else
	print("LAUNCHER ZONE CHECKS PASSED")
end
