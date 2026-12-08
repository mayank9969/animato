--!strict
--[[
	RAGDOLL CRASH LAB — BalconySim.luau
	A small, honest HEADLESS APPROXIMATION of one launch, used only to sanity-check
	tuning numbers (does the default shot reach crate alley? do upgrades eventually
	reach the sign?) with the pure Luau CLI.

	It is NOT the game's physics: Roblox solves the real ragdoll with its own
	integrator, collisions, friction and constraints. This model treats Buster as a
	single sphere, uses Config's gravity and the same bounce-assist tuning curve, and
	is therefore accurate to a few studs, not exact. Every result is labelled
	"approximate" in the tuning report.
]]

local Config = require("./Config")
local Tuning = require("./Tuning")

local BalconySim = {}

type Vec3 = { x: number, y: number, z: number }

export type Hit = { id: string, kind: string, points: number }

export type Result = {
	distance: number,
	crates: { string },
	pins: { string },
	sign: boolean,
	landing: string?,
	bounces: number,
	seconds: number,
	score: number,
}

local DUMMY_RADIUS = 2.1

local function buildCrateBoxes(): { { id: string, x: number, yBase: number, z: number, half: number } }
	local boxes = {}
	local crates = Config.Layout.Crates
	local s = crates.Size
	local half = s / 2
	local index = 0
	for _, stack in ipairs(crates.Stacks) do
		local rowIndex = 0
		for _, count in ipairs(stack.rows) do
			for i = 1, count do
				index += 1
				local offsetX = (i - (count + 1) / 2) * (s + crates.Gap)
				boxes[index] = {
					id = string.format("crate_%02d", index),
					x = stack.x + offsetX,
					yBase = rowIndex * (s + crates.Gap) + half,
					z = stack.z,
					half = half,
				}
			end
			rowIndex += 1
		end
	end
	return boxes
end

local CRATE_BOXES = buildCrateBoxes()

local function buildPins(): { { id: string, x: number, z: number, half: number } }
	local pins = {}
	local def = Config.Layout.Pins
	local index = 0
	for row = 1, #def.Rows do
		local count = def.Rows[row]
		local z = def.CenterZ + (row - 1) * def.RowSpacing
		for i = 1, count do
			index += 1
			pins[index] = {
				id = string.format("pin_%02d", index),
				x = (i - (count + 1) / 2) * def.PinSpacing,
				z = z,
				half = def.Radius + 1.2,
			}
		end
	end
	return pins
end

local PINS = buildPins()

