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

function LaunchMath.pivotCFrame(laneCF, yaw, pitch)
	return laneCF * CFrame.new(0, Config.Launcher.pivotHeight, 0) * LaunchMath.aimRotation(yaw, pitch)
end

-- Returns: world start position of the torso, world launch velocity, world pose CFrame for the dummy torso.
-- The dummy is posed head-first along the barrel axis, starting muzzleClearance ahead of the muzzle.
function LaunchMath.launchState(laneCF, yaw, pitch, springTier)
	local L = Config.Launcher
	local rot = LaunchMath.aimRotation(yaw, pitch)
	local dir = rot.LookVector
	local startLocal = Vector3.new(0, L.pivotHeight, 0) + dir * (L.barrelLength + L.muzzleClearance)
	local poseLocal = CFrame.new(startLocal) * rot * CFrame.Angles(-math.pi / 2, 0, 0)
	local velocity = laneCF:VectorToWorldSpace(dir * LaunchMath.speed(springTier))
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

return LaunchMath
