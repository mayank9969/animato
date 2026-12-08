--!strict
--[[
	RAGDOLL CRASH LAB — Tuning.luau
	Pure conversion of upgrade tiers into physical values, plus the aim vector.
	Used by the server (authoritative launch), the client (trajectory preview) and
	the headless tuning harness (tools/tune.luau), so the preview and the real
	launch can never drift apart.
]]

local Config = require("./Config")

local Tuning = {}

export type Vec3 = { x: number, y: number, z: number }

export type SanitizedAim = { yaw: number, pitch: number }

function Tuning.SpringSpeedMultiplier(springTier: number): number
	local tier = math.clamp(math.floor(springTier + 0.5), 0, Config.Upgrades.spring.MaxTier)
	return 1 + Config.Upgrades.spring.SpeedPerTier * tier
end

function Tuning.LaunchSpeed(springTier: number): number
	return Config.Launcher.BaseSpeed * Tuning.SpringSpeedMultiplier(springTier)
end

function Tuning.BounceCall(callCount: number): number
	-- Bounce "call": elasticity of the cartoon bounce assist. Rising tier = bouncier,
	-- with a hard ceiling so Buster cannot bounce forever.
	local tier = math.clamp(math.floor(callCount + 0.5), 0, Config.Upgrades.rubber.MaxTier)
	return math.min(0.86, Config.Physics.BounceBase + Config.Upgrades.rubber.BouncePerTier * tier)
end

function Tuning.SlideFriction(bearingTier: number): number
	local tier = math.clamp(math.floor(bearingTier + 0.5), 0, Config.Upgrades.bearing.MaxTier)
	local list = Config.Physics.Friction
	return list[math.min(#list, tier + 1)] or list[#list]
end

function Tuning.Elasticity(rubberTier: number): number
	local tier = math.clamp(math.floor(rubberTier + 0.5), 0, Config.Upgrades.rubber.MaxTier)
	local list = Config.Physics.Elasticity
	return list[math.min(#list, tier + 1)] or list[#list]
end

function Tuning.ClampYaw(yaw: number): number
	return math.clamp(yaw, Config.Launcher.YawMin, Config.Launcher.YawMax)
end

function Tuning.ClampPitch(pitch: number): number
	return math.clamp(pitch, Config.Launcher.PitchMin, Config.Launcher.PitchMax)
end

-- Clamp a client-provided aim request into the legal ranges. Returns nil if the
-- request is not even numeric (the server rejects those).
function Tuning.SanitizeAim(yaw: any, pitch: any): SanitizedAim?
	if type(yaw) ~= "number" or type(pitch) ~= "number" then
		return nil
	end
	if yaw ~= yaw or pitch ~= pitch or yaw == math.huge or pitch == math.huge or yaw == -math.huge or pitch == -math.huge then
		return nil
	end
	return { yaw = Tuning.ClampYaw(yaw), pitch = Tuning.ClampPitch(pitch) }
end

-- Unit aim direction in lane-local space: +Z forward, +X right, +Y up.
function Tuning.AimDirection(yawDeg: number, pitchDeg: number): Vec3
	local yaw = math.rad(yawDeg)
	local pitch = math.rad(pitchDeg)
	local horizontal = math.cos(pitch)
	return {
		x = math.sin(yaw) * horizontal,
		y = math.sin(pitch),
		z = math.cos(yaw) * horizontal,
	}
end

-- Where the torso centre starts: Config.Launcher.MuzzleClearance studs past the
-- muzzle, along the aim direction. Every limb is within 2.7 studs of the torso
-- centre, so the whole of Buster starts outside the barrel.
function Tuning.MuzzleOffset(pitchDeg: number): Vec3
	local dir = Tuning.AimDirection(0, pitchDeg)
	local reach = Config.Launcher.BarrelLength + Config.Launcher.MuzzleClearance
	return {
		x = 0,
		y = Config.Launcher.PivotY + dir.y * reach,
		z = dir.z * reach,
	}
end

-- Torso orientation for the same aim (head-first down the barrel, then flight).
function Tuning.LaunchOrientation(yawDeg: number, pitchDeg: number): { pitch: number, yaw: number }
	return { pitch = 90 - pitchDeg, yaw = yawDeg }
end

-- Full launch state: velocity vector + spawn offset for a given aim and tier set.
function Tuning.LaunchState(yaw: number, pitch: number, springTier: number): { velocity: Vec3, muzzle: Vec3, speed: number, yaw: number, pitch: number }
	local speed = Tuning.LaunchSpeed(springTier)
	local dir = Tuning.AimDirection(yaw, pitch)
	return {
		velocity = { x = dir.x * speed, y = dir.y * speed, z = dir.z * speed },
		muzzle = Tuning.MuzzleOffset(pitch),
		speed = speed,
		yaw = yaw,
		pitch = pitch,
	}
end

-- Average distance Buster must travel from launch origin to each zone (tuning aid).
function Tuning.ZoneSummary(): { { name: string, z: number } }
	return {
		{ name = "Control Deck", z = 20 },
		{ name = "Crate Alley", z = 100 },
		{ name = "Bowling Yard", z = 190 },
		{ name = "Bronze Pad", z = Config.Layout.Pads[1].z },
		{ name = "Silver Pad", z = Config.Layout.Pads[2].z },
		{ name = "Gold Pad", z = Config.Layout.Pads[3].z },
		{ name = "Final Sign", z = Config.Layout.Sign.z },
	}
end

return Tuning
