-- tools/dump-cutscene-data.luau
-- Emits the numbers the three cutscene animatics are built from, straight out of Config
-- and LaunchMath, so the videos cannot drift from the game.
--   luau tools/dump-cutscene-data.luau > /tmp/cutscenes.json
-- Pure maths: no Roblox types are touched.

-- Roblox globals: Config is evaluated through ConfigShim so we stay on the real source.
Color3 = { fromRGB = function(r, g, b) return { r, g, b } end }
Enum = setmetatable({}, {
	__index = function(_, k)
		return setmetatable({}, { __index = function(_, k2) return k .. "." .. k2 end })
	end,
})

local Config = require("./ConfigShim")

-- tiny JSON writer (ordered object keys so diffs are stable)
local function obj(pairs)
	local out = { "{" }
	for i = 1, #pairs, 2 do
		out[#out + 1] = string.format("%q:%s", pairs[i], pairs[i + 1])
		if i + 1 < #pairs then
			out[#out + 1] = ","
		end
	end
	out[#out + 1] = "}"
	return table.concat(out)
end
local arr
local function num(n) return string.format("%.3f", n) end
local function s(v) return string.format("%q", tostring(v)) end

-- First arc, sampled for the animatic's flight path.
--
-- NOTE: this mirrors LaunchMath.trajectory (same gravity, same muzzle offset, same
-- ground plane) rather than calling it, because LaunchMath is CFrame/Vector3 based and the
-- headless CLI has no Roblox types. The constants all come from Config, so the shape matches
-- the game; tools/run-scoring-tests.mjs asserts the muzzle geometry this uses.
local function arcSamples(yaw, pitch, springTier, samples)
	local L = Config.Launcher
	local speed = Config.Launch.baseSpeed * (1 + Config.Launch.springBonusPerTier * springTier)
	local pitchRad = math.rad(pitch)
	local yawRad = math.rad(yaw)
	local g = 196.2 -- Roblox default workspace.Gravity
	local dirX = math.sin(yawRad) * math.cos(pitchRad)
	local dirY = math.sin(pitchRad)
	local dirZ = -math.cos(yawRad) * math.cos(pitchRad)
	local reach = L.barrelLength + L.muzzleClearance
	local x = dirX * reach
	local y = L.pivotHeight + dirY * reach
	local z = dirZ * reach
	local vx, vy, vz = dirX * speed, dirY * speed, dirZ * speed
	local groundY = Config.Launch.hoverHeight
	local out = {}
	local step = 60 / samples
	local t = 0
	for i = 0, 600 do
		local py = y + vy * t - 0.5 * g * t * t
		local pz = z + vz * t
		local px = x + vx * t
		if i > 0 and py <= groundY then
			out[#out + 1] = obj({ "d", num(math.abs(pz)), "y", num(groundY), "t", num(t), "x", num(px) })
			break
		end
		if i % math.max(1, math.floor(step)) == 0 then
			out[#out + 1] = obj({ "d", num(math.abs(pz)), "y", num(py), "t", num(t), "x", num(px) })
		end
		t = t + 1 / 60
	end
	return table.concat(out, ",")
end

local samples = Config.Aim.defaultPitch and arcSamples(0, Config.Aim.defaultPitch, 0, 26) or ""

local json = obj({
	"version", s(Config.Version),
	-- camera, as authored in CameraRig
	"camera", obj({
		"back", num(20), "up", num(8), "fov", num(68), "fovMax", num(76),
		"nearBack", num(16), "nearUp", num(7),
	}),
	-- course geometry the animatics draw
	"course", obj({
		"halfWidth", num(Config.Course.halfWidth),
		"crate1", num(Config.Course.crateStacks[1].d),
		"crate2", num(Config.Course.crateStacks[2].d),
		"crate3", num(Config.Course.crateStacks[3].d),
		"pins", num(Config.Course.pins.frontD),
		"pads", obj({ "bronze", num(Config.Course.pads[1].d), "silver", num(Config.Course.pads[2].d), "gold", num(Config.Course.pads[3].d) }),
		"sign", num(Config.Course.sign.d),
		"signWidth", num(Config.Course.sign.width),
	}),
	-- scoring, for the on-screen numbers in cutscene C
	"scoring", obj({
		"distanceMultiplier", num(Config.Scoring.distanceMultiplier),
		"crate", num(Config.Scoring.crate),
		"pin", num(Config.Scoring.pin),
		"sign", num(Config.Scoring.sign),
		"coinDivisor", num(Config.Scoring.coinDivisor),
	}),
	-- the default shot, so the animatic's Buster lands where the game's would
	"defaultArc", "[" .. samples .. "]",
	-- timings exactly as the brief specifies them
	"timings", obj({
		"welcomeHeadTilt", num(0.5), "welcomeUi", num(1.2), "welcomeEnd", num(2.5),
		"springSnap", num(0.2), "springSteam", num(0.4), "springArm", num(1.0), "springEnd", num(1.5),
		"signImpact", num(0.0), "signRest", num(0.5), "signBanner", num(0.8), "signHorn", num(1.2), "signPulse", num(2.0),
		"launchPuff", num(0.15),
	}),
})

-- The Luau CLI has no io.write; print emits the same JSON plus a newline.
print(json)
