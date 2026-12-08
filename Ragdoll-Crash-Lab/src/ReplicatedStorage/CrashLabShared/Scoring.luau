--!strict
--[[
	RAGDOLL CRASH LAB — Scoring.luau
	ONE SOURCE OF TRUTH for every number the player sees.

	Score = floor(distance * 2) + unique direct-hit prop points + one landing bonus
	Distance = MAXIMUM FORWARD HORIZONTAL distance reached (studs) from the lane's
	           launch origin. Never total path length, never vertical height.
	Crate = 50 (once per prop per run), Pin = 100 (once per prop per run)
	Landing bonus (at most one): Bronze 200, Silver 400, Gold 800
	Final sign = 1500 (once per run)
	Coins = ceil(score / 10)

	The server builds the run record with these helpers, the summary UI renders the
	breakdown with these helpers, and the tests in /tests verify the examples.

	Pure module: no Roblox globals, so it can run in the Luau CLI test harness.
]]

local Config = require("./Config")

local Scoring = {}

export type RunStats = {
	distance: number,
	crates: number,
	pins: number,
	sign: boolean,
	landing: string?, -- "Bronze" | "Silver" | "Gold" | nil
}

export type Breakdown = {
	distance: number,
	baseScore: number,
	cratePoints: number,
	pinPoints: number,
	propPoints: number,
	landingBonus: number,
	landingPad: string?,
	signPoints: number,
	total: number,
	coins: number,
}

local function floorWithGuard(value: number): number
	-- Guard only against float noise from CFrame/position readback (e.g. 99.99999999),
	-- never a cosmetic bump: the epsilon is 1e-6 of a stud.
	return math.floor(value * (1 + 0) + Config.Scoring.DistanceEpsilon)
end

-- Coins = ceil(score / 10). Integer-safe.
function Scoring.CoinsFromScore(score: number): number
	local s = math.max(0, math.floor(score + 0.5))
	return math.ceil(s / Config.Scoring.CoinsDivisor)
end

-- Floor of a distance in studs (display helper; uses the same guard as scoring).
function Scoring.FloorDistance(distance: number): number
	if distance ~= distance or distance == math.huge or distance == -math.huge then
		return 0
	end
	return floorWithGuard(distance)
end

-- Landing bonus lookup for a final resting position in lane-local space.
-- Pads are concentric circles centred on the lane centre line. Nearest pad that
-- contains the point wins; returns (bonus, padName) or (0, nil).
function Scoring.LandingBonusAt(localX: number, localZ: number): (number, string?)
	local bestBonus, bestName, bestDist = 0, nil :: string?, math.huge
	for _, pad in ipairs(Config.Layout.Pads) do
		local dx = localX
		local dz = localZ - pad.z
		local dist = math.sqrt(dx * dx + dz * dz)
		if dist <= pad.radius and dist < bestDist then
			local bonus = (Config.Scoring.LandingBonus :: any)[pad.name]
			if bonus then
				bestBonus, bestName, bestDist = bonus, pad.name, dist
			end
		end
	end
	return bestBonus, bestName
end

-- Maximum forward horizontal progress over a set of origin points.
-- origins: array of {x, z}; point: {x, z}. Forward is +Z (lane-local).
function Scoring.ForwardDistance(origins: { { x: number, z: number } }, point: { x: number, z: number }): number
	local best = 0
	for _, origin in ipairs(origins) do
		local forward = point.z - origin.z
		if forward > best then
			best = forward
		end
	end
	return math.max(0, best)
end

-- Lateral offset from the lane centre line (for pad containment).
function Scoring.LocalX(point: { x: number }): number
	return point.x
end

