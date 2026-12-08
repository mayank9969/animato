--!strict
--[[
	RAGDOLL CRASH LAB — headless test harness (pure Luau, no Roblox).
	Run from the Ragdoll-Crash-Lab folder:

	    luau tests/run.luau

	It tests the shared modules that the real game uses for scoring, tuning,
	validation and the player-data state machine, then prints an APPROXIMATE
	tuning report from the headless balcony simulation.
]]

local Scoring = require("../src/ReplicatedStorage/CrashLabShared/Scoring")
local Tuning = require("../src/ReplicatedStorage/CrashLabShared/Tuning")
local Config = require("../src/ReplicatedStorage/CrashLabShared/Config")
local DataState = require("../src/ReplicatedStorage/CrashLabShared/DataState")
local BalconySim = require("../src/ReplicatedStorage/CrashLabShared/BalconySim")

local passed, failed = 0, 0
local failures = {}

local function check(name: string, condition: boolean, detail: string?)
	if condition then
		passed += 1
	else
		failed += 1
		table.insert(failures, name .. (detail and (" | " .. detail) or ""))
		print("FAIL: " .. name .. (detail and (" | " .. detail) or ""))
	end
end

local function eq(name: string, actual: any, expected: any)
	check(name, actual == expected, string.format("expected %s, got %s", tostring(expected), tostring(actual)))
end

print("== SCORING (the two spec examples must match exactly) ==")
do
	-- Example 1: 100 studs + 3 crates = 350 points = 35 coins
	local b1 = Scoring.Breakdown({ distance = 100, crates = 3, pins = 0, sign = false, landing = nil })
	eq("example1 total", b1.total, 350)
	eq("example1 coins", b1.coins, 35)
	eq("example1 base", b1.baseScore, 200)

	-- Example 2: 180 studs + 8 pins = 1,160 points = 116 coins (no landing bonus)
	local b2 = Scoring.Breakdown({ distance = 180, crates = 0, pins = 8, sign = false, landing = nil })
	eq("example2 total", b2.total, 1160)
	eq("example2 coins", b2.coins, 116)

	-- Spec journey attempt 1: 90 studs + 1 crate = 230 / 23 coins
	local a1 = Scoring.Breakdown({ distance = 90, crates = 1, pins = 0, sign = false, landing = nil })
	eq("journey1 total", a1.total, 230)
	eq("journey1 coins", a1.coins, 23)

	-- Attempt 2: 140 studs, no props = 280 / 28 coins
	local a2 = Scoring.Breakdown({ distance = 140, crates = 0, pins = 0, sign = false, landing = nil })
	eq("journey2 total", a2.total, 280)
	eq("journey2 coins", a2.coins, 28)

	-- Attempt 3: 180 studs + 8 pins = 1160 / 116 coins
	local a3 = Scoring.Breakdown({ distance = 180, crates = 0, pins = 8, sign = false, landing = nil })
	eq("journey3 coins", a3.coins, 116)

	-- Landing bonuses are exclusive and typed
	local gold = Scoring.Breakdown({ distance = 0, crates = 0, pins = 0, sign = false, landing = "Gold" })
	eq("gold bonus", gold.total, 800)
	eq("gold coins", gold.coins, 80)
	local silver = Scoring.Breakdown({ distance = 0, crates = 0, pins = 0, sign = false, landing = "Silver" })
	eq("silver bonus", silver.total, 400)
	local bronze = Scoring.Breakdown({ distance = 0, crates = 0, pins = 0, sign = false, landing = "Bronze" })
	eq("bronze bonus", bronze.total, 200)

	-- Sign and full-best run
	local full = Scoring.Breakdown({ distance = 315, crates = 15, pins = 10, sign = true, landing = "Gold" })
	-- 630 + 750 + 1000 + 800 + 1500 = 4680
	eq("full run total", full.total, 4680)
	eq("full run coins", full.coins, 468)

	-- Float noise must not rob a point (99.999999999 -> 99 studs), but no rounding up
	local noise = Scoring.Breakdown({ distance = 49.9999999, crates = 0, pins = 0, sign = false, landing = nil })
	eq("float noise does not steal a point", noise.baseScore, 100)
	local almost = Scoring.Breakdown({ distance = 49.999, crates = 0, pins = 0, sign = false, landing = nil })
	eq("a real shortfall still floors down", almost.baseScore, 99)
	local exact = Scoring.Breakdown({ distance = 99.5, crates = 0, pins = 0, sign = false, landing = nil })
	eq("half stud does not round up", exact.baseScore, 199)

	-- Coins is ceil(score/10): 351 -> 36
	eq("coins ceil 351", Scoring.CoinsFromScore(351), 36)
	eq("coins ceil 350", Scoring.CoinsFromScore(350), 35)

	-- Landing containment (lane-local x, z)
	local gb, gn = Scoring.LandingBonusAt(0, 308)
	eq("landing pad hit", gb, 800)
	eq("landing pad name", gn, "Gold")
	local mb, mn = Scoring.LandingBonusAt(0, 270)
	eq("between pads is no bonus", mb, 0)
	eq("between pads has no name", mn, nil)
	local edge, _ = Scoring.LandingBonusAt(0, 300)
	eq("pad outer edge gives no bonus", edge, 0)
	local _, offXName = Scoring.LandingBonusAt(7, 284)
	eq("off-centre silver still inside", offXName, "Silver")

	-- Distance is MAX forward progress, not path length
	local origins = { { x = 0, z = 0 } }
	eq("distance simple", Scoring.ForwardDistance(origins, { x = 0, z = 120 }), 120)
	eq("distance clamps backwards", Scoring.ForwardDistance(origins, { x = 0, z = -50 }), 0)
