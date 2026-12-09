--!nocheck
-- Scoring.lua  (ModuleScript, ReplicatedStorage/CrashLab/Scoring)
-- The single source of truth for score and coins.
--
--   Score = floor(distance * 2) + cratePoints + pins*100 + landingBonus + signBonus
--   Coins = ceil(score / 10)
--
-- cratePoints is a SUM OF PER-CRATE VALUES, never crates*constant. Since Stage 3 a crate's value
-- depends on which stack it belongs to (near 50 / mid 75 / far 100), so three near crates and
-- three far crates are worth very different amounts. The server stamps each crate's value onto its
-- model as an attribute and reads it back on impact, so the value is never supplied by a client.
--
-- Server uses it to pay out; client uses it for live score, results and examples.

local Config = require(script.Parent.Config)

local Scoring = {}

local function count(n, max)
	n = tonumber(n) or 0
	if n ~= n then
		n = 0
	end
	return math.clamp(math.floor(n), 0, max)
end

--- The value of one crate of a given tier id. Falls back to `Config.Scoring.crate` for a crate with
--- no tier (an older saved replay, or a prop that was never stamped), so nothing can score nothing.
function Scoring.crateValue(tierId)
	local tiers = Config.Scoring.crateTiers
	if tierId and tiers then
		for _, t in ipairs(tiers) do
			if t.id == tierId then
				return t.points
			end
		end
	end
	return Config.Scoring.crate
end

--- Total points for a set of crates.
---
--- `crates` accepted forms, in order of preference:
---   * a LIST of { tier } entries (or of tier id strings) — summed per crate, exact
---   * a plain count (number) — NOT multiplied by one universal value; each slot is assumed to be
---     the lowest tier, which is the conservative reading and can never overpay
---
--- The list form is what the server uses. The number form exists so an older client that only sends
--- a count still produces a sane, non-inflated breakdown.
function Scoring.cratePoints(crates)
	local S = Config.Scoring
	if type(crates) == "table" then
		local total, n = 0, 0
		for _, c in ipairs(crates) do
			if n >= 15 then
				break
			end
			local tierId = type(c) == "table" and c.tier or c
			total = total + Scoring.crateValue(tierId)
			n = n + 1
		end
		return total, n
	end
	-- Conservative count-only path: charge the LOWEST tier for every crate.
	local n = count(crates, 15)
	local lowest = math.huge
	for _, t in ipairs(S.crateTiers or {}) do
		if t.points < lowest then
			lowest = t.points
		end
	end
	if lowest == math.huge then
		lowest = S.crate
	end
	return n * lowest, n
end

-- distance: max forward horizontal studs from the launch origin
-- crates:   a list of { tier = "Near"|"Mid"|"Far" } (preferred) or a plain count
-- pins:     count
-- landing:  nil | "Bronze" | "Silver" | "Gold"
function Scoring.compute(distance, crates, pins, landing, signBroken)
	local S = Config.Scoring
	distance = tonumber(distance) or 0
	if distance ~= distance or distance < 0 then
		distance = 0
	end
	-- distance is floored to 0.1 stud once, so what the UI shows is what is scored.
	distance = math.floor(distance * 10 + 1e-6) / 10

	local r = {}
	r.distance = distance
	r.distancePoints = math.floor(distance * S.distanceMultiplier + 1e-6)
	r.cratePoints, r.crates = Scoring.cratePoints(crates)
	r.pins = count(pins, 10)
	r.pinPoints = r.pins * S.pin
	r.landing = S.landing[landing] and landing or nil
	r.landingBonus = r.landing and S.landing[r.landing] or 0
	r.signBroken = signBroken == true
	r.signBonus = r.signBroken and S.sign or 0
	r.props = r.crates + r.pins + (r.signBroken and 1 or 0)
	r.total = r.distancePoints + r.cratePoints + r.pinPoints + r.landingBonus + r.signBonus
	r.coins = math.ceil(r.total / S.coinDivisor)
	return r
end

-- The two worked examples from the design brief (used by the in-game help panel).
-- Each stays a single-tier case so the arithmetic is checkable by hand:
--   100 studs + 3 NEAR crates  = 200 + 150 = 350
--   180 studs + 8 pins         = 360 + 800 = 1160
function Scoring.examples()
	return {
		{ text = "100 studs + 3 near crates", result = Scoring.compute(100, { { tier = "Near" }, { tier = "Near" }, { tier = "Near" } }, 0, nil, false) },
		{ text = "180 studs + 8 pins", result = Scoring.compute(180, 0, 8, nil, false) },
	}
end

-- A mixed-tier worked example for the help panel, showing that the sum is per-crate.
--   150 studs + 3 near + 3 mid + 3 far = 300 + (150 + 225 + 300) = 975
function Scoring.tierExample()
	local crateList = {}
	for _ = 1, 3 do
		crateList[#crateList + 1] = { tier = "Near" }
	end
	for _ = 1, 3 do
		crateList[#crateList + 1] = { tier = "Mid" }
	end
	for _ = 1, 3 do
		crateList[#crateList + 1] = { tier = "Far" }
	end
	return { text = "150 studs + 3 near + 3 mid + 3 far", result = Scoring.compute(150, crateList, 0, nil, false) }
end

return Scoring
