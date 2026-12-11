--!strict
-- Ragdoll Crash Lab - ProceduralAnimator (generated, UNTESTED in Studio).
-- Plays the pose data in RCL_AnimationData by writing Motor6D.Transform every frame. No asset upload needed.
-- Usage (LocalScript or Script):
--   local Data = require(path.to.RCL_AnimationData)
--   local Animator = require(path.to.RCL_ProceduralAnimator)
--   local a = Animator.new(workspace.RCL_Guardian_Rig, Data.Guardian)
--   a:Play("Searching")
-- The rig must have Motor6Ds whose Part1.Name equals the bone name (the supplied .rbxmx rigs do).
local RunService = game:GetService("RunService")
local ZERO = {0, 0, 0, 0, 0, 0}
local Animator = {}
Animator.__index = Animator

function Animator.new(rig: Model, clips: {[string]: any})
	local self = setmetatable({}, Animator)
	self.motors = {} :: {[string]: Motor6D}
	for _, d in ipairs(rig:GetDescendants()) do
		if d:IsA("Motor6D") and d.Part1 then self.motors[d.Part1.Name] = d end
	end
	self.clips = clips; self.current = nil; self.time = 0; self.speed = 1; self.finished = false; self.conn = nil
	return self
end

function Animator:Play(name: string, speed: number?)
	local clip = self.clips[name]
	assert(clip, "RCL: unknown clip " .. name)
	self.current = clip; self.time = 0; self.speed = speed or 1; self.finished = false
	if not self.conn then self.conn = RunService.Heartbeat:Connect(function(dt) self:_step(dt) end) end
end

function Animator:Stop()
	if self.conn then self.conn:Disconnect(); self.conn = nil end
	self.current = nil
	for _, m in pairs(self.motors) do m.Transform = CFrame.identity end
end

function Animator:_step(dt: number)
	local clip = self.current
	if not clip then return end
	self.time += dt * self.speed
	local t = self.time
	if t >= clip.duration then
		if clip.loop then t = t % clip.duration else t = clip.duration; self.finished = true end
	end
	local keys = clip.keys
	local a, b = keys[1], keys[#keys]
	for i = 1, #keys - 1 do
		if t >= keys[i].t and t <= keys[i + 1].t then a = keys[i]; b = keys[i + 1]; break end
	end
	local span = b.t - a.t
	local u = if span > 0 then (t - a.t) / span else 0
	for bone, motor in pairs(self.motors) do
		local pa, pb = a.p[bone], b.p[bone]
		if not pa and not pb then
			motor.Transform = CFrame.identity
		else
			pa = pa or ZERO; pb = pb or ZERO
			local function L(i: number) return pa[i] + (pb[i] - pa[i]) * u end
			motor.Transform = CFrame.new(L(4), L(5), L(6)) * CFrame.Angles(math.rad(L(1)), math.rad(L(2)), math.rad(L(3)))
		end
	end
end
return Animator