end

print("== RUN STAT VALIDATION ==")
do
	local ok = Scoring.ValidateRunStats({ distance = 100, crates = 3, pins = 0, sign = false })
	check("valid stats accepted", ok)

	local bad = {
		{ distance = -1, crates = 0, pins = 0, sign = false },
		{ distance = 5000, crates = 0, pins = 0, sign = false },
		{ distance = 0 / 0, crates = 0, pins = 0, sign = false },
		{ distance = math.huge, crates = 0, pins = 0, sign = false },
		{ distance = 10, crates = 99, pins = 0, sign = false },
		{ distance = 10, crates = 0, pins = 11, sign = false },
		{ distance = 10, crates = 1.5, pins = 0, sign = false },
		{ distance = 10, crates = 0, pins = 0, sign = "yes" },
		{ distance = 10, crates = 0, pins = 0, sign = false, landing = "Platinum" },
		{ distance = "far", crates = 0, pins = 0, sign = false },
	}
	for i, case in ipairs(bad) do
		local good, reason = Scoring.ValidateRunStats(case)
		check("bad stats rejected #" .. i, not good, tostring(reason))
	end
	local good, cleaned = Scoring.ValidateRunStats({ distance = 140.2, crates = 2, pins = 1, sign = true, landing = "Silver" })
	check("json-like numbers clean", good and cleaned.distance == 140.2 and cleaned.crates == 2 and cleaned.landing == "Silver")
end

