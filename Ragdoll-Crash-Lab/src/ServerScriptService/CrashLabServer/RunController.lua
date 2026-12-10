--!nocheck
-- RunController.lua (ModuleScript)
-- Server-authoritative cannon flight. The launched dummy is a short-lived flight representation;
-- on a valid landing the same player's avatar is handed control at the landing point. There are no
-- crash targets, score rewards, or contract payouts in the egg-retrieval mode.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CrashLab = ReplicatedStorage:WaitForChild("CrashLab")
local Config = require(CrashLab:WaitForChild("Config"))
local LaunchMath = require(CrashLab:WaitForChild("LaunchMath"))

local Build = require(script.Parent.Build)
local DataService = require(script.Parent.DataService)
local LaneService = require(script.Parent.LaneService)
local CourseBuilder = require(script.Parent.CourseBuilder)
local DummyBuilder = require(script.Parent.DummyBuilder)
local PlayerState = require(script.Parent.PlayerState)
local C = Build.Colors
local RunController = {}

local function tiersOf(player)
	local profile = DataService.get(player)
	if profile then
		return profile.data.tiers, profile
	end
	return { spring = 0, rubber = 0, bearings = 0 }, nil
end

---------------------------------------------------------------------
-- Dummy lifecycle
---------------------------------------------------------------------
--- The cosmetic this player currently has on. Session-only: it lives on the LANE, not the profile,
--- so there is nothing to save, nothing to migrate, and no way to gate a cosmetic behind data.
local function cosmeticOf(lane)
	if lane and type(lane.cosmetic) == "string" then
		return lane.cosmetic
	end
	return nil
end

local function destroyDummy(lane)
	if lane.dummy then
		lane.dummy:Destroy()
		lane.dummy = nil
	end
	lane.dummyFolder:ClearAllChildren()
end

function RunController.loadDummy(lane)
	destroyDummy(lane)
	local tiers, profile = tiersOf(lane.player)
	local _, _, cf = LaunchMath.launchState(lane.cf, lane.yaw, lane.pitch, tiers.power or 0)
	lane.dummy = DummyBuilder.build(lane.dummyFolder, cf, tiers, profile and profile.data.hat, cosmeticOf(lane))
end

-- Called after upgrades change or data finishes loading.
--- Choose a cosmetic. Allowed in any state, but only REBUILDS the dummy while Ready: changing a
--- Buster mid-flight would delete the thing being scored, which is exactly the kind of
--- presentation-interfering-with-gameplay the brief forbids.
function RunController.setCosmetic(lane, id)
	if not lane then
		return false
	end
	local ok, Cosmetics = pcall(require, script.Parent.Cosmetics)
	if not ok or not Cosmetics or not Cosmetics.isValid(id) then
		return false
	end
	lane.cosmetic = id
	if lane.state == "Ready" then
		RunController.loadDummy(lane)
	end
	return true
end

function RunController.refreshEquipment(lane)
	local tiers = tiersOf(lane.player)
	CourseBuilder.updateLauncherVisuals(lane, tiers)
	CourseBuilder.aimLauncher(lane, lane.yaw, lane.pitch)
	if lane.state == "Ready" then
		RunController.loadDummy(lane)
	end
end

---------------------------------------------------------------------
-- Legacy prop connection cleanup (the redesigned world has no breakable props)
---------------------------------------------------------------------
local function disconnectProps(lane)
	for _, c in ipairs(lane.propConns or {}) do pcall(function() c:Disconnect() end) end
	lane.propConns = {}
end

local function rebuildProps(lane)
	disconnectProps(lane)
	CourseBuilder.clearProps(lane)
	CourseBuilder.buildProps(lane)
end

---------------------------------------------------------------------
-- Landing handoff (exactly once per flight)
---------------------------------------------------------------------
local function isGrounded(lane, run)
	if not run.torso or not run.torso.Parent then
		return false
	end
	local hit = workspace:Raycast(run.torso.Position, Vector3.new(0, -Config.Run.groundRay, 0), lane.rayParams)
	return hit ~= nil
end

