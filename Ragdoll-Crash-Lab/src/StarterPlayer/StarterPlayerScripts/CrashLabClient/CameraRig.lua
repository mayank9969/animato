--!nocheck
-- CameraRig.lua (ModuleScript, client)
--
-- TWO modes, one render-step binding each. They never run at the same time and every state change
-- tears the other one down, so no second camera controller is ever left competing with Roblox's.
--
--   "ready"  : a SCRIPTABLE three-quarter view behind the launcher. It is re-applied EVERY frame on
--              RenderStep, not once: the default Roblox camera controller keeps writing CFrame, so a
--              one-frame assignment is overwritten immediately (that was the old bug).
--   "follow" : ONE continuous chase camera tracking Buster's torso POSITION. It never inherits his
--              tumbling rotation: the frame comes from the flat lane axes plus a damped heading.
--
-- Smoothing is frame-rate independent: alpha = 1 - exp(-response * dt).
--
-- Lane convention (verified against CourseBuilder.at and LaunchMath.toLane):
--   lane-local forward travel is NEGATIVE Z.  d studs forward  ==  (0, 0, -d).
--   Every "how far down the course" clamp below uses d = -z. Never clamp +z as forward.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer

local CameraRig = {}

local BIND_READY = "CrashLabReadyCamera"
local BIND_FOLLOW = "CrashLabFollowCamera"

-- Course corridor, mirrored from Config.Course (the client must not require server modules).
local COURSE_HALF_WIDTH = 45
local COURSE_START_D = -25
local COURSE_END_D = 335
local WALL_HEIGHT = 14

-------------------------------------------------------------------------------------------------
-- Tuning
-------------------------------------------------------------------------------------------------
-- Ready view.
--
-- The frame is built from an orbit around a FOCUS point rather than from raw stud offsets against
-- the deck. Two reasons, both learned the hard way:
--
--   1. The old offsets were laid out in "laneAxes().forward" space, and that vector is NOT the
--      direction of travel: the lane CFrame is unrotated (LaneService builds it with
--      CFrame.new(x, y, z)), so LookVector is -Z, and forward = -LookVector points UP-COURSE.
--      Subtracting it put the eye DOWNRANGE, in front of the cannon, which is why aiming showed
--      the road and targets but never the launcher or loaded Buster.
--   2. Fixed stud offsets cannot satisfy a 16:9 desktop and a 0.46 phone at once. Roblox fixes the
--      VERTICAL FOV, so a tall viewport has a very narrow horizontal field and the cannon falls off
--      the side. The distance is instead solved each frame for the current viewport (see readyFit).
--
-- Azimuth/elevation are measured in the lane frame: +Z is UP-COURSE (behind the launcher) and +X is
-- to the RIGHT, away from the avatar's spawn (spawnX = -13) so the player never blocks the action.
local READY_AZIMUTH = 26 -- degrees right of the course axis
local READY_ELEVATION = 21 -- degrees above the horizon
local READY_FOV = 62
local READY_RESPONSE = 5

-- The point the camera orbits and looks at: just above the breech, biased downrange so the barrel,
-- the loaded Buster and the first crate group share the frame.
local READY_FOCUS_D = 20 -- studs downrange of the deck pivot
local READY_FOCUS_Y = 8

-- Everything that must stay on screen. Verified against Config.Launcher (pivot height 7, barrel
-- length 10, Buster clearance 5.6) at the pitch extremes, so the shot survives any legal aim.
local READY_MARGIN = 0.88 -- keep the silhouette inside this much of the frame
local READY_FIT_MIN = 30 -- never closer than this
local READY_FIT_MAX = 90 -- never further than this