-- Simulated trajectory from the launcher muzzle.
function BalconySim.Simulate(yaw: number, pitch: number, springTier: number, rubberTier: number, bearingTier: number, speedOverride: number?): Result
	local launch = Tuning.LaunchState(yaw, pitch, springTier)
	if speedOverride then
		local scale = speedOverride / launch.speed
		launch.velocity = { x = launch.velocity.x * scale, y = launch.velocity.y * scale, z = launch.velocity.z * scale }
		launch.speed = speedOverride
	end
	local pos: Vec3 = { x = launch.muzzle.x, y = launch.muzzle.y, z = launch.muzzle.z }
	local vel = launch.velocity
	local dt = 1 / 60
	local g = Config.Physics.Gravity
	local bounceCall = Tuning.BounceCall(rubberTier)
	local friction = Tuning.SlideFriction(bearingTier)
	local bounceCooldown = 0

	local hitCrates: { [string]: boolean } = {}
	local hitPins: { [string]: boolean } = {}
	local crateCount, pinCount = 0, 0
	local sign = false
	local bounces = 0
	local maxDistance = 0
	local t = 0
	local settledTime = 0
	local landing: string? = nil

	local currentLanding = function(x: number, z: number): string?
		local bonus, name = require("./Scoring").LandingBonusAt(x, z)
		if bonus > 0 then
			return name
		end
		return nil
	end

	local function registerCrates(x: number, y: number, z: number)
		for _, box in ipairs(CRATE_BOXES) do
			if not hitCrates[box.id] then
				local dx = math.abs(x - box.x)
				local dz = math.abs(z - box.z)
				local dy = math.abs(y - box.yBase)
				if dx <= box.half + DUMMY_RADIUS and dz <= box.half + DUMMY_RADIUS and dy <= box.half + DUMMY_RADIUS then
					hitCrates[box.id] = true
					crateCount += 1
				end
			end
		end
	end

	local function registerPins(x: number, y: number, z: number)
		if y > Config.Layout.Pins.Height then
			return
		end
		for _, pin in ipairs(PINS) do
			if not hitPins[pin.id] then
				local dx = math.abs(x - pin.x)
				local dz = math.abs(z - pin.z)
				if dx <= pin.half + DUMMY_RADIUS and dz <= pin.half + DUMMY_RADIUS then
					hitPins[pin.id] = true
					pinCount += 1
				end
			end
		end
	end

	while t < Config.Run.MaxRunSeconds do
		t += dt
		vel.y -= g * dt
		pos.x += vel.x * dt
		pos.y += vel.y * dt
		pos.z += vel.z * dt

		-- Lane side walls and backstop (real geometry in the built course).
		local halfWidth = Config.Lane.HalfWidth - DUMMY_RADIUS
		if pos.x > halfWidth then
			pos.x = halfWidth
			vel.x = -math.abs(vel.x) * 0.35
		elseif pos.x < -halfWidth then
			pos.x = -halfWidth
			vel.x = math.abs(vel.x) * 0.35
		end
		local backZ = Config.Lane.BackstopZ - DUMMY_RADIUS - Config.Lane.WallThickness
		if pos.z > backZ then
			pos.z = backZ
			vel.z = -math.abs(vel.z) * 0.3
		end

		local speed = math.sqrt(vel.x * vel.x + vel.y * vel.y + vel.z * vel.z)
		if speed < 4 and pos.y < 3 then
			settledTime += dt
			if settledTime > 0.5 then
				break
			end
		else
			settledTime = 0
		end

		local speedNow = math.sqrt(vel.x * vel.x + vel.y * vel.y + vel.z * vel.z)
		if pos.z > Config.Layout.Sign.z - Config.Layout.Sign.thickness and speedNow >= Config.Physics.SignBreakSpeed then
			sign = true
		end

		registerCrates(pos.x, pos.y, pos.z)
		registerPins(pos.x, pos.y, pos.z)

		-- Ground contact: cartoon bounce assist, then Coulomb sliding friction.
		-- Roblox friction decelerates at roughly mu * gravity, which is what the
		-- server also configures on Buster's parts.
		if pos.y <= DUMMY_RADIUS and vel.y < 0 then
			pos.y = DUMMY_RADIUS
			bounceCooldown -= dt
			local impact = -vel.y
			if bounceCooldown <= 0 and impact > Config.Physics.BounceMinDownSpeed and bounces < Config.Physics.MaxBouncesPerRun then
				bounces += 1
				bounceCooldown = Config.Physics.BounceCooldown
				vel.y = impact * bounceCall
				vel.x *= Config.Physics.BounceForwardKeep
				vel.z *= Config.Physics.BounceForwardKeep
			else
				vel.y = 0
				local speedXZ = math.sqrt(vel.x * vel.x + vel.z * vel.z)
				if speedXZ > 0 then
					local dec = friction * g * dt
					local newSpeed = math.max(0, speedXZ - dec)
					local scale = newSpeed / speedXZ
					vel.x *= scale
					vel.z *= scale
				end
			end
		end

		local forward = pos.z
		if forward > maxDistance then
			maxDistance = forward
		end
	end

	landing = currentLanding(pos.x, pos.z)
	local crates = {}
	for id in pairs(hitCrates) do
		table.insert(crates, id)
	end
	table.sort(crates)
	local pins = {}
	for id in pairs(hitPins) do
		table.insert(pins, id)
	end
	table.sort(pins)

	local Scoring = require("./Scoring")
	local breakdown = Scoring.Breakdown({
		distance = maxDistance,
		crates = crateCount,
		pins = pinCount,
		sign = sign,
		landing = landing,
	})

	return {
		distance = maxDistance,
		crates = crates,
		pins = pins,
		sign = sign,
		landing = landing,
		bounces = bounces,
		seconds = t,
		score = breakdown.total,
	}
end

function BalconySim.CrateBoxes()
	return CRATE_BOXES
end

function BalconySim.Pins()
	return PINS
end

return BalconySim