local function resolve(lane, reason)
	local run = lane.run
	if not run or run.resolved then return end
	run.resolved = true -- each flight hands off exactly once; no collision or score payout remains.
	local char = lane.player.Character
	local landingPos = nil
	if (reason == "settled" or reason == "timeout") and run.torso and run.torso.Parent and isGrounded(lane, run) then
		landingPos = run.torso.Position
	end
	local discovered = nil
	if landingPos then
		local d, x = LaunchMath.toLane(lane.cf, landingPos)
		local profile = DataService.get(lane.player)
		for _, nestId in ipairs(Config.Nests.order) do
			local nest = Config.Nests.items[nestId]
			local dx, dd = x - nest.x, d - nest.d
			if dx * dx + dd * dd <= nest.radius * nest.radius then
				discovered = nestId
				if profile and profile.ready then
					profile.data.discoveredNests[nestId] = true
					DataService.markDirty(profile)
				end
				break
			end
		end
	end
	if char and char.Parent then
		local destination = landingPos and CFrame.new(landingPos + Vector3.new(0, 4, 0)) or lane.spawnCF
		if destination then char:PivotTo(destination) end
	end
	destroyDummy(lane)
	lane.run = nil
	lane.state = "Ready"
	RunController.loadDummy(lane)
	PlayerState.event(lane.player, {
		t = "expeditionLanding",
		reason = reason,
		distance = run.maxDist,
		nestId = discovered,
		windX = run.windX,
		spread = run.spreadRadius,
	})
	PlayerState.event(lane.player, { t = "state", state = "Ready", yaw = lane.yaw, pitch = lane.pitch, power = lane.power })
	PlayerState.push(lane.player)
end

---------------------------------------------------------------------
-- Per-frame monitoring of the flying dummy
---------------------------------------------------------------------
local function updateRun(lane, dt)
	local run = lane.run
	local torso = run.torso
	if not torso or not torso.Parent then
		resolve(lane, "lost")
		return
	end

	local pos = torso.Position
	local d, x, y = LaunchMath.toLane(lane.cf, pos)
	if d > run.maxDist then
		run.maxDist = d -- MAX forward horizontal distance, not path length
	end
	run.speedPrev = run.speedNow
	run.speedNow = torso.AssemblyLinearVelocity.Magnitude

	run.acc = run.acc + dt
	if run.acc < Config.Run.tick then
		return
	end
	local step = run.acc
	run.acc = 0
	local age = os.clock() - run.t0
	local R = Config.Run
	local C2 = Config.Course

	-- bounds: fell out, flew over a wall, or otherwise lost
	if y < -40 or math.abs(x) > C2.halfWidth + R.boundsMargin or d > C2.endD + R.boundsMargin or d < C2.startD - R.boundsMargin then
		resolve(lane, "bounds")
		return
	end


	-- grounded AND slow for a continuous interval => settled. Slow moments in the air never count.
	local grounded = isGrounded(lane, run)
	local slow = run.speedNow < R.settleSpeed and torso.AssemblyAngularVelocity.Magnitude < R.settleAngular
	if grounded then
		run.groundTime = run.groundTime + step
	else
		run.groundTime = 0
	end
	if grounded and slow then
		run.settleTimer = run.settleTimer + step
	else
		run.settleTimer = 0
	end

	-- after resting on the ground for a while, bleed off residual jitter so runs end promptly
	if run.groundTime > R.settleAssistDelay and run.speedNow < R.settleSpeed * 3 then
		for _, p in ipairs(run.mainParts) do
			p.AssemblyLinearVelocity = p.AssemblyLinearVelocity * R.settleAssistDrag
			p.AssemblyAngularVelocity = p.AssemblyAngularVelocity * R.settleAssistDrag
		end
	end

	if age >= R.minRunTime and run.settleTimer >= R.settleTime then
		resolve(lane, "settled")
	elseif age >= R.timeout then
		resolve(lane, "timeout")
	end
end

