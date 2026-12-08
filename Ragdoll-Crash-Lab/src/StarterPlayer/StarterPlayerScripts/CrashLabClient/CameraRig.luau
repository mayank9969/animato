--!nonstrict
--[[
	RAGDOLL CRASH LAB — CameraRig.luau (client)
	Three camera modes, all smoothed, none of them tangled in ragdoll rotation:

	  default: a STUDIO DEFAULT PLAYER CAMERA while the operator stands at the controls
	           (third/first person, mouse or touch) so aiming matches normal Roblox
	           expectations; the trajectory preview and the cannon do the guiding.
	           The HUD aim buttons and drag also steer the cannon.
	  flight : follows Buster's body centre (a replicated marker, not a limb), from a
	           fixed offset that only drifts for height, with a stable horizon. It does
	           NOT inherit Buster's tumble.
	  result : eases out to a higher 3/4 view so the impact site stays visible.
	  menu   : when the operator walks away from the deck, a normal follow camera is
	           restored so they can walk around the yard.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.CrashLabShared.Config)

local CameraRig = {}
CameraRig.__index = CameraRig

local function ease(current: Vector3, target: Vector3, alpha: number): Vector3
	return current:Lerp(target, math.clamp(alpha, 0, 1))
end

function CameraRig.new()
	local self = setmetatable({}, CameraRig)
	self.camera = workspace.CurrentCamera
	self.mode = "menu"
	self.inMenu = true -- unused placeholder kept for API clarity
	self.laneCFrame = CFrame.new()
	self.laneIndex = 1
	self.focus = Vector3.new()
	self.aimYaw = Config.Launcher.DefaultYaw
	self.aimPitch = Config.Launcher.DefaultPitch
	self.currentPosition = nil
	self.currentLook = nil
	self.connection = nil
	self.marker = nil
	self.lastRunState = "ready"
	self.resultHoldUntil = 0
	return self
end

function CameraRig:AttachLane(laneIndex: number, laneCFrame: CFrame, marker: BasePart?)
	self.laneIndex = laneIndex
	self.laneCFrame = laneCFrame
	self.marker = marker
end

function CameraRig:SetMarker(marker: BasePart?)
	self.marker = marker
end

-- Called by the client controller each time the aim changes.
function CameraRig:SetAim(yaw: number, pitch: number)
	self.aimYaw = yaw
	self.aimPitch = pitch
end

function CameraRig:SetMenu(isMenu: boolean)
	self.inMenu = isMenu
end

-- "ready" | "flying" | "result" | "menu"
function CameraRig:SetMode(mode: string)
	if mode == self.mode then
		return
	end
	self.mode = mode
	if mode == "default" then
		self.camera.CameraType = Enum.CameraType.Custom
		self.currentPosition = nil
		self.currentLook = nil
	else
		self.camera.CameraType = Enum.CameraType.Scriptable
		self.camera.CameraSubject = nil
	end
end

-- Aim camera target: behind and above the operator, looking forward down the lane.
-- The aim direction only nudges the look target slightly, which keeps the horizon
-- level and still shows which way the cannon points.
function CameraRig:_aimTargets(): (Vector3, Vector3)
	local localPos = Vector3.new(0, 24, -22)
	local position = (self.laneCFrame * CFrame.new(localPos)).Position
	local yaw = math.rad(self.aimYaw)
	local pitchOffset = (self.aimPitch - 22) * 0.35
	local forward = Vector3.new(math.sin(yaw) * 90, 6 + pitchOffset, math.cos(yaw) * 90)
	local look = (self.laneCFrame * CFrame.new(0, 7, 70)).Position + forward
	return position, look
end

function CameraRig:_flightTargets(): (Vector3, Vector3)
	local focus
	if self.marker and self.marker.Parent then
		focus = self.marker.Position
	else
		focus = self.focus
	end
	-- Keep a stable behind-and-above framing: offset is fixed relative to the lane,
	-- never relative to Buster's spin.
	local offset = Vector3.new(0, 17, -26)
	local lookOffset = Vector3.new(0, -1, 12)
	local look = focus + lookOffset
	local position = focus + offset
	-- Clamp the camera above the floor and inside the course width.
	local localPos = self.laneCFrame:PointToObjectSpace(position)
	localPos = Vector3.new(math.clamp(localPos.X, -Config.Lane.HalfWidth + 3, Config.Lane.HalfWidth - 3), math.max(localPos.Y, 6), math.clamp(localPos.Z, -6, Config.Lane.BackstopZ - 4))
	position = self.laneCFrame:PointToWorldSpace(localPos)
	return position, look
end

function CameraRig:_resultTargets(): (Vector3, Vector3)
	local focus = self.focus
	local position = focus + Vector3.new(6, 26, -32)
	local look = focus + Vector3.new(0, 0, 4)
	return position, look
end

function CameraRig:SetFocusPosition(position: Vector3)
	self.focus = position
end

function CameraRig:Start()
	self.connection = RunService.RenderStepped:Connect(function(dt)
		if self.mode == "default" then
			return -- let the engine drive the normal player camera
		end
		local targetPos, targetLook
		if self.mode == "flight" then
			targetPos, targetLook = self:_flightTargets()
		else
			targetPos, targetLook = self:_resultTargets()
		end

		if self.currentPosition == nil then
			self.currentPosition = targetPos
			self.currentLook = targetLook
		else
			local speed = if self.mode == "flight" then 9 else 5
			local alpha = 1 - math.exp(-speed * dt)
			self.currentPosition = ease(self.currentPosition, targetPos, alpha)
			self.currentLook = ease(self.currentLook or targetLook, targetLook, 1 - math.exp(-7 * dt))
		end

		local camera = workspace.CurrentCamera
		if camera and camera ~= self.camera then
			self.camera = camera
		end
		camera.CFrame = CFrame.lookAt(self.currentPosition, self.currentLook)
		-- Keep the field of view steady on touch devices.
		camera.FieldOfView = 68
	end)

	workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
		self.camera = workspace.CurrentCamera
	end)
end

function CameraRig:Stop()
	if self.connection then
		self.connection:Disconnect()
		self.connection = nil
	end
end

return CameraRig