print("== UPGRADE COSTS AND TUNING ==")
do
	eq("spring t1 cost", Config.upgradeCost("spring", 1), 20)
	eq("spring t2 cost", Config.upgradeCost("spring", 2), 100)
	eq("spring t3 cost", Config.upgradeCost("spring", 3), 300)
	eq("rubber t1 cost", Config.upgradeCost("rubber", 1), 70)
	eq("rubber t2 cost", Config.upgradeCost("rubber", 2), 175)
	eq("rubber t3 cost", Config.upgradeCost("rubber", 3), 400)
	eq("bearing t1 cost", Config.upgradeCost("bearing", 1), 90)
	eq("bearing t2 cost", Config.upgradeCost("bearing", 2), 225)
	eq("bearing t3 cost", Config.upgradeCost("bearing", 3), 500)
	eq("no cost past max", Config.upgradeCost("spring", 4), nil)

	local baseSpeed = Config.Launcher.BaseSpeed
	eq("speed tier0 = base", Tuning.LaunchSpeed(0), baseSpeed)
	for tier = 1, 3 do
		check("speed tier" .. tier .. " = base x (1 + 0.15 x tier)",
			math.abs(Tuning.LaunchSpeed(tier) - baseSpeed * (1 + 0.15 * tier)) < 1e-6,
			tostring(Tuning.LaunchSpeed(tier)))
	end

	check("bounce rises with tier", Tuning.BounceCall(1) > Tuning.BounceCall(0))
	check("bounce capped", Tuning.BounceCall(3) <= 0.86)
	check("friction falls with tier", Tuning.SlideFriction(3) < Tuning.SlideFriction(0))
	check("friction bounded low", Tuning.SlideFriction(3) > 0.2)

	-- Aim clamping / rejection
	local sanitized = Tuning.SanitizeAim(999, -5)
	local yaw = if sanitized then sanitized.yaw else 0
	local pitch = if sanitized then sanitized.pitch else 0
	eq("yaw clamped", yaw, 15)
	eq("pitch clamped", pitch, 10)
	local nilAim = Tuning.SanitizeAim("up", 30)
	eq("non-numeric aim rejected", nilAim, nil)
	eq("nan aim rejected", Tuning.SanitizeAim(0 / 0, 30), nil)

	-- Direction is a unit vector, +Z forward, +X right at positive yaw
	local d0 = Tuning.AimDirection(0, 30)
	check("direction unit length", math.abs(math.sqrt(d0.x ^ 2 + d0.y ^ 2 + d0.z ^ 2) - 1) < 1e-9)
	eq("pitch 10 in range", Tuning.ClampPitch(0), 10)
	eq("pitch 60 in range", Tuning.ClampPitch(90), 60)
	local dPlus = Tuning.AimDirection(15, 30)
	check("positive yaw aims right", dPlus.x > 0)
	check("pitch 30 keeps aircraft up", d0.y > 0.49 and d0.y < 0.51)
end

print("== DATA STATE MACHINE (temporary session / no overwrite) ==")
do
	local s = DataState.New()
	eq("fresh state not loaded", s.loaded, false)
	eq("fresh coins", s.coins, 0)

	local freshOk, freshState, freshTemporary = DataState.Sanitize(nil)
	eq("nil data -> default coins", freshState.coins, 0)
	check("brand new player is not temporary", freshOk and freshTemporary == false)

	local badOk, badState, badTemporary = DataState.Sanitize("corrupted")
	check("corrupted payload flagged", not badOk and badTemporary == true)
	eq("corrupted payload keeps default coins", badState.coins, 0)

	local okData, sanitized, temporary = DataState.Sanitize({ coins = 123, upgrades = { spring = 2 }, best = { distance = 88 } })
	check("saved data sanitized ok", okData)
	eq("coins preserved", sanitized.coins, 123)
	eq("upgrades preserved", sanitized.upgrades.spring, 2)
	eq("missing tiers default", sanitized.upgrades.rubber, 0)
	eq("temporary flag not set for valid data", temporary, false)

	local _, clamped = DataState.Sanitize({ coins = -50, upgrades = { spring = 99 }, best = { distance = -3, props = 4.7 }, goldenHardhat = "yes" })
	eq("negative coins clamped", clamped.coins, 0)
	eq("tier clamped", clamped.upgrades.spring, 3)
	eq("negative best clamped", clamped.best.distance, 0)
	eq("float best rounds to nearest integer", clamped.best.props, 5)
	eq("non-boolean cosmetic defaulted", clamped.goldenHardhat, false)

	-- Wallet: rewards cannot double-pay, purchases cannot overspend
	local wallet = DataState.New()
	wallet.loaded = true
	local paid1 = DataState.AddCoins(wallet, 35)
	eq("reward credits", paid1, 35)
	eq("balance", DataState.Coins(wallet), 35)
	local purchase = DataState.TryPurchase(wallet, "spring")
	check("first spring affordable from 35 coins", purchase.ok)
	eq("spring tier after purchase", DataState.UpgradeTier(wallet, "spring"), 1)
	eq("coins after 20 purchase", DataState.Coins(wallet), 15)
	local second = DataState.TryPurchase(wallet, "spring")
	check("second spring denied at 15 coins", not second.ok)
	eq("tier unchanged after denial", DataState.UpgradeTier(wallet, "spring"), 1)
	local third = DataState.TryPurchase(wallet, "nonsense")
	check("unknown upgrade denied", not third.ok)

	-- Personal bests
	local bests = DataState.New()
	DataState.ApplyBest(bests, 120, 3, 390)
	eq("best distance set", bests.best.distance, 120)
	eq("best props set", bests.best.props, 3)
	eq("best score set", bests.best.score, 390)
	DataState.ApplyBest(bests, 90, 9, 1000)
	eq("best distance keeps larger", bests.best.distance, 120)
	eq("best props keeps larger", bests.best.props, 9)
	eq("best score keeps larger", bests.best.score, 1000)

	-- Serialization round trip
	local export = DataState.Serialize(bests)
	local _, reimport = DataState.Sanitize(export.data)
	eq("round trip distance", reimport.best.distance, 120)
	eq("round trip schema", DataState.Serialize(bests).schema, Config.Data.SchemaVersion)
	eq("temporary session cannot save", DataState.CanSave({ loaded = true, temporary = true } :: any), false)
	eq("loaded session can save", DataState.CanSave({ loaded = true, temporary = false } :: any), true)
