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

local STEP = 1 / 60

-- Pure integration of the first arc, in plain {x, y, z} tables so it can run in the
-- headless tools and be unit-tested without Roblox. This is the ONE implementation;
-- Preview.Compute below only converts its output to Vector3 for the client.
-- Returns { points = {...}, landing = {x,y,z}, ticks = {...} } (lane-local space).
function Preview.SimulateArc(yaw: number, pitch: number, springTier: number)
	local launch = Tuning.LaunchState(yaw, pitch, springTier)
	local px, py, pz = launch.muzzle.x, launch.muzzle.y, launch.muzzle.z
	local vx, vy, vz = launch.velocity.x, launch.velocity.y, launch.velocity.z
	local g = Config.Physics.Gravity

	local points = { { x = px, y = py, z = pz } }
	local ticks = {}
	local nextTickZ = 20
	local landing = points[1]
	local hitWall = false

	-- Stop at first ground contact, the backstop or a side wall, like the real shot.
	for _ = 1, 600 do
		vy -= g * STEP
		px += vx * STEP
		py += vy * STEP
		pz += vz * STEP
		table.insert(points, { x = px, y = py, z = pz })

		while pz >= nextTickZ do
			table.insert(ticks, { x = px, y = py, z = pz })
			nextTickZ += 20
		end

		if py <= 0.8 then
			landing = { x = px, y = 0.8, z = pz }
			break
		end
		if pz >= Config.Lane.BackstopZ - 4 then
			landing = { x = px, y = py, z = pz }
			break
		end
		if px > Config.Lane.HalfWidth or px < -Config.Lane.HalfWidth then
			hitWall = true
			landing = { x = px, y = py, z = pz }
			break
		end
		landing = { x = px, y = py, z = pz }
	end

	return { points = points, landing = landing, ticks = ticks, hitWall = hitWall }
end

export type Result = {
	points: { Vector3 },
	landing: Vector3,
	ticks: { Vector3 },
}

-- Roblox-facing wrapper: same maths, Vector3 output for the client dots.
function Preview.Compute(yaw: number, pitch: number, springTier: number): Result
	local arc = Preview.SimulateArc(yaw, pitch, springTier)
	local points = {}
	for index, point in ipairs(arc.points) do
		points[index] = Vector3.new(point.x, point.y, point.z)
	end
	local ticks = {}
	for index, point in ipairs(arc.ticks) do
		ticks[index] = Vector3.new(point.x, point.y, point.z)
	end
	local landing = arc.landing
	return {
		points = points,
		landing = Vector3.new(landing.x, landing.y, landing.z),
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