-- Follow view.
local OFFSET_FAR = Vector3.new(0, 9, 20) -- BEHIND (+Z in this offset's frame) and above
local OFFSET_NEAR = Vector3.new(0, 7, 17)
local FOV_BASE = 68
local FOV_MAX = 76
local POS_RESPONSE = 8
local FOCUS_RESPONSE = 12
local REST_SPEED = 6
local MIN_CAM_Y = 4
local CAM_WALL_MARGIN = 3
local OCCLUSION_MARGIN = 1.5
local FOLLOW_D_MIN = COURSE_START_D - 6
local FOLLOW_D_MAX = COURSE_END_D + 14

local mode = "explore" -- "explore" | "ready" | "follow"
local laneFolder = nil
local originCF = nil
local camPos, focus = nil, nil
local readyEye, readyTarget, readyFov = nil, nil, READY_FOV
local shakeAmp, shakeTime = 0, 0
local exploreShakeConnection = nil
local exploreBaseOffset = nil
local missingTime, followStart = 0, 0
local boundReady, boundFollow = false, false

CameraRig.shakeMax = 0.15
CameraRig.shakeDecay = 0.12
CameraRig.reducedMotion = false
CameraRig.shakeEnabled = true

-- forward declared so stepReady can refresh the lane lazily
local refreshLane

-------------------------------------------------------------------------------------------------
-- Helpers
-------------------------------------------------------------------------------------------------
local function getControls()
	local ok, controls = pcall(function()
		local module = player:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule", 5)
		return require(module):GetControls()
	end)
	if ok then
		return controls
	end
	return nil
end

local function setControlsEnabled(enabled)
	local controls = getControls()
	if controls then
		pcall(function()
			if enabled then
				controls:Enable()
			else
				controls:Disable()
			end
		end)
	end
end

-- Unit vectors of the lane: `right` is +X and `forward` is UP-COURSE (+Z).
--
-- READ THIS BEFORE USING `forward`. Lane CFrames are created unrotated (LaneService:
-- CFrame.new(x, y, z)), so LookVector is -Z and DOWNRANGE (towards the crates) is -Z. `forward` is
-- therefore -LookVector = +Z, which points AWAY from the crates, i.e. back up the course.
--
-- The follow camera is written against that convention and is correct: it computes
-- aheadDir = -forward when Buster is travelling downrange, then places the eye at
-- position - aheadDir * offset.Z, which is genuinely behind him.
--
-- The ready camera previously assumed `forward` meant "direction of travel" and computed
-- eye = deck - forward * BEHIND, which put the camera DOWNRANGE, in front of the cannon. That is the
-- bug where aiming showed the road and targets but never the launcher or the loaded Buster. It no
-- longer derives anything from this vector; it orbits in explicit lane-local space instead.
local function laneAxes()
	if not originCF then
		return Vector3.new(1, 0, 0), Vector3.new(0, 0, -1)
	end
	return originCF.RightVector, -originCF.LookVector
end

-- Pull the camera in front of anything between the focus point and the desired position.
local function occlude(focusPoint, desired)
	local direction = desired - focusPoint
	local distance = direction.Magnitude
	if distance < 1e-3 then
		return desired
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local exclude = {}
	if player.Character then
		table.insert(exclude, player.Character)
	end
	if laneFolder then
		local dummy = laneFolder:FindFirstChild("Dummy")
		if dummy then
			table.insert(exclude, dummy)
		end
	end
	local fx = workspace:FindFirstChild("CrashLabLocalFX")
	if fx then
		table.insert(exclude, fx)
	end
	params.FilterDescendantsInstances = exclude
	params.IgnoreWater = true

	local hit = workspace:Raycast(focusPoint, direction.Unit * distance, params)
	local out = hit and (focusPoint + direction.Unit * math.max(hit.Distance - OCCLUSION_MARGIN, 2)) or desired
	if out.Y < MIN_CAM_Y then
		out = Vector3.new(out.X, MIN_CAM_Y, out.Z)
	end
	return out
end

-- Keep a world position inside the course corridor. Expressed in LANE space so the negative-Z
-- forward convention is respected: d = -z, clamped to [FOLLOW_D_MIN, FOLLOW_D_MAX].
local function clampToCourse(worldPos)
	if not originCF then
		return worldPos
	end
	local p = originCF:PointToObjectSpace(worldPos)
	local d = math.clamp(-p.Z, FOLLOW_D_MIN, FOLLOW_D_MAX)
	local lateral = p.X
	local y = math.max(p.Y, MIN_CAM_Y)
	-- Inside the corridor keep clear of the side walls; above them the camera may look over.
	if y <= WALL_HEIGHT + 2 then
		lateral = math.clamp(lateral, -(COURSE_HALF_WIDTH - CAM_WALL_MARGIN), COURSE_HALF_WIDTH - CAM_WALL_MARGIN)
	end
	return originCF:PointToWorldSpace(Vector3.new(lateral, y, -d))
end

-------------------------------------------------------------------------------------------------
-- Ready view
-------------------------------------------------------------------------------------------------
-- The subject that must be framed while aiming, in LANE-LOCAL space (downrange is -Z).
-- Mirrors Config.Launcher: pivot height 7, barrel 10, Buster clearance 5.6. Pitch sweeps the whole
-- legal 10..60 range so the shot does not depend on where the player happens to leave the barrel.
local READY_PIVOT_H = 7
local READY_BARREL = 10
local READY_BUSTER_CLEARANCE = 5.6
local READY_CRATE_D = 72

local function readySubjectPoints()
	local points = {
		Vector3.new(0, READY_PIVOT_H, 0), -- breech
		Vector3.new(0, 0, 0), -- launcher base / deck pivot
		Vector3.new(0, 3, -READY_CRATE_D), -- first crate group, low
		Vector3.new(0, 9, -READY_CRATE_D), -- first crate group, high
	}
	for _, pitch in ipairs({ 10, 25, 40, 60 }) do
		local r = math.rad(pitch)
		local sin, cos = math.sin(r), math.cos(r)
		points[#points + 1] = Vector3.new(0, READY_PIVOT_H + sin * READY_BARREL, -cos * READY_BARREL) -- muzzle
		points[#points + 1] = Vector3.new(
			0,
			READY_PIVOT_H + sin * (READY_BARREL + READY_BUSTER_CLEARANCE),
			-cos * (READY_BARREL + READY_BUSTER_CLEARANCE)
		) -- loaded Buster
	end
	return points
end

-- Orbit direction in the LANE frame: +Z is up-course, +X is right. Rotated into world space by
-- originCF so this keeps working if lanes are ever turned.
local function readyOrbitDir()
	local az, el = math.rad(READY_AZIMUTH), math.rad(READY_ELEVATION)
	local lane = Vector3.new(math.sin(az) * math.cos(el), math.sin(el), math.cos(az) * math.cos(el))
	return originCF:VectorToWorldSpace(lane)
end

local function readyFocus()
	return originCF:PointToWorldSpace(Vector3.new(0, READY_FOCUS_Y, -READY_FOCUS_D))
end

-- Solve, per frame, how far back the camera must sit for the whole subject to fit this viewport.
-- Roblox keeps a fixed VERTICAL fov, so the horizontal half-angle is atan(tan(fovY/2) * aspect).
-- Vertical and horizontal margins are checked from the focus point as a cone; the cheapest exact
-- criterion is simply to project the subject points, which is what this does. Monotonic in distance,
-- so a bisection converges in a handful of iterations.
local function readyFit(dir, focus, fov, viewport)
	local aspect = viewport.X / math.max(viewport.Y, 1)
	local halfY = math.tan(math.rad(fov) / 2)
	local halfX = halfY * aspect
	local points = readySubjectPoints()
	local function fits(distance)
		local eye = focus + dir * distance
		for _, p in ipairs(points) do
			local world = originCF:PointToWorldSpace(p)
			local v = world - eye
			local depth = -v:Dot(dir) -- dir points from focus TOWARDS the eye, so this is positive
			if depth <= 1 then
				return false
			end
			-- Camera basis. `dir` points from the focus back towards the eye, which is exactly the
			-- CFrame "back" (-LookVector) column, so Right = up x back and Up = back x Right.
			local back = dir
			local rightVec = Vector3.new(0, 1, 0):Cross(back)
			if rightVec.Magnitude < 1e-4 then
				return false
			end
			rightVec = rightVec.Unit
			local upVec = back:Cross(rightVec)
			local px = math.abs(v:Dot(rightVec)) / depth / halfX
			local py = math.abs(v:Dot(upVec)) / depth / halfY
			if px > READY_MARGIN or py > READY_MARGIN then
				return false
			end
		end
		return true
	end
	local lo, hi = READY_FIT_MIN, READY_FIT_MAX
	if not fits(hi) then
		return hi
	end
	for _ = 1, 12 do
		local mid = (lo + hi) / 2
		if fits(mid) then
			hi = mid
		else
			lo = mid
		end
	end
	return hi
end

local function readyPose()
	local cam = workspace.CurrentCamera
	local viewport = cam and cam.ViewportSize or Vector2.new(1920, 1080)
	local fov = READY_FOV
	local focus = readyFocus()
	local dir = readyOrbitDir()
	local distance = readyFit(dir, focus, fov, viewport)
	return focus + dir * distance, focus
end

local function stepReady(dt)
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	if cam.CameraType ~= Enum.CameraType.Scriptable then
		cam.CameraType = Enum.CameraType.Scriptable
	end
	if not originCF then
		refreshLane()
		if not originCF then
			return
		end
	end
	local eye, target = readyPose()
	if not readyEye then
		readyEye, readyTarget, readyFov = eye, target, cam.FieldOfView
	else
		local a = 1 - math.exp(-READY_RESPONSE * dt)
		readyEye = readyEye:Lerp(eye, a)
		readyTarget = readyTarget:Lerp(target, a)
		readyFov = readyFov + (READY_FOV - readyFov) * a
	end
	local shakeOffset = Vector3.zero
	if shakeTime > 0 and CameraRig.shakeEnabled and not CameraRig.reducedMotion then
		shakeTime = math.max(0, shakeTime - dt)
		local amp = shakeAmp * (shakeTime / math.max(CameraRig.shakeDecay, 1e-3)) ^ 2
		shakeOffset = Vector3.new((math.random() * 2 - 1) * amp, (math.random() * 2 - 1) * amp, 0)
	else
		shakeAmp, shakeTime = 0, 0
	end
	cam.CFrame = CFrame.lookAt(readyEye, readyTarget) * CFrame.new(shakeOffset)
	cam.FieldOfView = readyFov
end

-------------------------------------------------------------------------------------------------
-- Follow view
-------------------------------------------------------------------------------------------------
local function findTorso()
	if not (laneFolder and laneFolder.Parent) then
		refreshLane()
	end
	if not laneFolder then
		return nil
	end
	local dummyFolder = laneFolder:FindFirstChild("Dummy")
	local dummy = dummyFolder and dummyFolder:FindFirstChild("Buster")
	if not dummy then
		return nil
	end
	return dummy:FindFirstChild("Torso") or dummy.PrimaryPart
end

local function stepFollow(dt)
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	if cam.CameraType ~= Enum.CameraType.Scriptable then
		cam.CameraType = Enum.CameraType.Scriptable
	end
	if not originCF then
		refreshLane()
		if not originCF then
			CameraRig.restore()
			return
		end
	end
	-- failsafe: never stay scriptable forever
	if os.clock() - followStart > 150 then
		CameraRig.restore()
		return
	end

	local torso = findTorso()
	if not torso then
		missingTime = missingTime + dt
		if missingTime > 4 then
			CameraRig.restore()
		end
		return
	end
	missingTime = 0

	local position = torso.Position
	local velocity = torso.AssemblyLinearVelocity
	local speed = velocity.Magnitude
	local right, forward = laneAxes()

	-- Look down the course rather than at the ragdoll's own spin. If Buster is knocked backwards,
	-- still frame the course ahead so the landing stays readable.
	local flat = Vector3.new(velocity.X, 0, velocity.Z)
	local aheadDir = (flat.Magnitude > 1 and flat.Unit:Dot(forward) < -0.2) and -forward or forward
	local focusTarget = position + Vector3.new(0, 0.5, 0) + aheadDir * math.clamp(speed * 0.06, 0, 6)

	local t = math.clamp(speed / REST_SPEED, 0, 1)
	local offset = OFFSET_NEAR:Lerp(OFFSET_FAR, t)

	-- Behind = -aheadDir. The camera sits OFFSET.Z studs back and OFFSET.Y up from the torso.
	local desired = position + Vector3.new(0, offset.Y, 0) - aheadDir * offset.Z + right * offset.X
	desired = occlude(focusTarget, clampToCourse(desired))

	if not camPos then
		camPos, focus = cam.CFrame.Position, focusTarget
	else
		local posAlpha = 1 - math.exp(-POS_RESPONSE * dt)
		local focusAlpha = 1 - math.exp(-FOCUS_RESPONSE * dt)
		focus = focus:Lerp(focusTarget, focusAlpha)
		camPos = camPos:Lerp(desired, posAlpha)
	end

	local shakeOffset = Vector3.zero
	if shakeTime > 0 and CameraRig.shakeEnabled and not CameraRig.reducedMotion then
		shakeTime = math.max(0, shakeTime - dt)
		local k = shakeTime / math.max(CameraRig.shakeDecay, 1e-3)
		local amp = shakeAmp * k * k
		shakeOffset = Vector3.new((math.random() * 2 - 1) * amp, (math.random() * 2 - 1) * amp, 0)
	else
		shakeAmp, shakeTime = 0, 0
	end

	cam.CFrame = CFrame.lookAt(camPos + shakeOffset, focus)
	local targetFov = FOV_BASE + (FOV_MAX - FOV_BASE) * math.clamp(speed / 165, 0, 1)
	cam.FieldOfView = cam.FieldOfView + (targetFov - cam.FieldOfView) * (1 - math.exp(-3 * dt))
end

-------------------------------------------------------------------------------------------------
-- Lane lookup + binding management
-------------------------------------------------------------------------------------------------
refreshLane = function()
	laneFolder = nil
	originCF = nil
	local root = workspace:FindFirstChild("CrashLabLanes")
	if not root then
		return
	end
	local index = player:GetAttribute("LaneIndex")
	local folder = index and root:FindFirstChild("Lane" .. index) or nil
	if not folder then
		for _, child in ipairs(root:GetChildren()) do
			if child:GetAttribute("OwnerUserId") == player.UserId then
				folder = child
				break
			end
		end
	end
	if folder then
		laneFolder = folder
		originCF = folder:GetAttribute("Origin")
	end
end

local function unbind()
	if boundReady then
		RunService:UnbindFromRenderStep(BIND_READY)
		boundReady = false
	end
	if boundFollow then
		RunService:UnbindFromRenderStep(BIND_FOLLOW)
		boundFollow = false
	end
end

-------------------------------------------------------------------------------------------------
-- Public API
-------------------------------------------------------------------------------------------------
function CameraRig.getMode()
	return mode
end

--- Ready view. Idempotent: calling it again while already bound does not stack bindings.
function CameraRig.ready(folder)
	if folder then
		laneFolder = folder
		originCF = folder:GetAttribute("Origin") or originCF
	end
	if not originCF then
		refreshLane()
	end
	if mode ~= "ready" then
		unbind()
		mode = "ready"
	end
	if not boundReady then
		readyEye, readyTarget, readyFov = nil, nil, READY_FOV
		RunService:BindToRenderStep(BIND_READY, Enum.RenderPriority.Camera.Value + 1, stepReady)
		boundReady = true
	end
	local cam = workspace.CurrentCamera
	if cam then
		cam.CameraType = Enum.CameraType.Scriptable
	end
	-- Movement is deliberately NOT disabled while aiming: the operator can still walk around and
	-- inspect the launcher. The framed camera is fixed to the launcher, so if the player walks far
	-- enough away the client drops back to explore mode on its own (see init.client.lua) rather than
	-- leaving them looking at a detached view. Controls are still forced back on by explore().
end

--- Explore view. The default state: normal Roblox third-person camera plus normal movement, with
--- nothing bound to the render step. Idempotent and safe to call at any time.
function CameraRig.explore()
	unbind()
	camPos, focus = nil, nil
	readyEye, readyTarget = nil, nil
	shakeAmp, shakeTime = 0, 0
	local cam = workspace.CurrentCamera
	if cam then
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		cam.CameraType = Enum.CameraType.Custom
		cam.CameraSubject = humanoid or cam.CameraSubject
		cam.FieldOfView = 70
	end
	setControlsEnabled(true)
	mode = "explore"
	laneFolder = nil
	originCF = nil
end

--- Chase view. Holds through Resolved so the landing stays framed until the player acts.
function CameraRig.follow(folder)
	if folder then
		laneFolder = folder
		originCF = folder:GetAttribute("Origin") or originCF
	end
	if not originCF then
		refreshLane()
	end
	if mode == "follow" then
		return
	end
	unbind()
	mode = "follow"
	missingTime, followStart = 0, os.clock()
	camPos, focus = nil, nil
	local cam = workspace.CurrentCamera
	if cam then
		cam.CameraType = Enum.CameraType.Scriptable
	end
	setControlsEnabled(false)
	RunService:BindToRenderStep(BIND_FOLLOW, Enum.RenderPriority.Camera.Value + 1, stepFollow)
	boundFollow = true
end

--- Back to the normal Roblox camera. Safe in any state; used on reset, death and teardown.
function CameraRig.restore()
	unbind()
	camPos, focus = nil, nil
	readyEye, readyTarget = nil, nil
	shakeAmp, shakeTime = 0, 0
	local cam = workspace.CurrentCamera
	if cam then
		cam.CameraType = Enum.CameraType.Custom
		cam.FieldOfView = 70
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			cam.CameraSubject = humanoid
		end
	end
	setControlsEnabled(true)
	mode = "explore"
	laneFolder = nil
	originCF = nil
	-- Guard against a stale CameraSubject after a respawn.
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if cam and humanoid and not cam.CameraSubject then
		cam.CameraSubject = humanoid
	end
end

local function stopExploreShake()
	if exploreShakeConnection then
		exploreShakeConnection:Disconnect()
		exploreShakeConnection = nil
	end
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if humanoid and exploreBaseOffset then humanoid.CameraOffset = exploreBaseOffset end
	exploreBaseOffset = nil
end

local function startExploreShake()
	if exploreShakeConnection then return end
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not humanoid then return end
	exploreBaseOffset = humanoid.CameraOffset
	exploreShakeConnection = RunService.Heartbeat:Connect(function(dt)
		if mode ~= "explore" or not CameraRig.shakeEnabled or CameraRig.reducedMotion or shakeTime <= 0 then
			shakeTime, shakeAmp = 0, 0
			stopExploreShake()
			return
		end
		shakeTime = math.max(0, shakeTime - dt)
		local amp = shakeAmp * (shakeTime / math.max(CameraRig.shakeDecay, 1e-3)) ^ 2
		humanoid.CameraOffset = exploreBaseOffset + Vector3.new((math.random() * 2 - 1) * amp, (math.random() * 2 - 1) * amp, 0)
	end)
end

--- Impact impulse: brief, capped, and completely suppressed by Settings / reduced motion.
function CameraRig.impulse(strength)
	if CameraRig.reducedMotion or not CameraRig.shakeEnabled then return end
	shakeAmp = math.min(CameraRig.shakeMax, math.max(shakeAmp * 0.5, strength or 0.1))
	shakeTime = CameraRig.shakeDecay
	if mode == "explore" then startExploreShake() end
end

-- Kept for compatibility with the previous client call site.
function CameraRig.frameReady(folder)
	CameraRig.ready(folder)
end

return CameraRig