function RunController.step(dt)
	for _, lane in pairs(LaneService.all()) do
		if lane.state == "Flying" and lane.run then
			local ok, err = pcall(updateRun, lane, dt)
			if not ok then
				warn("[CrashLab] run monitor error: " .. tostring(err))
				pcall(resolve, lane, "abort")
				if lane.state == "Flying" then
					pcall(RunController.reset, lane.player)
				end
			end
		end
		-- Resolved is intentionally left alone here: no timer, no automatic reset.
	end
end

---------------------------------------------------------------------
-- Player actions (all validated)
---------------------------------------------------------------------
function RunController.initLane(lane)
	rebuildProps(lane)
	lane.rayParams = RaycastParams.new()
	lane.rayParams.FilterType = Enum.RaycastFilterType.Exclude
	lane.rayParams.FilterDescendantsInstances = { lane.dummyFolder, lane.debris }
	lane.state = "Ready"
	RunController.refreshEquipment(lane)
end

function RunController.setAim(player, yaw, pitch, power)
	local lane = LaneService.get(player)
	if not lane or lane.state ~= "Ready" then
		return
	end
	if not LaunchMath.isNumber(yaw) or not LaunchMath.isNumber(pitch) then
		return
	end
	-- Power is optional so an older client that only sends yaw/pitch keeps working; anything
	-- non-numeric is ignored rather than trusted, and the value is clamped server-side below.
	if LaunchMath.isNumber(power) then
		lane.power = LaunchMath.sanitizePower(power, lane.power)
	end
	local now = os.clock()
	if now - lane.lastAim < Config.Aim.serverMinInterval then
		return
	end
	lane.lastAim = now
	lane.yaw, lane.pitch = LaunchMath.sanitizeAim(yaw, pitch, lane.yaw, lane.pitch)
	CourseBuilder.aimLauncher(lane, lane.yaw, lane.pitch)
	if lane.dummy then
		local tiers = tiersOf(player)
		local _, _, cf = LaunchMath.launchState(lane.cf, lane.yaw, lane.pitch, tiers.power or 0, lane.power)
		lane.dummy:PivotTo(cf)
	end
end