-- The one and only score computation.
function Scoring.Breakdown(run: RunStats): Breakdown
	local distance = math.max(0, run.distance or 0)
	local crates = math.max(0, math.floor((run.crates or 0) + 0.5))
	local pins = math.max(0, math.floor((run.pins or 0) + 0.5))
	local baseScore = floorWithGuard(distance * Config.Scoring.ForwardMultiplier)
	local cratePoints = crates * Config.Scoring.CratePoints
	local pinPoints = pins * Config.Scoring.PinPoints
	local landingBonus = 0
	local landingPad: string? = nil
	if run.landing then
		landingBonus = (Config.Scoring.LandingBonus :: any)[run.landing] or 0
		if landingBonus > 0 then
			landingPad = run.landing
		end
	end
	local signPoints = 0
	if run.sign then
		signPoints = Config.Scoring.SignPoints
	end
	local total = baseScore + cratePoints + pinPoints + landingBonus + signPoints
	return {
		distance = distance,
		baseScore = baseScore,
		cratePoints = cratePoints,
		pinPoints = pinPoints,
		propPoints = cratePoints + pinPoints,
		landingBonus = landingBonus,
		landingPad = landingPad,
		signPoints = signPoints,
		total = total,
		coins = Scoring.CoinsFromScore(total),
	}
end

-- Ordered rows for summary UI. UI must render these, not recompute.
function Scoring.BreakdownRows(run: RunStats): { { label: string, value: string, detail: string } }
	local b = Scoring.Breakdown(run)
	local rows = {
		{
			label = "DISTANCE",
			value = string.format("%d STUDS", Scoring.FloorDistance(b.distance)),
			detail = string.format("floor(%d x 2) = %d points", Scoring.FloorDistance(b.distance), b.baseScore),
		},
		{
			label = "TARGET POINTS",
			value = tostring(b.propPoints),
			detail = string.format("%d crates x %d + %d pins x %d", run.crates or 0, Config.Scoring.CratePoints, run.pins or 0, Config.Scoring.PinPoints),
		},
	}
	if b.signPoints > 0 then
		table.insert(rows, {
			label = "SIGN BROKEN",
			value = "+" .. tostring(b.signPoints),
			detail = "CERTIFIED UNBREAKABLE* was not",
		})
	end
	table.insert(rows, {
		label = "LANDING BONUS",
		value = if b.landingBonus > 0 then string.format("%s +%d", b.landingPad or "", b.landingBonus) else "NONE",
		detail = "Bronze 200 / Silver 400 / Gold 800",
	})
	table.insert(rows, {
		label = "RUN SCORE",
		value = tostring(b.total),
		detail = string.format("%d + %d + %d + %d = %d", b.baseScore, b.propPoints, b.signPoints, b.landingBonus, b.total),
	})
	table.insert(rows, {
		label = "COINS EARNED",
		value = "+" .. tostring(b.coins),
		detail = string.format("ceil(%d / %d) = %d", b.total, Config.Scoring.CoinsDivisor, b.coins),
	})
	return rows
end

-- Server-side shape validation for client-submitted run statistics.
-- Returns ok, cleaned-run-or-reason. The server still recomputes the score from
-- these cleaned numbers, so a lying client cannot change the payout formula.
function Scoring.ValidateRunStats(stats: any): (boolean, any)
	if type(stats) ~= "table" then
		return false, "stats must be a table"
	end
	local distance = stats.distance
	if type(distance) ~= "number" or distance ~= distance then
		return false, "distance invalid"
	end
	if distance < 0 or distance > Config.Lane.Length then
		return false, "distance out of range"
	end
	if distance == math.huge or distance == -math.huge then
		return false, "distance out of range"
	end
	local crates = stats.crates
	if type(crates) ~= "number" or crates < 0 or crates > 15 or crates ~= math.floor(crates) then
		return false, "crates out of range"
	end
	local pins = stats.pins
	if type(pins) ~= "number" or pins < 0 or pins > 10 or pins ~= math.floor(pins) then
		return false, "pins out of range"
	end
	local sign = stats.sign
	if type(sign) ~= "boolean" then
		return false, "sign flag invalid"
	end
	local landing = stats.landing
	if landing ~= nil then
		if type(landing) ~= "string" then
			return false, "landing invalid"
		end
		if (Config.Scoring.LandingBonus :: any)[landing] == nil then
			return false, "unknown landing pad"
		end
	end
	return true, {
		distance = distance,
		crates = crates,
		pins = pins,
		sign = sign,
		landing = landing,
	}
end

-- Personal bests: higher is better for all three tracked stats.
function Scoring.BetterBest(current: number, candidate: number): boolean
	return candidate > current
end

return Scoring
