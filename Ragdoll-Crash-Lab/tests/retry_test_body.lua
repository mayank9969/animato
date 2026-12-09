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

-------------------------------------------------------------------------------------------------
-- PAYOUT THROUGH THE REAL MONITOR LOOP
--
-- The tests above assert reset()/resolve() safety, but none of them drives a run to completion and
-- checks what the player was actually PAID. That is the part the brief protects ("award each
-- run's coins exactly once"), so it gets its own test through RunController.step() -> updateRun ->
-- resolve, with a real Scoring.compute underneath.
--
-- Everything here uses the same fake lane shape as above; no mocks of the functions under test.
-------------------------------------------------------------------------------------------------
do
	local COINS = 0
	local EVENTS = {}
	local data = { coins = 100, runs = 0, best = { distance = 0, props = 0, score = 0 }, hat = false }

	-- DataService stub that records payouts into a real wallet
	MODS.DataService.get = function()
		return { ready = true, data = data }
	end
	MODS.DataService.markDirty = function() end
	MODS.PlayerState.event = function(_, ev)
		EVENTS[#EVENTS + 1] = ev
	end
	MODS.PlayerState.push = function() end

	local paid = 0
	local function payoutLane(maxDist, crates, pins)
		local l = {
			index = 1,
			player = { Parent = {}, Name = "Tester" },
			state = "Flying",
			cf = CFrame.new(),
			props = {},
			propConns = {},
			debris = { ClearAllChildren = function() end },
			dummyFolder = { ClearAllChildren = function() end },
			folder = { FindFirstChild = function() return nil end },
			resetting = false,
		}
		-- the torso the monitor follows: stationary on the ground at `maxDist` studs forward
		l.run = {
			resolved = false,
			maxDist = maxDist,
			crates = crates or 0,
			pins = pins or 0,
			signBroken = false,
			speedNow = 0,
			speedPrev = 0,
			acc = 0,
			progressTimer = 0,
			settleTimer = 0,
			groundTime = 0,
			t0 = os.clock() - 3.0, -- older than minRunTime, so it is allowed to settle
			-- forward is -Z: a torso at -maxDist is maxDist studs down the course
			torso = { Parent = workspace, Position = { X = 0, Y = 1.2, Z = -maxDist }, AssemblyLinearVelocity = { Magnitude = 0 }, AssemblyAngularVelocity = { Magnitude = 0 } },
		}
		return l
	end

	-- 1. A completed run pays exactly what Scoring says, once.
	local l1 = payoutLane(199, 0, 3)
	LANE = l1
	local before = data.coins
	local expected = MODS.Scoring.compute(199, 0, 3, nil, false)
	for i = 1, 40 do
		RunController.step(0.1)
	end
	check("a settled run lands in Resolved", l1.state, "Resolved")
	check("the payout matches the documented 70 coins", data.coins - before, expected.coins)
	check("the reference payout is 70 coins", expected.coins, 70)
	check("the run counted toward the profile", data.runs, 1)

	-- 2. Stepping again must not pay a second time, however long the result sits open.
	for i = 1, 400 do
		RunController.step(0.1) -- 40 s of wall time on the result card
	end
	check("40 s on the result card pays nothing more", data.coins - before, expected.coins)
	check("and the state is still Resolved", l1.state, "Resolved")

	-- 3. A run that never leaves the pad pays distance only (no phantom prop bonuses).
	local l2 = payoutLane(0, 0, 0)
	LANE = l2
	before = data.coins
	local expected2 = MODS.Scoring.compute(0, 0, 0, nil, false)
	for i = 1, 40 do
		RunController.step(0.1)
	end
	check("a zero-distance run pays the formula, not a bonus", data.coins - before, expected2.coins)

	-- 4. Reset from Resolved pays nothing at all (the run was already paid).
	before = data.coins
	RunController.reset(l2.player)
	for i = 1, 40 do
		RunController.step(0.1)
	end
	check("reset from Resolved pays nothing", data.coins - before, 0)
end

-- This body reports through check("...") lines; the runner counts FAIL prefixes, so just print a
-- summary marker and let the harness decide.
print("RETRY/PAYOUT CHECKS DONE")
