--!nocheck
-- Cinematics.lua (ModuleScript, client) - the three "cutscenes" from the production brief.
--
-- These are deliberately NOT camera cuts. The brief is explicit: the player keeps full
-- control, the chase camera never leaves Buster's torso, and pressing LAUNCH cancels
-- whatever presentation is running. So each "cutscene" here is a short, interruptible
-- presentation beat that runs on the model in front of the player's existing camera:
--
--   A  Welcome to the Lab    - Buster's head tilts, aim UI flashes, one PA line. Exits the
--                              instant the player aims or launches.
--   B  Heavy Spring fitted   - coil snaps onto the housing, steam puff, Buster's arm gesture.
--   C  Sign shattered        - the sign's panel actually falls (server does that), plus a
--                              top-centre banner, a horn cue slot and the Hardhat unlock.
--
-- Every beat is one-shot, bounded, and cleans up after itself. No yields block input.

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local player = Players.LocalPlayer

local Cinematics = {}

local running = {}
local reducedMotion = false

function Cinematics.setReducedMotion(on)
	reducedMotion = on == true
end

local function laneFolder()
	local root = workspace:FindFirstChild("CrashLabLanes")
	if not root then
		return nil
	end
	for _, lane in ipairs(root:GetChildren()) do
		local dummy = lane:FindFirstChild("Dummy")
		if dummy and dummy:FindFirstChild("Buster") then
			local owner = lane:GetAttribute("Owner")
			if owner == nil or owner == player.UserId or lane:GetAttribute("Player") == player.Name then
				return lane
			end
		end
	end
	return nil
end

local function buster()
	local lane = laneFolder()
	local dummy = lane and lane:FindFirstChild("Dummy")
	local model = dummy and dummy:FindFirstChild("Buster")
	return model, lane
end

local function cancel(name)
	local token = running[name]
	running[name] = (token or 0) + 1
	return running[name]
end

local function alive(name, token)
	return running[name] == token
end

-------------------------------------------------------------------------------
-- A: Welcome to the egg-retrieval hub (first session only, fully interruptible)
-------------------------------------------------------------------------------
function Cinematics.welcome(announcer, ui)
	local token = cancel("welcome")
	local model = buster()
	-- 0.5 s: head tilts 15 degrees left, then straightens
	local head = model and model:FindFirstChild("Head")
	if head and not reducedMotion then
		local base = head.CFrame
		local tilt = base * CFrame.Angles(0, math.rad(15), 0)
		TweenService:Create(head, TweenInfo.new(0.35, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { CFrame = tilt }):Play()
		task.delay(0.5, function()
			if alive("welcome", token) and head.Parent then
				TweenService:Create(head, TweenInfo.new(0.45, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { CFrame = base }):Play()
			end
		end)
	end
	-- 1.2 s: aim UI indicator flashes softly
	task.delay(1.2, function()
		if alive("welcome", token) and ui then
			ui.toast("Aim for a nest, collect an egg, then return safely.", Color3.fromRGB(255, 226, 150))
		end
	end)
	-- announcer line is queued through the real priority system
	if announcer then
		announcer.say("WEL-01")
	end
	task.delay(2.5, function()
		if alive("welcome", token) then
			running.welcome = nil
		end
	end)
	return function()
		cancel("welcome")
	end
end

-------------------------------------------------------------------------------
-- B: First Heavy Spring installation (never blocks LAUNCH)
-------------------------------------------------------------------------------
function Cinematics.springFitted(announcer, ui)
	local token = cancel("spring")
	local model, lane = buster()
	local gesture = nil
	local rightArm = model and (model:FindFirstChild("RightArm") or model:FindFirstChild("Right Arm"))
	if rightArm and rightArm:IsA("BasePart") and not reducedMotion then
		local base = rightArm.CFrame
		local raised = base * CFrame.Angles(0, 0, math.rad(30))
		TweenService:Create(rightArm, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CFrame = raised }):Play()
		gesture = task.delay(0.6, function()
			if alive("spring", token) and rightArm.Parent then
				TweenService:Create(rightArm, TweenInfo.new(0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut), { CFrame = base }):Play()
			end
		end)
	end
	-- steam puff at the launcher base (local, bounded)
	if lane and not reducedMotion then
		local origin = lane:GetAttribute("Origin")
		if origin then
			local puff = Instance.new("Part")
			puff.Name = "SpringSteam"
			puff.Size = Vector3.new(2, 2, 2)
			puff.Shape = Enum.PartType.Ball
			puff.Anchored = true
			puff.CanCollide = false
			puff.CanQuery = false
			puff.CanTouch = false
			puff.Material = Enum.Material.SmoothPlastic
			puff.Color = Color3.new(1, 1, 1)
			puff.Transparency = 0.45
			puff.CFrame = origin * CFrame.new(0, 3, -2)
			puff.Parent = workspace:FindFirstChild("CrashLabLocalFX") or workspace
			TweenService:Create(puff, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Transparency = 1,
				Size = Vector3.new(7, 7, 7),
			}):Play()
			Debris:AddItem(puff, 0.5)
		end
	end
	if ui then
		ui.toast("HEAVY SPRING INSTALLED", Color3.fromRGB(255, 226, 150))
	end
	if announcer then
		announcer.say("UPG-01")
	end
	return function()
		if gesture then
			task.cancel(gesture)
		end
		cancel("spring")
	end
end

-------------------------------------------------------------------------------
-- C: Final sign shattered / Golden Hardhat (banner only; the server owns the break)
-------------------------------------------------------------------------------
function Cinematics.signShattered(announcer, ui, onComplete)
	local token = cancel("sign")
	if ui then
		ui.banner("CERTIFIED UNBREAKABLE SHATTERED!  GOLDEN HARDHAT UNLOCKED", 4.0)
	end
	if announcer then
		announcer.say("SGN-01")
	end
	-- 0.8 s: the celebration banner (above) and the horn slot. The horn has no asset in this
	-- build, so we only record that the cue fired; nothing is faked and no id is invented.
	task.delay(0.8, function()
		if alive("sign", token) then
			Cinematics.lastHornAt = os.clock()
		end
	end)
	task.delay(2.0, function()
		if alive("sign", token) then
			if ui then
				ui.pulseLaunch()
			end
			if onComplete then
				onComplete()
			end
		end
	end)
	return function()
		cancel("sign")
	end
end

-- Launch always cancels presentation beats (brief §8.2 "Launch overrides everything").
function Cinematics.cancelAll()
	running.welcome = (running.welcome or 0) + 1
	running.spring = (running.spring or 0) + 1
	running.sign = (running.sign or 0) + 1
end

return Cinematics
