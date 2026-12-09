--!nonstrict
--[[
	RAGDOLL CRASH LAB — dump_trajectories.luau (headless)
	Prints ONE JSON object on stdout containing:
	  * the map/layout numbers from Config (so a renderer can draw the real course),
	  * a handful of trajectory arcs + predicted results from Preview/BalconySim,
	    i.e. exactly the maths the game runs.
	Used by tools/render_preview.py. Run: luau tools/dump_trajectories.luau

	This is a read-only reporting tool: it never changes game state and the game
	itself does not need it.
]]

local Shared = "../src/ReplicatedStorage/CrashLabShared/"
local Config = require(Shared .. "Config")
local Scoring = require(Shared .. "Scoring")
local Preview = require(Shared .. "Preview")
local Tuning = require(Shared .. "Tuning")
local BalconySim = require(Shared .. "BalconySim")

---------------------------------------------------------------------------
-- tiny JSON encoder (objects keep key order via an array of pairs)
---------------------------------------------------------------------------
local encode

local function quote(s: string): string
	return '"' .. s:gsub('[%c"\\]', function(c)
		if c == '"' then return '\\"' end
		if c == "\\" then return "\\\\" end
		if c == "\n" then return "\\n" end
		return string.format("\\u%04x", c:byte())
	end) .. '"'
end

encode = function(value: any): string
	local kind = type(value)
	if kind == "nil" then
		return "null"
	elseif kind == "boolean" then
		return if value then "true" else "false"
	elseif kind == "number" then
		if value ~= value or value == math.huge or value == -math.huge then
			return "null"
		end
		return string.format("%.4f", value):gsub("%.?0+$", "")
	elseif kind == "string" then
		return quote(value)
	elseif kind == "table" then
		if value.__ordered then
			local parts = {}
			for _, pair in ipairs(value.__ordered) do
				table.insert(parts, quote(pair[1]) .. ":" .. encode(pair[2]))
			end
			return "{" .. table.concat(parts, ",") .. "}"
		end
		local parts = {}
		for i, v in ipairs(value) do
			parts[i] = encode(v)
		end
		return "[" .. table.concat(parts, ",") .. "]"
	end
	return "null"
end

local function obj(pairs: { [number]: any }): any
	return { __ordered = pairs }
end

---------------------------------------------------------------------------
-- layout from Config
---------------------------------------------------------------------------
local L = Config.Layout

local crateStacks = {}
for _, stack in ipairs(L.Crates.Stacks) do
	table.insert(crateStacks, obj({
		{ "z", stack.z },
		{ "x", stack.x },
		{ "rows", stack.rows },
	}))
end

local pads = {}
for _, pad in ipairs(L.Pads) do
	table.insert(pads, obj({
		{ "name", pad.name },
		{ "z", pad.z },
		{ "radius", pad.radius },
		{ "color", pad.color },
		{ "bonus", Config.Scoring.LandingBonus[pad.name] },
	}))
end

local layout = obj({
	{ "laneLength", Config.Lane.Length },
	{ "laneWidth", Config.Lane.Width },
	{ "laneHalfWidth", Config.Lane.HalfWidth },
	{ "backstopZ", Config.Lane.BackstopZ },
	{ "deckFrom", L.Deck.ZFrom },
	{ "deckTo", L.Deck.ZTo },
	{ "deckRaise", L.Deck.Raise },
	{ "markers", L.LaneMarkers },
	{ "coneStart", L.ConeStartZ },
	{ "coneEnd", L.ConeEndZ },
	{ "coneSpacing", L.ConeSpacing },
	{ "crateSize", L.Crates.Size },
	{ "crates", crateStacks },
	{ "pin", obj({
		{ "centerZ", L.Pins.CenterZ },
		{ "rows", L.Pins.Rows },
		{ "rowSpacing", L.Pins.RowSpacing },
		{ "pinSpacing", L.Pins.PinSpacing },
		{ "height", L.Pins.Height },
		{ "radius", L.Pins.Radius },
		{ "bodyFraction", L.Pins.BodyFraction },
	}) },
	{ "pads", pads },
	{ "sign", obj({
		{ "z", L.Sign.z },
		{ "width", L.Sign.boardWidth },
		{ "height", L.Sign.boardHeight },
		{ "postHeight", L.Sign.postHeight },
		{ "thickness", L.Sign.thickness },
	}) },
	{ "launcher", obj({
		{ "pivotY", Config.Launcher.PivotY },
		{ "barrelLength", Config.Launcher.BarrelLength },
		{ "baseSpeed", Config.Launcher.BaseSpeed },
		{ "defaultYaw", Config.Launcher.DefaultYaw },
		{ "defaultPitch", Config.Launcher.DefaultPitch },
		{ "yawMin", Config.Launcher.YawMin },
		{ "yawMax", Config.Launcher.YawMax },
		{ "pitchMin", Config.Launcher.PitchMin },
		{ "pitchMax", Config.Launcher.PitchMax },
	}) },
	{ "scoring", obj({
		{ "forwardMultiplier", Config.Scoring.ForwardMultiplier },
		{ "cratePoints", Config.Scoring.CratePoints },
		{ "pinPoints", Config.Scoring.PinPoints },
		{ "signPoints", Config.Scoring.SignPoints },
		{ "coinsDivisor", Config.Scoring.CoinsDivisor },
		{ "bronze", Config.Scoring.LandingBonus.Bronze },
		{ "silver", Config.Scoring.LandingBonus.Silver },
		{ "gold", Config.Scoring.LandingBonus.Gold },
	}) },
	{ "colors", (function()
		local out = {}
		for name, rgb in pairs(Config.Colors) do
			table.insert(out, obj({ { name, rgb } }))
		end
		return out
	end)() },
	{ "rig", Config.Rig },
})

