local function check(name, got, want) print((got == want and "PASS " or "FAIL ") .. name .. " got=" .. tostring(got) .. " want=" .. tostring(want)) end
local a = Scoring.compute(100, 3, 0, nil, false)
check("100 studs + 3 crates score", a.total, 350); check("coins", a.coins, 35)
local b = Scoring.compute(180, 0, 8, nil, false)
check("180 studs + 8 pins score", b.total, 1160); check("coins", b.coins, 116)
local c = Scoring.compute(310.37, 15, 10, "Gold", true)
check("max-ish", c.total, 620 + 750 + 1000 + 800 + 1500); check("coins", c.coins, math.ceil(c.total/10))
local d = Scoring.compute(70.5, 1, 0, nil, false)
check("first crate 70.5 total", d.total, 191); check("first crate coins", d.coins, 20)
local e = Scoring.compute(-5, 99, 99, "Fake", false)
check("clamped crates", e.crates, 15); check("clamped pins", e.pins, 10); check("no fake landing", e.landing, nil); check("neg distance", e.distance, 0)
check("0.4 studs scores 0 (floor(0.8)=0)", Scoring.compute(0.4,0,0).coins, 0)
check("zero", Scoring.compute(0,0,0).coins, 0)
check("examples 1", Scoring.examples()[1].result.coins, 35)
check("examples 2", Scoring.examples()[2].result.total, 1160)

-------------------------------------------------------------------------------------------------
-- STAGE 3: crate tiers. A crate's value comes from its tier, and crate points are a SUM of
-- per-crate values -- never crates * one universal number.
-------------------------------------------------------------------------------------------------
local cfg3 = MODS.Config and MODS.Config.Scoring

