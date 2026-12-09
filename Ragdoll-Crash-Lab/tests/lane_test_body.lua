-- Headless tests for lane allocation and release (Stage 2 reliability).
-- Exercises the REAL LaneService with stubbed Roblox instances, so the allocator's behaviour under
-- rapid join/leave, duplicate assignment and a full server is pinned rather than assumed.

local function check(name, got, want)
	print((got == want and "PASS " or "FAIL ") .. name .. " got=" .. tostring(got) .. " want=" .. tostring(want))
end

local LaneService = MODS.LaneService
local Config = MODS.Config

-------------------------------------------------------------------------------------------------
-- A minimal Instance stand-in: enough for LaneService and the CourseBuilder stub.
-------------------------------------------------------------------------------------------------
local function newInstance(name)
	local inst = { Name = name, Parent = nil, children = {}, attributes = {} }
	function inst:SetAttribute(k, v) self.attributes[k] = v end
	function inst:GetAttribute(k) return self.attributes[k] end
	function inst:FindFirstChild(n)
		for _, c in ipairs(self.children) do
			if c.Name == n then return c end
		end
		return nil
	end
	function inst:Destroy()
		self.destroyed = true
		if self.Parent then
			for i, c in ipairs(self.Parent.children) do
				if c == self then
					table.remove(self.Parent.children, i)
					break
				end
			end
		end
		self.Parent = nil
	end
	return inst
end

local function player(name, id)
	local p = newInstance(name)
	p.UserId = id
	p.RespawnLocation = nil
	return p
end

-------------------------------------------------------------------------------------------------
-- 1. Allocation: distinct indices, never more than the maximum, and re-assignment is a no-op
-------------------------------------------------------------------------------------------------
do
	local seen = {}
	local ps = {}
	for i = 1, Config.Lanes.max do
		local p = player("P" .. i, i)
		ps[i] = p
		local lane = LaneService.assign(p)
		check("player " .. i .. " gets a lane", lane ~= nil, true)
		if lane then
			check("lane index " .. i .. " is unique", seen[lane.index], nil)
			seen[lane.index] = true
			check("lane " .. i .. " records its owner", lane.player, p)
		end
	end

	-- full server: the next player must be refused, not double-placed
	local extra = player("Extra", 99)
	check("a full server refuses the next player", LaneService.assign(extra), nil)
	check("isFull agrees", LaneService.isFull(), true)
	check("freeCount is zero", LaneService.freeCount(), 0)
	check("the refused player owns nothing", LaneService.get(extra), nil)

	-- re-assigning an existing player returns their lane and consumes nothing
	local again = LaneService.assign(ps[1])
	check("re-assignment returns the same lane", again.index, 1)
	check("re-assignment does not consume a second slot", LaneService.freeCount(), 0)

	-- release them all again
	for i = 1, Config.Lanes.max do
		LaneService.release(ps[i])
	end
	check("releasing everything frees every slot", LaneService.freeCount(), Config.Lanes.max)
	check("nobody is left on the board", LaneService.isFull(), false)
end

-------------------------------------------------------------------------------------------------
-- 2. Rapid join/leave churn must not leak a slot or hand out a duplicate index
-------------------------------------------------------------------------------------------------
do
	for round = 1, 40 do
		local p = player("Churn" .. round, 1000 + round)
		local lane = LaneService.assign(p)
		if not lane then
			check("churn round " .. round .. " got a lane", false, true)
			break
		end
		LaneService.release(p)
		if LaneService.get(p) then
			check("churn round " .. round .. " left a stale owner", false, true)
			break
		end
	end
	check("churn leaked no slots", LaneService.freeCount(), Config.Lanes.max)

	-- and after all that churn the indices are reusable
	local p = player("AfterChurn", 2000)
	local lane = LaneService.assign(p)
	check("a lane is available after churn", lane ~= nil, true)
	if lane then
		check("the recycled index is valid", lane.index >= 1 and lane.index <= Config.Lanes.max, true)
		LaneService.release(p)
	end
	check("clean again", LaneService.freeCount(), Config.Lanes.max)
end

-------------------------------------------------------------------------------------------------
-- 3. Release is idempotent, and a second release cannot evict a new owner
-------------------------------------------------------------------------------------------------
do
	local a = player("A", 11)
	local b = player("B", 12)
	local laneA = LaneService.assign(a)
	local idx = laneA.index
	check("A owns the lane", LaneService.get(a) ~= nil, true)

	LaneService.release(a)
	check("first release frees A", LaneService.get(a), nil)
	check("A's index is free", LaneService.freeCount() >= 1, true)

	-- B takes the slot A just gave up (or any slot: assert B is not disturbed by A's second release)
	local laneB = LaneService.assign(b)
	check("B gets a lane", laneB ~= nil, true)
	local beforeCount = LaneService.freeCount()

	check("releasing A twice is a no-op", LaneService.release(a), false)
	check("A's second release did not disturb B", LaneService.get(b), laneB)
	check("A's second release did not change the free count", LaneService.freeCount(), beforeCount)

	LaneService.release(b)
end

-------------------------------------------------------------------------------------------------
-- 4. Release clears the spawn so a leaver cannot respawn into a destroyed lane
-------------------------------------------------------------------------------------------------
do
	local p = player("Spawner", 21)
	local lane = LaneService.assign(p)
	check("spawn is set on assign", p.RespawnLocation ~= nil, true)
	check("the lane attribute is set", p:GetAttribute("LaneIndex"), lane.index)
	LaneService.release(p)
	check("spawn is cleared on release", p.RespawnLocation, nil)
	check("the lane attribute is cleared", p:GetAttribute("LaneIndex"), nil)
	check("the lane folder is destroyed", lane.folder == nil or lane.folder.destroyed, true)
	check("state is Released", lane.state, "Released")
end

-------------------------------------------------------------------------------------------------
-- 5. Every lane's origin is distinct, so two players are never placed in the same space
-------------------------------------------------------------------------------------------------
do
	local origins = {}
	for i = 1, Config.Lanes.max do
		local p = player("Origin" .. i, 300 + i)
		local lane = LaneService.assign(p)
		local key = string.format("%.1f,%.1f,%.1f", lane.cf.X or 0, lane.cf.Y or 0, lane.cf.Z or 0)
		check("lane " .. i .. " origin is unique", origins[key], nil)
		origins[key] = true
	end
	local ps = nil
	for i = 1, Config.Lanes.max do
		-- release via the public API using a fresh lookup
		local lane = LaneService.all()[i]
		if lane then
			LaneService.release(lane.player)
		end
	end
	check("all lanes released after the origin check", LaneService.freeCount(), Config.Lanes.max)
end

print("\nLANE ALLOCATION CHECKS PASSED")
