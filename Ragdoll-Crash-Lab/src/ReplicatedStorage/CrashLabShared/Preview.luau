--!nonstrict
--[[
	RAGDOLL CRASH LAB — Preview.luau (shared, pure math)
	Trajectory preview that matches the initial launch configuration exactly: it uses
	the same Tuning.LaunchState (aim + Heavy Spring speed), the same gravity and the
	same spawn offset as the server, integrated at 60 Hz. It predicts the FIRST arc
	only (no bounces, no ragdoll limb motion), which is what the brief asks for.

	Returned points are lane-local Vector3s; the client converts to world space.
]]

local Config = require("./Config")
local Tuning = require("./Tuning")

local Preview = {}

export type Result = {
	points: { Vector3 },
	landing: Vector3,
	ticks: { Vector3 },
}

local STEP = 1 / 60

function Preview.Compute(yaw: number, pitch: number, springTier: number): Result
	local launch = Tuning.LaunchState(yaw, pitch, springTier)
	local position = Vector3.new(launch.muzzle.x, launch.muzzle.y, launch.muzzle.z)
	local velocity = Vector3.new(launch.velocity.x, launch.velocity.y, launch.velocity.z)
	local g = Config.Physics.Gravity

	local points = { position }
	local ticks = {}
	local nextTickZ = 20

	-- Stop at the first ground contact or the backstop, whichever happens first.
	for step = 1, 600 do
		velocity = Vector3.new(velocity.X, velocity.Y - g * STEP, velocity.Z)
		position += velocity * STEP
		table.insert(points, position)

		while position.Z >= nextTickZ do
			table.insert(ticks, position)
			nextTickZ += 20
		end

		if position.Y <= 0.8 then
			position = Vector3.new(position.X, 0.8, position.Z)
			break
		end
		if position.Z >= Config.Lane.BackstopZ - 4 then
			break
		end
		if position.X > Config.Lane.HalfWidth or position.X < -Config.Lane.HalfWidth then
			break
		end
	end

	return {
		points = points,
		landing = position,
		ticks = ticks,
	}
end

-- Renders the preview with a bounded pool of small anchored parts. No assets, no
-- decals, no textures: plain neon spheres, deleted and reused every aim change.
local DOT_SPACING = 3 -- studs between dots
local MAX_DOTS = 36

function Preview.Visual(isGhost: boolean): Part
	local dot = Instance.new("Part")
	dot.Name = "TrajectoryDot"
	dot.Shape = Enum.PartType.Ball
	dot.Size = Vector3.new(0.9, 0.9, 0.9)
	dot.Material = Enum.Material.Neon
	dot.Anchored = true
	dot.CanCollide = false
	dot.CanQuery = false
	dot.CanTouch = false
	dot.CastShadow = false
	dot.Transparency = if isGhost then 0.35 else 0
	local rgb = Config.rgb("Yellow")
	dot.Color = Color3.fromRGB(rgb[1], rgb[2], rgb[3])
	return dot
end

function Preview.DotCount(): number
	return MAX_DOTS
end

function Preview.DotSpacing(): number
	return DOT_SPACING
end

-- Landing marker ring: shows where the first arc comes down, which is the single most
-- useful aim cue. Two neon rings, no assets.
function Preview.LandingRing(): Part
	local ring = Instance.new("Part")
	ring.Name = "TrajectoryLanding"
	ring.Shape = Enum.PartType.Cylinder
	ring.Size = Vector3.new(0.3, 4.5, 4.5)
	ring.Material = Enum.Material.Neon
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.CastShadow = false
	ring.Transparency = 0.25
	local rgb = Config.rgb("Orange")
	ring.Color = Color3.fromRGB(rgb[1], rgb[2], rgb[3])
	return ring
end

return Preview