-- 1. the tier table itself
check("three crate tiers exist", cfg3 and #cfg3.crateTiers or 0, 3)
check("near is 50", Scoring.crateValue("Near"), 50)
check("mid is 75", Scoring.crateValue("Mid"), 75)
check("far is 100", Scoring.crateValue("Far"), 100)
check("an unknown tier falls back to the base value", Scoring.crateValue("Nonsense"), 50)
check("a nil tier falls back to the base value", Scoring.crateValue(nil), 50)

-- 2. three of a kind: each tier pays its own rate, three times
check("3 near = 150", Scoring.cratePoints({ { tier = "Near" }, { tier = "Near" }, { tier = "Near" } }), 150)
check("3 mid = 225", Scoring.cratePoints({ { tier = "Mid" }, { tier = "Mid" }, { tier = "Mid" } }), 225)
check("3 far = 300", Scoring.cratePoints({ { tier = "Far" }, { tier = "Far" }, { tier = "Far" } }), 300)

-- 3. the mixed case: this is the one a universal multiplier gets WRONG.
--    3 near + 3 mid + 3 far = 150 + 225 + 300 = 675. A universal 50 would say 450; a universal
--    75 would say 675 by coincidence but be wrong for every other mix. Assert the SUM.
local mixed = {
	{ tier = "Near" }, { tier = "Near" }, { tier = "Near" },
	{ tier = "Mid" }, { tier = "Mid" }, { tier = "Mid" },
	{ tier = "Far" }, { tier = "Far" }, { tier = "Far" },
}
local mixedPts, mixedCount = Scoring.cratePoints(mixed)
check("mixed 3+3+3 = 675", mixedPts, 675)
check("mixed counts 9 crates", mixedCount, 9)

-- 4. a deliberately lopsided mix, where every universal value is wrong
local lopsided = { { tier = "Far" }, { tier = "Far" }, { tier = "Far" }, { tier = "Near" } }
check("3 far + 1 near = 350", Scoring.cratePoints(lopsided), 350)
check("...which is NOT 4 x 50", Scoring.cratePoints(lopsided) == 4 * 50, false)
check("...and NOT 4 x 75", Scoring.cratePoints(lopsided) == 4 * 75, false)
check("...and NOT 4 x 100", Scoring.cratePoints(lopsided) == 4 * 100, false)

-- 5. a count-only caller is charged the LOWEST tier, never the highest
local countPts = Scoring.cratePoints(3)
check("count-only charges the lowest tier", countPts, 150)

-- 6. the full pipeline: distance points plus tiered crates
local farRun = Scoring.compute(150, { { tier = "Far" }, { tier = "Far" }, { tier = "Far" } }, 0, nil, false)
check("150 studs + 3 far = 300 distance + 300 crates", farRun.total, 600)
check("...and 60 coins", farRun.coins, 60)
local nearRun = Scoring.compute(150, { { tier = "Near" }, { tier = "Near" }, { tier = "Near" } }, 0, nil, false)
check("150 studs + 3 near = 450", nearRun.total, 450)
check("far run beats near run for the same distance", farRun.total > nearRun.total, true)
check("the difference is exactly the tier spread", farRun.total - nearRun.total, 150)

-- 7. the documented examples still hold (single-tier, checkable by hand)
check("example 1: 100 studs + 3 near = 350", Scoring.examples()[1].result.total, 350)
check("example 1 coins = 35", Scoring.examples()[1].result.coins, 35)
check("example 2: 180 studs + 8 pins = 1160", Scoring.examples()[2].result.total, 1160)
check("tier example: 150 studs + 3/3/3 = 975", Scoring.tierExample().result.total, 975)

-- 8. a tier list is capped at 15 crates, so a hostile list cannot inflate the payout
local huge = {}
for i = 1, 40 do huge[i] = { tier = "Far" } end
check("a 40-crate list is capped at 15", Scoring.cratePoints(huge), 1500)

-- 9. pins and landing are untouched by the crate change
local withLanding = Scoring.compute(0, { { tier = "Far" } }, 0, "Gold", false)
check("landing bonus is unchanged", withLanding.landingBonus, 800)
check("pins are still 100 each", Scoring.compute(0, 0, 4, nil, false).pinPoints, 400)
check("the sign is still 1500", Scoring.compute(0, 0, 0, nil, true).signBonus, 1500)

-- 10. cratePoints is reported separately from the count, and the count is right
local r10 = Scoring.compute(0, mixed, 0, nil, false)
check("the breakdown reports the crate count", r10.crates, 9)
check("the breakdown reports the crate points", r10.cratePoints, 675)
check("props counts crates", r10.props, 9)

print("\nCRATE TIER CHECKS DONE")

-------------------------------------------------------------------------------------------------
-- STAGE 3 balance sanity: a farther run can never pay less than a nearer one, tier for tier.
-- This is the property that makes "distant targets pay more" true rather than merely intended.
-------------------------------------------------------------------------------------------------
do
	local function pts(d, list)
		return Scoring.compute(d, list, 0, nil, false).total
	end
	local near3 = { { tier = "Near" }, { tier = "Near" }, { tier = "Near" } }
	local mid3 = { { tier = "Mid" }, { tier = "Mid" }, { tier = "Mid" } }
	local far3 = { { tier = "Far" }, { tier = "Far" }, { tier = "Far" } }
	-- same distance, higher tier => strictly more
	check("at 150 studs, mid beats near", pts(150, mid3) > pts(150, near3), true)
	check("at 150 studs, far beats mid", pts(150, far3) > pts(150, mid3), true)
	-- farther distance, same tier => strictly more
	check("near pays more at 100 than at 80", pts(100, near3) > pts(80, near3), true)
	-- the strongest far run beats the strongest near run reachable at the same distance
	check("the far stack is worth more than the near stack", pts(172, far3) > pts(172, near3), true)
	-- and a full 15-crate sweep is bounded: no run can pay more than 15 far crates + distance + sign
	local all15 = {}
	for i = 1, 15 do all15[i] = { tier = "Far" } end
	local ceiling = Scoring.compute(335, all15, 10, "Gold", true)
	check("the theoretical maximum is bounded", ceiling.total, 670 + 1500 + 1000 + 800 + 1500)
end

-- the tier metadata the course builder and the client both rely on
do
	local tiers = Scoring.crateTiers or (MODS.Config and MODS.Config.Scoring.crateTiers)
	check("the tier table is ordered near -> far", tiers[1].distance < tiers[2].distance and tiers[2].distance < tiers[3].distance, true)
	check("tier points rise with distance", tiers[1].points < tiers[2].points and tiers[2].points < tiers[3].points, true)
	check("every tier has a colour", tiers[1].color ~= nil and tiers[2].color ~= nil and tiers[3].color ~= nil, true)
	check("every tier has a pre-impact label", tiers[1].label ~= nil and tiers[2].label ~= nil and tiers[3].label ~= nil, true)
end
