--!nocheck
-- LaunchMath.lua  (ModuleScript, ReplicatedStorage/CrashLab/LaunchMath)
-- Shared by server (real launch) and client (trajectory preview) so both agree.
-- Lane-local space: forward = -Z, right = +X, up = +Y. Yaw + = right, pitch + = up.

local Config = require(script.Parent.Config)

local LaunchMath = {}

local function isNum(v)
	return type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge
end
LaunchMath.isNumber = isNum

function LaunchMath.sanitizeAim(yaw, pitch, fallbackYaw, fallbackPitch)
	local A = Config.Aim
	if not isNum(yaw) then
		yaw = fallbackYaw or A.defaultYaw
	end
	if not isNum(pitch) then
		pitch = fallbackPitch or A.defaultPitch
	end
	return math.clamp(yaw, A.yawMin, A.yawMax), math.clamp(pitch, A.pitchMin, A.pitchMax)
end

function LaunchMath.aimRotation(yawDeg, pitchDeg)
	return CFrame.Angles(0, -math.rad(yawDeg), 0) * CFrame.Angles(math.rad(pitchDeg), 0, 0)
end

function LaunchMath.speed(springTier)
	return Config.Launch.baseSpeed * (1 + Config.Launch.springBonusPerTier * (springTier or 0))
end

-- Power is an OPERATOR setting layered on top of the upgrade, never a replacement for it: the Heavy
-- Spring tier still sets the base speed band the player has paid for, and power scales within a
-- bounded multiplier on top. At the default power (50) the multiplier is exactly 1.0, so the tuned
-- default shot -- and every recorded score -- is byte-for-byte unchanged.
function LaunchMath.powerMultiplier(power)
	local P = Config.Power
	local v = power
	if not isNum(v) then
		v = P.default
	end
	v = math.clamp(v, P.min, P.max)
	-- linear map of [min..max] onto [1 - swing, 1 + swing]
	local t = (v - P.default) / ((v >= P.default) and (P.max - P.default) or (P.default - P.min))
	return 1 + t * P.swing
end

-- Launch speed in studs/second: upgrade tier first, then the operator's power setting.
function LaunchMath.launchSpeed(springTier, power, powerLevel)
	return LaunchMath.speed(springTier) * LaunchMath.powerMultiplier(power) * (1 + 0.08 * (powerLevel or 0))
end

function LaunchMath.sanitizePower(power, fallback)
	local P = Config.Power
	if not isNum(power) then
		power = isNum(fallback) and fallback or P.default
	end
	return math.clamp(power, P.min, P.max)
end

function LaunchMath.pivotCFrame(laneCF, yaw, pitch)
	return laneCF * CFrame.new(0, Config.Launcher.pivotHeight, 0) * LaunchMath.aimRotation(yaw, pitch)
end

-- Returns: world start position of the torso, world launch velocity, world pose CFrame for the dummy torso.
-- The dummy is posed head-first along the barrel axis, starting muzzleClearance ahead of the muzzle.
function LaunchMath.launchState(laneCF, yaw, pitch, springTier, power, powerLevel)
	local L = Config.Launcher
	local rot = LaunchMath.aimRotation(yaw, pitch)
	local dir = rot.LookVector
	local startLocal = Vector3.new(0, L.pivotHeight, 0) + dir * (L.barrelLength + L.muzzleClearance)
	local poseLocal = CFrame.new(startLocal) * rot * CFrame.Angles(-math.pi / 2, 0, 0)
	local velocity = laneCF:VectorToWorldSpace(dir * LaunchMath.launchSpeed(springTier, power, powerLevel))
	return laneCF:PointToWorldSpace(startLocal), velocity, laneCF * poseLocal
end

-- forward distance (studs), lateral offset, height, all relative to the lane origin
function LaunchMath.toLane(laneCF, worldPos)
	local p = laneCF:PointToObjectSpace(worldPos)
	return -p.Z, p.X, p.Y
end

-- Ballistic arc (no drag, no bounces) from startPos until it drops to groundY.
function LaunchMath.trajectory(startPos, velocity, groundY, maxPoints, dt)
	local g = workspace.Gravity
	local pts = {}
	for i = 0, maxPoints do
		local t = i * dt
		local p = startPos + velocity * t + Vector3.new(0, -0.5 * g * t * t, 0)
		if i > 0 and p.Y <= groundY then
			local prev = pts[#pts]
			local denom = prev.Y - p.Y
			local a = denom > 1e-6 and (prev.Y - groundY) / denom or 1
			pts[#pts + 1] = prev:Lerp(p, math.clamp(a, 0, 1))
			return pts, true
		end
		pts[#pts + 1] = p
	end
	return pts, false
end

function LaunchMath.windAdjustedVelocity(velocity, windX, laneCF)
	local right = laneCF and laneCF.RightVector or Vector3.new(1, 0, 0)
	return velocity + right * (windX or 0)
end

function LaunchMath.flightTime(velocity)
	return math.max(0.1, (2 * math.max(0, velocity.Y)) / workspace.Gravity)
end

function LaunchMath.flightTimeToGround(startPos, velocity, groundY)
	local g = workspace.Gravity
	local discriminant = velocity.Y * velocity.Y + 2 * g * math.max(0, startPos.Y - groundY)
	return math.max(0.1, (velocity.Y + math.sqrt(discriminant)) / g)
end

function LaunchMath.predictedLanding(laneCF, startPos, velocity, groundY, windX)
	local adjusted = LaunchMath.windAdjustedVelocity(velocity, windX, laneCF)
	local points = LaunchMath.trajectory(startPos, adjusted, groundY, 160, 0.05)
	local world = points[#points]
	local d, x = LaunchMath.toLane(laneCF, world)
	return world, d, x, adjusted
end

function LaunchMath.withSpread(velocity, offsetX, flightSeconds, laneCF)
	local duration = math.max(0.1, flightSeconds or LaunchMath.flightTime(velocity))
	local right = laneCF and laneCF.RightVector or Vector3.new(1, 0, 0)
	return velocity + right * ((offsetX or 0) / duration)
end

function LaunchMath.spreadRadius(distance, luckLevel, petLuckBonus)
	local S = Config.Spread
	local base = S.baseRadius + math.max(0, distance or 0) * S.distanceFactor
	local reduction = math.min(S.maxReduction, (luckLevel or 0) * S.luckReductionPerLevel + (petLuckBonus or 0))
	return math.max(0.8, base * (1 - reduction))
end

function LaunchMath.spreadLabel(radius)
	if radius <= 4.5 then
		return "Steady"
	elseif radius <= 8.0 then
		return "Variable"
	end
	return "Risky"
end

return LaunchMath
