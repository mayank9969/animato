--!nocheck
-- CameraRig.lua (ModuleScript, client)
-- Aim mode  : normal Roblox camera + movement controls (the avatar stays at the launcher controls).
-- Follow mode: ONE continuous chase camera on Buster's torso. No cinematic cuts, ever.
--   position response 8, focus response 12, alpha = 1 - exp(-response * dt)  (frame-rate independent)
--   offset starts at 20 studs behind / 8 above, eases to 16 behind / 7 above near rest
--   FOV 68, smoothly widening toward 76 with speed, never abruptly
--   obstruction check from focus to camera, excluding Buster / player / effects / preview beads
-- restore() ALWAYS puts the camera and controls back (reset, death, respawn, missing dummy, errors).

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer

local CameraRig = {}

local BIND = "CrashLabFollowCamera"
local mode = "aim"
local laneFolder = nil
local camPos, focus = nil, nil
local missingTime = 0
local followStart = 0

-- Camera tuning. These are starting values from the production brief; adjust only against
-- real Studio screenshots (none were available while writing this).
local POS_RESPONSE = 8
local FOCUS_RESPONSE = 12
local OFFSET_FAR = Vector3.new(0, 8, 20) -- studs behind (+Z is behind Buster) and above
local OFFSET_NEAR = Vector3.new(0, 7, 16) -- eased to when the run is settling
local FOV_BASE = 68
local FOV_MAX = 76
local REST_SPEED = 6 -- studs/s below which we blend toward OFFSET_NEAR
local MIN_CAM_Y = 3.5 -- never let the camera dip under the road
local OCCLUSION_MARGIN = 1.5

local camera = nil
local shakeAmp = 0
local shakeTime = 0
local lastShakeOffset = Vector3.zero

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

function CameraRig.getMode()
	return mode
end

-- Anything the camera must not treat as a blocker, and must not clip into.
local function ignored(model)
	local node = model
	while node do
		if node == laneFolder and node:FindFirstChild("Dummy") and model:IsDescendantOf(laneFolder.Dummy) then
			return true
		end
		local name = node.Name
		if name == "CrashLabLocalFX" or name == "CrashLabLanes" then
			return true
		end
		if node == player.Character then
			return true
		end
		node = node.Parent
	end
	return false
end

-- Pull the camera in front of anything between the focus point and the desired camera position.
local function resolveOcclusion(origin, focusPoint, desired)
	local direction = desired - focusPoint
	local distance = direction.Magnitude
	if distance < 1e-3 then
		return desired
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local exclude = {}
	if laneFolder and laneFolder:FindFirstChild("Dummy") then
		table.insert(exclude, laneFolder.Dummy)
	end
	if player.Character then
		table.insert(exclude, player.Character)
	end
	local fx = workspace:FindFirstChild("CrashLabLocalFX")
	if fx then
		table.insert(exclude, fx)
	end
	params.FilterDescendantsInstances = exclude
	params.IgnoreWater = true

	local hit = workspace:Raycast(focusPoint, direction.Unit * distance, params)
	if hit then
		local clamped = focusPoint + direction.Unit * math.max(hit.Distance - OCCLUSION_MARGIN, 1.5)
		-- Keep the camera above the road even after pulling in.
		if clamped.Y < MIN_CAM_Y then
			clamped = Vector3.new(clamped.X, MIN_CAM_Y, clamped.Z)
		end
		return clamped
	end
	if desired.Y < MIN_CAM_Y then
		return Vector3.new(desired.X, MIN_CAM_Y, desired.Z)
	end
	return desired
end

function CameraRig.restore()
	RunService:UnbindFromRenderStep(BIND)
	camera = workspace.CurrentCamera
	camPos, focus = nil, nil
	shakeAmp, shakeTime = 0, 0
	lastShakeOffset = Vector3.zero
	if camera then
		camera.CameraType = Enum.CameraType.Custom
		camera.FieldOfView = 70
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			camera.CameraSubject = humanoid
		end
	end
	if mode ~= "aim" then
		setControlsEnabled(true)
	end
	mode = "aim"
	laneFolder = nil
end

