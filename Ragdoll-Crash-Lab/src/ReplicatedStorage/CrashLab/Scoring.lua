--!nocheck
-- Scoring.lua  (ModuleScript, ReplicatedStorage/CrashLab/Scoring)
-- The single source of truth for score and coins.
--   Score = floor(distance * 2) + crates*50 + pins*100 + landingBonus + signBonus
--   Coins = ceil(score / 10)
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

-- distance: max forward horizontal studs from the launch origin
-- landing: nil | "Bronze" | "Silver" | "Gold"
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
	r.crates = count(crates, 15)
	r.pins = count(pins, 10)
	r.cratePoints = r.crates * S.crate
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
function Scoring.examples()
	return {
		{ text = "100 studs + 3 crates", result = Scoring.compute(100, 3, 0, nil, false) },
		{ text = "180 studs + 8 pins", result = Scoring.compute(180, 0, 8, nil, false) },
	}
end

return Scoring