---------------------------------------------------------------------------
-- trajectories: Preview arcs + BalconySim predictions
---------------------------------------------------------------------------
local shots = {
	{ label = "tier 0 · pitch 12°", yaw = 0, pitch = 12, spring = 0, rubber = 0, bearing = 0 },
	{ label = "tier 0 · pitch 22° (default)", yaw = 0, pitch = 22, spring = 0, rubber = 0, bearing = 0 },
	{ label = "tier 0 · pitch 45°", yaw = 0, pitch = 45, spring = 0, rubber = 0, bearing = 0 },
	{ label = "tier 0 · yaw +15°", yaw = 15, pitch = 22, spring = 0, rubber = 0, bearing = 0 },
	{ label = "spring 1 · pitch 30°", yaw = 0, pitch = 30, spring = 1, rubber = 0, bearing = 0 },
	{ label = "spring 2 + rubber 1 + bearing 1", yaw = 0, pitch = 28, spring = 2, rubber = 1, bearing = 1 },
	{ label = "spring 3 · pitch 30°", yaw = 0, pitch = 30, spring = 3, rubber = 3, bearing = 3 },
}

local trajectories = {}
for _, shot in ipairs(shots) do
	local arc = Preview.SimulateArc(shot.yaw, shot.pitch, shot.spring)
	local points = {}
	for i = 1, #arc.points, 3 do
		local p = arc.points[i]
		table.insert(points, { p.x, p.y, p.z })
	end
	local last = arc.landing
	table.insert(points, { last.x, last.y, last.z })
	local simulated = BalconySim.Simulate(shot.yaw, shot.pitch, shot.spring, shot.rubber, shot.bearing)
	local breakdown = Scoring.Breakdown({
		distance = simulated.distance,
		crates = #simulated.crates,
		pins = #simulated.pins,
		sign = simulated.sign,
		landing = simulated.landing,
	})
	table.insert(trajectories, obj({
		{ "label", shot.label },
		{ "yaw", shot.yaw },
		{ "pitch", shot.pitch },
		{ "speed", Tuning.LaunchSpeed(shot.spring) },
		{ "arc", points },
		{ "landing", { last.x, last.y, last.z } },
		{ "simulated", obj({
			{ "distance", simulated.distance },
			{ "crates", #simulated.crates },
			{ "crateIds", simulated.crates },
			{ "pins", #simulated.pins },
			{ "pinIds", simulated.pins },
			{ "sign", simulated.sign },
			{ "landing", simulated.landing },
			{ "score", breakdown.total },
			{ "coins", breakdown.coins },
			{ "baseScore", breakdown.baseScore },
			{ "propPoints", breakdown.propPoints },
			{ "landingBonus", breakdown.landingBonus },
			{ "bounces", simulated.bounces },
		}) },
	}))
end

-- The two required scoring examples, straight from the live scoring module.
local examples = {}
for _, case in ipairs({
	{ label = "100 studs + 3 crates", distance = 100, crates = 3, pins = 0, landing = nil, sign = false },
	{ label = "180 studs + 8 pins", distance = 180, crates = 0, pins = 8, landing = nil, sign = false },
	{ label = "default shot (simulated)", distance = nil, crates = nil, pins = nil, landing = nil, sign = false },
}) do
	local breakdown
	if case.distance then
		breakdown = Scoring.Breakdown({ distance = case.distance, crates = case.crates, pins = case.pins, sign = case.sign, landing = case.landing })
	else
		local d = BalconySim.Simulate(Config.Launcher.DefaultYaw, Config.Launcher.DefaultPitch, 0, 0, 0)
		breakdown = Scoring.Breakdown({ distance = d.distance, crates = #d.crates, pins = #d.pins, sign = d.sign, landing = d.landing })
	end
	table.insert(examples, obj({
		{ "label", case.label },
		{ "distance", breakdown.distance },
		{ "baseScore", breakdown.baseScore },
		{ "propPoints", breakdown.propPoints },
		{ "landingBonus", breakdown.landingBonus },
		{ "total", breakdown.total },
		{ "coins", breakdown.coins },
	}))
end

local root = obj({
	{ "layout", layout },
	{ "trajectories", trajectories },
	{ "examples", examples },
	{ "maxRanges", obj({
		{ "tier0", (function()
			local best = 0
			for pitch = 10, 60 do
				local r = Preview.SimulateArc(0, pitch, 0)
				if r.landing.z > best then best = r.landing.z end
			end
			return best
		end)() },
		{ "tier3", (function()
			local best = 0
			for pitch = 10, 60 do
				local r = Preview.SimulateArc(0, pitch, 3)
				if r.landing.z > best then best = r.landing.z end
			end
			return best
		end)() },
	}) },
})

print(encode(root))
