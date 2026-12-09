--!nocheck
-- CameraRig.lua (ModuleScript, client)
-- Aim mode  : normal Roblox camera + movement controls (the avatar stays at the launcher controls).
-- Follow mode: smooth scriptable chase camera on Buster; stays on the result after impact.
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

function CameraRig.restore()
	RunService:UnbindFromRenderStep(BIND)
	local camera = workspace.CurrentCamera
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
	local camera = workspace.CurrentCamera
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
	local torso = dummy and dummy:FindFirstChild("Torso")

	if torso then
		missingTime = 0
		local velocity = torso.AssemblyLinearVelocity
		local target = torso.Position + velocity * 0.08
		-- desired camera: behind (lane +Z), above, kept inside the arena and short of the end wall
		local local_ = origin:PointToObjectSpace(target)
		local camLocal = Vector3.new(
			math.clamp(local_.X * 0.85, -34, 34),
			math.max(local_.Y + 13, 12),
			math.clamp(local_.Z + 40, -290, 20) -- 40 studs behind Buster, kept between d = -20 and d = 290
		)
		local desired = origin:PointToWorldSpace(camLocal)
		if not camPos then
			camPos = camera.CFrame.Position
			focus = camPos + camera.CFrame.LookVector * 40
		end
		local posAlpha = 1 - math.exp(-4.5 * dt)
		local focusAlpha = 1 - math.exp(-9 * dt)
		camPos = camPos:Lerp(desired, posAlpha)
		focus = focus:Lerp(target, focusAlpha)
		camera.CFrame = CFrame.lookAt(camPos, focus)
		camera.FieldOfView = 70 + math.clamp(velocity.Magnitude / 12, 0, 12)
	else
		missingTime = missingTime + dt
		if missingTime > 4 then
			CameraRig.restore()
		end
	end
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
	local camera = workspace.CurrentCamera
	camera.CameraType = Enum.CameraType.Scriptable
	setControlsEnabled(false)
	RunService:BindToRenderStep(BIND, Enum.RenderPriority.Camera.Value + 1, step)
end

return CameraRig