local function step(dt)
	camera = workspace.CurrentCamera
	if not laneFolder or not laneFolder.Parent or not camera then
		CameraRig.restore()
		return
	end
	-- failsafe: never stay scriptable forever
	if os.clock() - followStart > 120 then
		CameraRig.restore()
		return
	end

	local origin = laneFolder:GetAttribute("Origin") or CFrame.new()
	local dummyFolder = laneFolder:FindFirstChild("Dummy")
	local dummy = dummyFolder and dummyFolder:FindFirstChild("Buster")
	local torso = dummy and (dummy:FindFirstChild("Torso") or dummy.PrimaryPart)

	if not torso then
		missingTime = missingTime + dt
		if missingTime > 4 then
			CameraRig.restore()
		end
		return
	end
	missingTime = 0

	-- Follow the torso POSITION only. Never inherit the ragdoll's tumbling rotation:
	-- using the lane frame keeps the horizon level and the course ahead of Buster.
	local position = torso.Position
	local velocity = torso.AssemblyLinearVelocity
	local speed = velocity.Magnitude

	-- Look slightly ahead of the torso so the next obstacle is framed, not the sky.
	local ahead = speed > 1 and velocity.Unit * math.min(speed * 0.06, 6) or Vector3.zero
	local focusTarget = position + Vector3.new(0, 0.5, 0) + ahead

	-- Blend the trailing offset toward the tighter framing as the run slows.
	local t = math.clamp(speed / REST_SPEED, 0, 1)
	local offset = OFFSET_NEAR:Lerp(OFFSET_FAR, t)
	local localPos = origin:PointToObjectSpace(position)
	-- never trail beyond the deck or past the end wall
	localPos = Vector3.new(
		math.clamp(localPos.X, -30, 30),
		math.max(localPos.Y, 0),
		math.clamp(localPos.Z, -24, 320)
	)
	local desired = origin:PointToWorldSpace(localPos + Vector3.new(offset.X, offset.Y, offset.Z))

	if not camPos then
		camPos = camera.CFrame.Position
		focus = focusTarget
	end

	local posAlpha = 1 - math.exp(-POS_RESPONSE * dt)
	local focusAlpha = 1 - math.exp(-FOCUS_RESPONSE * dt)
	focus = focus:Lerp(focusTarget, focusAlpha)
	camPos = camPos:Lerp(resolveOcclusion(origin, focus, desired), posAlpha)

	-- Impact impulse: decays within shakeDecay, capped at shakeMax, zero when reduced motion is on.
	local shakeOffset = Vector3.zero
	if shakeTime > 0 then
		shakeTime = math.max(0, shakeTime - dt)
		local k = shakeTime / math.max(CameraRig.shakeDecay, 1e-3)
		local amp = shakeAmp * k * k
		shakeOffset = Vector3.new(
			(math.random() * 2 - 1) * amp,
			(math.random() * 2 - 1) * amp,
			0
		)
		lastShakeOffset = shakeOffset
	elseif lastShakeOffset ~= Vector3.zero then
		lastShakeOffset = Vector3.zero
	end

	camera.CFrame = CFrame.lookAt(camPos + shakeOffset, focus)
	local targetFov = FOV_BASE + (FOV_MAX - FOV_BASE) * math.clamp(speed / 165, 0, 1)
	camera.FieldOfView = camera.FieldOfView + (targetFov - camera.FieldOfView) * (1 - math.exp(-3 * dt))
end

function CameraRig.follow(folder)
	laneFolder = folder
	if mode == "follow" then
		return
	end
	mode = "follow"
	missingTime = 0
	followStart = os.clock()
	camPos, focus = nil, nil
	camera = workspace.CurrentCamera
	if camera then
		camera.CameraType = Enum.CameraType.Scriptable
	end
	setControlsEnabled(false)
	RunService:BindToRenderStep(BIND, Enum.RenderPriority.Camera.Value + 1, step)
end

-- Called by the client when the server confirms a meaningful prop hit.
function CameraRig.impulse(strength)
	if mode ~= "follow" or CameraRig.reducedMotion then
		return
	end
	shakeAmp = math.min(CameraRig.shakeMax or 0.15, math.max(shakeAmp * 0.5, strength or 0.1))
	shakeTime = CameraRig.shakeDecay or 0.12
end

-- Ready camera: point the NORMAL Roblox camera at Buster, the muzzle and the course when the
-- player returns to the launcher. This only sets the camera's starting orientation; walking,
-- mouse-look and the default controls stay fully usable afterwards (brief §4).
function CameraRig.frameReady(folder)
	local camera = workspace.CurrentCamera
	if not camera or mode ~= "aim" then
		return
	end
	local origin = folder and folder:GetAttribute("Origin")
	if not origin then
		return
	end
	local dummyFolder = folder:FindFirstChild("Dummy")
	local dummy = dummyFolder and dummyFolder:FindFirstChild("Buster")
	local torso = dummy and (dummy:FindFirstChild("Torso") or dummy.PrimaryPart)
	local target = torso and torso.Position or (origin * CFrame.new(0, 6, -20)).Position
	local eye = origin * CFrame.new(0, 8.5, 22)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		-- Put the player's own camera where the launcher is, still a normal Custom camera.
		camera.CFrame = CFrame.lookAt(eye.Position, target)
	end
end

CameraRig.shakeMax = 0.15
CameraRig.shakeDecay = 0.12
CameraRig.reducedMotion = false

return CameraRig