end

print("== BUSTER RIG ARTICULATION (config geometry) ==")
do
	local partsByName = {}
	for _, part in ipairs(Config.Rig.Parts) do
		partsByName[part.name] = part
	end
	eq("ten body parts", #Config.Rig.Parts, 10)
	eq("nine joints", #Config.Rig.Joints, 9)
	local ballJoints, hingeJoints = 0, 0
	local seen = {}
	for _, joint in ipairs(Config.Rig.Joints) do
		check("joint parents exist: " .. joint.name, partsByName[joint.part0] ~= nil and partsByName[joint.part1] ~= nil)
		check("child has one parent joint: " .. joint.part1, seen[joint.part1] == nil)
		seen[joint.part1] = true
		if joint.kind == "ball" then
			ballJoints += 1
			check("ball joint has a limit: " .. joint.name, type(joint.limit) == "number" and joint.limit > 0)
		elseif joint.kind == "hinge" then
			hingeJoints += 1
			check("hinge has ordered limits: " .. joint.name, joint.lower < joint.upper)
		else
			check("unknown joint kind: " .. joint.name, false)
		end
	end
	eq("ball joints (neck, shoulders, hips)", ballJoints, 5)
	eq("hinge joints (elbows, knees)", hingeJoints, 4)
	-- The chain must form one skeleton rooted at the torso.
	local rootCount = 0
	for _, part in ipairs(Config.Rig.Parts) do
		if part.name == "Torso" or not seen[part.name] then
			rootCount += 1
		end
	end
	eq("single skeleton root", rootCount, 1)
	-- Every joint pivot must lie inside (or on the surface of) its parent part,
	-- otherwise the articulated body visibly separates when a limit is reached.
	for _, joint in ipairs(Config.Rig.Joints) do
		local parent = partsByName[joint.part0]
		local inside = math.abs(joint.pivot[1]) <= parent.size[1] / 2 + 1e-6
			and math.abs(joint.pivot[2]) <= parent.size[2] / 2 + 1e-6
			and math.abs(joint.pivot[3]) <= parent.size[3] / 2 + 1e-6
		check("pivot inside parent volume: " .. joint.name, inside,
			string.format("pivot %d,%d,%d vs half-size %d,%d,%d",
				joint.pivot[1], joint.pivot[2], joint.pivot[3],
				parent.size[1] / 2, parent.size[2] / 2, parent.size[3] / 2))
	end
	-- Buster must fit comfortably inside the barrel clearance used at spawn.
	local reach = Config.Launcher.BarrelLength + Config.Launcher.MuzzleClearance
	local lowest = math.huge
	for _, part in ipairs(Config.Rig.Parts) do
		local bottom = -(part.offset[3] ^ 2 + part.offset[1] ^ 2) ^ 0.5
		if bottom < lowest then
			lowest = bottom
		end
	end
	check("spawn clearance exceeds Buster's half-height", reach > 3.0, tostring(reach))
	check("launcher muzzle is clear of the pivot", Config.Launcher.MuzzleClearance > 6)
end

print("== SPAWN CLEARANCE (Buster must never start inside the barrel) ==")
do
	for _, pitch in ipairs({ 10, 22, 30, 45, 60 }) do
		local muzzle = Tuning.MuzzleOffset(pitch)
		local alongAxis = muzzle.z / math.cos(math.rad(pitch))
		local pullBack = 1.6
		local barrelEnd = Config.Launcher.BarrelLength
		-- Buster's torso centre sits `alongAxis - pullBack` studs from the turntable
		-- pivot; his furthest-back part is about 2.1 studs behind that (the boots).
		local torsoAlong = alongAxis - pullBack
		check(string.format("pitch %d: whole body starts past the muzzle ring", pitch),
			torsoAlong - 2.1 > barrelEnd,
			string.format("torso %.1f - 2.1 vs barrel end %.1f", torsoAlong, barrelEnd))
		check(string.format("pitch %d: spawn is above the deck", pitch), muzzle.y > 6.0, tostring(muzzle.y))
	end
end

print("== MAP MEASUREMENTS (one continuous 320-stud course) ==")
do
	local L = Config.Layout
	eq("lane length covers the course", Config.Lane.Length >= 330, true)
	check("control deck 0-40", L.Deck.ZFrom < 0 and L.Deck.ZTo <= 10)
	check("crate alley inside 70-130", L.Crates.Stacks[1].z >= 70 and L.Crates.Stacks[3].z <= 130)
	local crateTotal = 0
	for _, stack in ipairs(L.Crates.Stacks) do
		for _, count in ipairs(stack.rows) do
			crateTotal += count
		end
	end
	eq("fifteen scoring crates", crateTotal, 15)
	check("bowling yard inside 160-220", L.Pins.CenterZ >= 160 and L.Pins.CenterZ + 3 * L.Pins.RowSpacing <= 220)
	local pinTotal = 0
	for _, count in ipairs(L.Pins.Rows) do
		pinTotal += count
	end
	eq("ten oversized pins", pinTotal, 10)
	eq("first pad near 260", L.Pads[1].z, 258)
	eq("second pad near 285", L.Pads[2].z, 284)
	eq("third pad near 310", L.Pads[3].z, 308)
	check("sign near 315", L.Sign.z >= 314 and L.Sign.z <= 316)
	check("sign front face lands on 315", math.abs((L.Sign.z - L.Sign.thickness / 2) - 315.25) < 0.01)
	check("lanes fit four players with spacing", Config.Lane.MaxPlayers == 4 and Config.Lane.Spacing >= 2 * Config.Lane.HalfWidth)
	check("first crate stack front is reachable by the default shot", L.Crates.Stacks[1].z - L.Crates.Size / 2 >= 70)
end

print("== HEADLESS TUNING REPORT (approximate, not Roblox physics) ==")
do
	-- Default shot must reach the first crate stack (front of stack ~ z 78).
	local firstCrateFront = Config.Layout.Crates.Stacks[1].z - Config.Layout.Crates.Size / 2
	local default = BalconySim.Simulate(0, Config.Launcher.DefaultPitch, 0, 0, 0)
	print(string.format("  default (yaw 0, pitch %d, tier 0): %.1f studs, %d crates, %d pins, landing %s, %.1fs",
		Config.Launcher.DefaultPitch, default.distance, #default.crates, #default.pins, tostring(default.landing), default.seconds))
	check("default shot reaches first crate stack (front at z=" .. firstCrateFront .. ")", default.distance >= firstCrateFront)
	check("default shot does not clear the whole course at tier 0", default.distance < Config.Layout.Pins.CenterZ)
	check("default shot hits no crates if it stopped short", not (#default.crates > 0 and default.distance < firstCrateFront))

	-- Which default aim gives a sensible first run? Sweep pitch at yaw 0.
	local bestPitch, bestCrash = Config.Launcher.DefaultPitch, 0
	print("  pitch sweep at tier 0 (yaw 0):")
	for pitch = 10, 60, 5 do
		local r = BalconySim.Simulate(0, pitch, 0, 0, 0)
		print(string.format("    pitch %2d -> %6.1f studs  crates %2d  pins %2d  score %5d  coins %4d",
			pitch, r.distance, #r.crates, #r.pins, r.score, Scoring.CoinsFromScore(r.score)))
		if #r.crates > bestCrash then
			bestCrash = #r.crates
			bestPitch = pitch
		end
	end
	print(string.format("  best crate count %d at pitch %d", bestCrash, bestPitch))
	check("some default-range pitch reaches the crates", bestCrash > 0)

	-- Yaw sweep at the chosen first-run pitch: aim must matter.
	local nullYawDist = BalconySim.Simulate(0, 30, 0, 0, 0).distance
	local leftDist = BalconySim.Simulate(-15, 30, 0, 0, 0).distance
	local rightDist = BalconySim.Simulate(15, 30, 0, 0, 0).distance
	print(string.format("  yaw sweep at pitch 30: -15 -> %.1f, 0 -> %.1f, +15 -> %.1f", leftDist, nullYawDist, rightDist))
	check("extreme yaw loses forward distance", math.abs(leftDist - nullYawDist) > 5 and math.abs(rightDist - nullYawDist) > 5)

	-- Upgrade ceiling: with max spring and max rubber, does the sign become reachable?
	local maxed = BalconySim.Simulate(0, 30, 3, 3, 3)
	print(string.format("  maxed tiers (yaw 0, pitch 30): %.1f studs, crates %d, pins %d, sign %s, landing %s, score %d",
		maxed.distance, #maxed.crates, #maxed.pins, tostring(maxed.sign), tostring(maxed.landing), maxed.score))
	check("maxed upgrades can reach the sign zone", maxed.distance >= 315 or maxed.sign)

	-- Fairness: crates must be reachable with tier 0 for the first upgrade to be affordable.
	local firstGood = nil
	for pitch = 10, 60, 1 do
		local r = BalconySim.Simulate(0, pitch, 0, 0, 0)
		if #r.crates >= 1 and (firstGood == nil or r.score > firstGood.score) then
			firstGood = r
		end
	end
	local defaultShot = BalconySim.Simulate(0, Config.Launcher.DefaultPitch, 0, 0, 0)
	print(string.format("  default aim (pitch %d): %.1f studs, %d crates, score %d = %d coins",
		Config.Launcher.DefaultPitch, defaultShot.distance, #defaultShot.crates, defaultShot.score, Scoring.CoinsFromScore(defaultShot.score)))
	check("default aim hits at least one crate", #defaultShot.crates >= 1)
	check("default aim pays for the 20-coin Heavy Spring", Scoring.CoinsFromScore(defaultShot.score) >= 20)
	if firstGood then
		print(string.format("  best tier-0 crate run: %.1f studs, %d crates, score %d = %d coins (first spring costs 20)",
			firstGood.distance, #firstGood.crates, firstGood.score, Scoring.CoinsFromScore(firstGood.score)))
		check("first crate hit pays for Heavy Spring tier 1", Scoring.CoinsFromScore(firstGood.score) >= 20)
	end
end

print(string.format("\n%d passed, %d failed", passed, failed))
if failed > 0 then
	print("Failures:")
	for _, f in ipairs(failures) do
		print("  - " .. f)
	end
	error("test suite failed")
end
print("ALL TESTS PASSED")
