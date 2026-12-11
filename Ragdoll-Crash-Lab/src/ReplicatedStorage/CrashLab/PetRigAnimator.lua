--!nocheck
-- Lightweight client-side playback for supplied pet Motor6D pose data.
-- Does not upload or depend on Roblox animation asset IDs.
local RunService = game:GetService("RunService")
local ZERO = { 0, 0, 0, 0, 0, 0 }
local PetRigAnimator = {}
PetRigAnimator.__index = PetRigAnimator

function PetRigAnimator.new(rig, clips)
	local self = setmetatable({}, PetRigAnimator)
	self.motors = {}
	self.clips = clips or {}
	self.current = nil
	self.time = 0
	self.finished = false
	self.connection = nil
	for _, descendant in ipairs(rig:GetDescendants()) do
		if descendant:IsA("Motor6D") and descendant.Part1 then
			self.motors[descendant.Part1.Name] = descendant
		end
	end
	return self
end

function PetRigAnimator:Play(name)
	local clip = self.clips[name]
	if not clip or type(clip.keys) ~= "table" or #clip.keys == 0 then
		return false
	end
	self.current = clip
	self.time = 0
	self.finished = false
	if not self.connection then
		self.connection = RunService.Heartbeat:Connect(function(dt)
			self:_step(dt)
		end)
	end
	return true
end

function PetRigAnimator:_step(dt)
	local clip = self.current
	if not clip then return end
	local duration = math.max(tonumber(clip.duration) or 0, 0.001)
	self.time += dt
	local t = self.time
	if t >= duration then
		if clip.loop then
			t %= duration
		else
			t = duration
			self.finished = true
		end
	end

	local keys = clip.keys
	local a, b = keys[1], keys[#keys]
	for index = 1, #keys - 1 do
		if t >= keys[index].t and t <= keys[index + 1].t then
			a, b = keys[index], keys[index + 1]
			break
		end
	end
	local span = b.t - a.t
	local alpha = span > 0 and math.clamp((t - a.t) / span, 0, 1) or 0
	local function lerp(x, y)
		return x + (y - x) * alpha
	end
	for bone, motor in pairs(self.motors) do
		local poseA = a.p and a.p[bone]
		local poseB = b.p and b.p[bone]
		if not poseA and not poseB then
			motor.Transform = CFrame.identity
		else
			poseA = poseA or ZERO
			poseB = poseB or ZERO
			motor.Transform = CFrame.new(lerp(poseA[4], poseB[4]), lerp(poseA[5], poseB[5]), lerp(poseA[6], poseB[6]))
				* CFrame.Angles(math.rad(lerp(poseA[1], poseB[1])), math.rad(lerp(poseA[2], poseB[2])), math.rad(lerp(poseA[3], poseB[3])))
		end
	end
end

function PetRigAnimator:Destroy()
	if self.connection then
		self.connection:Disconnect()
		self.connection = nil
	end
	self.current = nil
	for _, motor in pairs(self.motors) do
		if motor.Parent then motor.Transform = CFrame.identity end
	end
end

return PetRigAnimator