function RunController.launch(player, yaw, pitch, power)
	local lane = LaneService.get(player)
	local profile = DataService.get(player)
	if not lane or not profile or not profile.ready then
		return
	end
	if lane.state ~= "Ready" or not lane.dummy or not lane.dummy.Parent then
		return
	end
	local now = os.clock()
	if now - lane.lastLaunch < Config.Launch.minInterval then
		return
	end
	lane.lastLaunch = now

	lane.yaw, lane.pitch = LaunchMath.sanitizeAim(yaw, pitch, lane.yaw, lane.pitch)
	lane.power = LaunchMath.sanitizePower(power, lane.power)
	local tiers = profile.data.tiers
	local powerLevel = 0 -- legacy powerLevel is preserved in the save but not double-counted with Cannon Power.
	local _, baseVelocity, poseCF = LaunchMath.launchState(lane.cf, lane.yaw, lane.pitch, tiers.power or 0, lane.power, powerLevel)
	local shotWind = lane.windX or 0
	local velocity = LaunchMath.windAdjustedVelocity(baseVelocity, shotWind, lane.cf)
	local startPos = select(1, LaunchMath.launchState(lane.cf, lane.yaw, lane.pitch, tiers.power or 0, lane.power, powerLevel))
	local _, predictedDistance = LaunchMath.predictedLanding(lane.cf, startPos, baseVelocity, lane.cf.Position.Y + Config.Launch.hoverHeight, shotWind)
	local luckBonus = 0
	if profile.data.equippedPetUid and Config.PetDispenser then
		for _, entry in ipairs(profile.data.petInventory or {}) do
			if entry.uid == profile.data.equippedPetUid then
				local pet = Config.PetDispenser.pets[entry.id]
				if pet and pet.perkType == "luck" then luckBonus = pet.perkValue or 0 end
			end
		end
	end
	local spreadRadius = LaunchMath.spreadRadius(predictedDistance, tiers.luck or 0, luckBonus)
	local randomUnit = lane.qaSpreadRng and lane.qaSpreadRng:NextNumber() or math.random()
	local sample = (randomUnit * 2 - 1) * spreadRadius
	local flightSeconds = LaunchMath.flightTimeToGround(startPos, velocity, lane.cf.Position.Y + Config.Launch.hoverHeight)
	velocity = LaunchMath.withSpread(velocity, sample, flightSeconds, lane.cf)

	CourseBuilder.aimLauncher(lane, lane.yaw, lane.pitch)
	lane.dummy:PivotTo(poseCF)
	CourseBuilder.releaseProps(lane)

	local mainParts = DummyBuilder.mainParts(lane.dummy)
	DummyBuilder.setAnchored(lane.dummy, false)
	for _, p in ipairs(mainParts) do
		pcall(function()
			p:SetNetworkOwner(nil) -- server simulates Buster: no client can fake a result
		end)
	end
	for _, p in ipairs(mainParts) do
		p.AssemblyLinearVelocity = velocity
		p.AssemblyAngularVelocity = Vector3.zero
	end
	local torso = lane.dummy:FindFirstChild("Torso")
	if torso then
		torso.AssemblyAngularVelocity = lane.cf:VectorToWorldSpace(Vector3.new(Config.Launch.spin, 0, 0))
	end

	lane.run = {
		t0 = os.clock(),
		torso = torso,
		mainParts = mainParts,
		maxDist = 0,
		windX = shotWind,
		spreadRadius = spreadRadius,
		resolved = false,
		speedNow = velocity.Magnitude,
		speedPrev = velocity.Magnitude,
		acc = 0,
		groundTime = 0,
		settleTimer = 0,
	}
	lane.state = "Flying"
	lane.autoResetAt = nil

	-- launcher puff at the muzzle
	local barrelPart = lane.barrel.PrimaryPart
	local muzzle = barrelPart.Position + barrelPart.CFrame.LookVector * Config.Launcher.barrelLength
	Build.puff(lane, muzzle, C.White, 3, 16)

	PlayerState.event(player, { t = "state", state = "Flying", yaw = lane.yaw, pitch = lane.pitch, power = lane.power })
	PlayerState.push(player)
end

-- Manual reset / Try Again. Safe in any state and safe to call repeatedly:
--   * a reset generation counter means the reward path (resolve) can only run once per run
--   * resetting from Resolved pays nothing at all (the run was already resolved there)
--   * the whole thing is synchronous, so two near-simultaneous clicks cannot interleave
function RunController.reset(player)
	local lane = LaneService.get(player)
	if not lane or lane.state == "Loading" or lane.state == "Released" then
		return false
	end
	-- one reset at a time per lane: a second click landing in the same frame is a no-op
	if lane.resetting then
		return false
	end
	lane.resetting = true
	-- pcall so a failure mid-reset can never leave the lane permanently "resetting"
	local ok, err = pcall(function()
		-- During flight, resolve early so earned points still pay once (no landing bonus).
		-- From Resolved there is nothing to pay: the result already exists.
		if lane.state == "Flying" and lane.run and not lane.run.resolved then
			resolve(lane, "abort")
		end
		if lane.run then
			lane.run.resolved = true
		end
		lane.run = nil
		lane.autoResetAt = nil
		if lane.debris then
			lane.debris:ClearAllChildren()
		end
		destroyDummy(lane)
		rebuildProps(lane)
		lane.state = "Ready"
		RunController.loadDummy(lane)
		CourseBuilder.aimLauncher(lane, lane.yaw, lane.pitch)
		-- aim is deliberately preserved across retry (brief §3)
		PlayerState.event(player, { t = "state", state = "Ready", yaw = lane.yaw, pitch = lane.pitch, power = lane.power, phrase = "Aim for a nest when you are ready." })
		PlayerState.push(player)
	end)
	lane.resetting = false
	if not ok then
		warn("[CrashLab] reset error: " .. tostring(err))
	end
	return true
end

-- Called when a lane is being torn down (player left).
function RunController.dispose(lane)
	if lane.run then
		lane.run.resolved = true
		lane.run = nil
	end
	disconnectProps(lane)
end

return RunController
