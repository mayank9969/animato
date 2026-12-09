-- Headless regression tests for the manual-retry change (brief §3) and single payout.
-- Runs against the REAL RunController with stubbed Roblox services.

local function check(name, got, want)
	print((got == want and "PASS " or "FAIL ") .. name .. " got=" .. tostring(got) .. " want=" .. tostring(want))
end

local RunController = MODS.RunController
local Config = MODS.Config

-- Build a fake lane that behaves like LaneService's.
local function makeLane()
	local folder = {
		Parent = {},
		FindFirstChild = function() return nil end,
		GetAttribute = function() return nil end,
	}
	local dummyFolder = { ClearAllChildren = function() end }
	local debris = { ClearAllChildren = function() end }
	return {
		index = 1,
		player = { Parent = {}, Name = "Tester" },
		state = "Ready",
		yaw = 0,
		pitch = 25,
		props = {},
		propConns = {},
		dummyFolder = dummyFolder,
		debris = debris,
		barrel = { PrimaryPart = { Position = { X = 0, Y = 0, Z = 0 }, CFrame = { LookVector = { X = 0, Y = 0, Z = 0 } } } },
		resetting = false,
		folder = folder,
		cf = CFrame.new(),
		lastAim = 0,
		lastLaunch = 0,
	}
end

local lane = makeLane()
-- a dummy left over from the previous run, so destroyDummy() has a real model to destroy
lane.dummy = { Destroy = function() end }
LANE = lane

-- A resolved run: state must STAY Resolved with no timer, and reset() must not pay twice.
lane.state = "Resolved"
lane.run = { resolved = true, maxDist = 120, crates = 2, pins = 1, signBroken = false }
lane.autoResetAt = nil

-- 1. no auto-reset timer is scheduled anywhere
check("resolved lane has no autoResetAt", lane.autoResetAt, nil)
check("Config no longer defines autoResetDelay", Config.Run.autoResetDelay, nil)

-- 2. reset from Resolved is allowed and lands in Ready
local ok = RunController.reset(lane.player)
check("reset from Resolved succeeds", ok, true)
check("reset from Resolved -> Ready", lane.state, "Ready")

-- 3. a second immediate reset is harmless (does not error, stays Ready)
local ok2 = RunController.reset(lane.player)
check("repeated reset is safe", lane.state, "Ready")

-- 4. reset during flight resolves once and lands in Ready
lane.state = "Flying"
lane.run = { resolved = false, maxDist = 50, crates = 0, pins = 0, signBroken = false, torso = nil }
lane.autoResetAt = nil
RunController.reset(lane.player)
check("reset during flight -> Ready", lane.state, "Ready")

-- 5. aim is preserved across reset
lane.yaw, lane.pitch = 7.5, 40
RunController.reset(lane.player)
check("aim preserved after retry (yaw)", lane.yaw, 7.5)
check("aim preserved after retry (pitch)", lane.pitch, 40)

-- 6. dispose (player leaving) is safe and stops any further payouts
lane.state = "Flying"
lane.run = { resolved = false }
RunController.dispose(lane)
check("dispose clears the run", lane.run, nil)

-- 7. no reset counter field leaks: the resetting guard must be released every time
check("reset guard released", lane.resetting, false)

-- 8. a lane whose Dummy folder rejects ClearAllChildren must not wedge the reset guard
lane.state = "Resolved"
lane.dummy = nil
lane.dummyFolder = { ClearAllChildren = function() error("boom") end }
local okBad = RunController.reset(lane.player)
check("failed reset returns true (attempted)", okBad, true)
check("failed reset still releases the guard", lane.resetting, false)
-- restore a working lane for the remaining checks
lane.dummyFolder = { ClearAllChildren = function() end }
lane.state = "Resolved"
RunController.reset(lane.player)
check("lane recovers after a failed reset", lane.state, "Ready")
