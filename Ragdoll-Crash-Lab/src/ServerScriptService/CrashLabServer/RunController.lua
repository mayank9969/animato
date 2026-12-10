--!nocheck
-- RunController.lua (ModuleScript)
-- Server-authoritative run state machine, per lane:
--   Ready (dummy loaded in launcher) -> Flying (launched, monitored) -> Resolved (rewards paid ONCE, result shown)
--   -> reset -> Ready.
--
-- Resolved is TERMINAL until the player acts: there is deliberately no auto-reset timer, so the
-- result stays on screen for as long as the player wants (brief §3). The only exits from Resolved
-- are RunController.reset (Try Again / Reset Run) and dispose (player left).
--
-- Manual reset during flight resolves the run early (no landing bonus) then resets, paying once.
-- Score is computed ONLY through Scoring.compute (single source of truth).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CrashLab = ReplicatedStorage:WaitForChild("CrashLab")
local Config = require(CrashLab:WaitForChild("Config"))
local Scoring = require(CrashLab:WaitForChild("Scoring"))
local LaunchMath = require(CrashLab:WaitForChild("LaunchMath"))

local Build = require(script.Parent.Build)
local DataService = require(script.Parent.DataService)
local LaneService = require(script.Parent.LaneService)
local CourseBuilder = require(script.Parent.CourseBuilder)
local DummyBuilder = require(script.Parent.DummyBuilder)
local PlayerState = require(script.Parent.PlayerState)
-- Lazily acquired: ScoreboardService broadcasts to every client, and RunController is loaded by
-- suites that have no remotes at all. Resolving it on first payout keeps the dependency optional.
local ScoreboardService = nil

local C = Build.Colors
local RunController = {}

local function pick(list)
	return list[math.random(#list)]
end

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
	local _, _, cf = LaunchMath.launchState(lane.cf, lane.yaw, lane.pitch, tiers.spring)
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
-- Prop hits
---------------------------------------------------------------------
local function fireHit(lane, kind, pos, points, text, tier)
	PlayerState.event(lane.player, { t = "hit", kind = kind, pos = pos, points = points, text = text, tier = tier })
end

local function breakCrate(lane, entry)
	local body = entry.model.PrimaryPart
	if not body or not entry.model.Parent then
		return
	end
	local pos, color = body.Position, body.Color
	local vel = body.AssemblyLinearVelocity
	for _ = 1, Config.Limits.crateDebrisPieces do
		Build.debrisPiece(
			lane,
			pos + Vector3.new(math.random() * 2 - 1, math.random() * 2, math.random() * 2 - 1),
			color,
			vel * 0.4 + Vector3.new(math.random() * 20 - 10, 15 + math.random() * 15, math.random() * 20 - 10)
		)
	end
	Build.puff(lane, pos, C.White, 2, 9)
	entry.model:Destroy()
end

local function breakSign(lane, entry, dummyVelocity)
	local model = entry.model
	if not model.Parent then
		return
	end
	local parts = {}
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then
			parts[#parts + 1] = d
		end
	end
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("WeldConstraint") then
			d:Destroy()
		end
	end
	for _, p in ipairs(parts) do
		p.Anchored = false
	end
	for _, p in ipairs(parts) do
		pcall(function()
			p:SetNetworkOwner(nil)
		end)
		p.AssemblyLinearVelocity = dummyVelocity * 0.6 + Vector3.new(math.random() * 24 - 12, 25 + math.random() * 20, math.random() * 10 - 5)
		p.AssemblyAngularVelocity = Vector3.new(math.random() * 6 - 3, math.random() * 6 - 3, math.random() * 6 - 3)
	end
	local pos = model.PrimaryPart and model.PrimaryPart.Position or lane.cf.Position
	for _ = 1, 6 do
		Build.debrisPiece(lane, pos + Vector3.new(math.random() * 16 - 8, 4 + math.random() * 8, 0), C.Yellow, Vector3.new(math.random() * 40 - 20, 20 + math.random() * 25, math.random() * 30 - 15))
	end
	Build.puff(lane, pos, C.Yellow, 4, 24)
end

local function onTouched(lane, entry, other)
	local run = lane.run
	if not run or run.resolved or lane.state ~= "Flying" or entry.scored then
		return
	end
	if other.Parent ~= lane.dummy then
		return -- only direct hits from Buster count
	end
	local speed = math.max(run.speedNow or 0, run.speedPrev or 0)
	if speed < entry.minSpeed then
		return
	end
	entry.scored = true -- each prop scores at most once per run

	local S = Config.Scoring
	local pos = other.Position
	if entry.kind == "Crate" then
		-- The value comes from the CRATE, never from a constant and never from the client. It was
		-- stamped by CourseBuilder from the stack's tier, so a far crate is worth more than a near
		-- one and three far crates are not three times the near value.
		run.crates = run.crates + 1
		local points = entry.points or Scoring.crateValue(entry.tier)
		run.crateList[#run.crateList + 1] = { tier = entry.tier }
		run.cratePoints = run.cratePoints + points
		-- the line names the tier too, so the far end sounds bigger than the near end
		local tierLines = (entry.tier == "Far" and Config.Text.crateFar)
			or (entry.tier == "Mid" and Config.Text.crateMid)
			or (entry.tier == "Near" and Config.Text.crateNear)
			or Config.Text.crate
		fireHit(lane, "Crate", pos, points, pick(tierLines), entry.tier)
		Build.puff(lane, pos, C.White, 2, 10) -- immediate readable "pop" at the contact point
		task.defer(breakCrate, lane, entry)
	elseif entry.kind == "Pin" then
		run.pins = run.pins + 1
		fireHit(lane, "Pin", pos, S.pin, pick(Config.Text.pin))
		-- Pins must REACT visibly (brief §7). They stay anchored in the lane, so the reaction is
		-- an impulse applied to the whole pin assembly plus a bigger puff. Reuses existing helpers:
		-- no new effect system, no audio assets.
		local body = entry.model.PrimaryPart
		if body and body:IsA("BasePart") then
			local push = (other.AssemblyLinearVelocity.Magnitude > 0) and other.AssemblyLinearVelocity.Unit or lane.cf.LookVector
			local strength = math.clamp(run.speedNow or 0, 10, 120)
			for _, d in ipairs(entry.model:GetDescendants()) do
				if d:IsA("BasePart") then
					pcall(function()
						d.AssemblyLinearVelocity = push * strength * 0.55
							+ Vector3.new(math.random() * 10 - 5, 8 + math.random() * 10, math.random() * 10 - 5)
						d.AssemblyAngularVelocity = Vector3.new(math.random() * 8 - 4, math.random() * 8 - 4, math.random() * 8 - 4)
					end)
				end
			end
		end
		Build.puff(lane, pos, C.Yellow, 3, 12)
	elseif entry.kind == "Sign" then
		run.signBroken = true
		fireHit(lane, "Sign", pos, S.sign, pick(Config.Text.sign))
		local vel = other.AssemblyLinearVelocity
		task.defer(breakSign, lane, entry, vel)
	end
end

local function disconnectProps(lane)
	for _, c in ipairs(lane.propConns or {}) do
		pcall(function()
			c:Disconnect()
		end)
	end
	lane.propConns = {}
end

local function bindProps(lane)
	disconnectProps(lane) -- always drop the previous connections: repeated resets must not stack
	lane.propConns = {}
	for _, entry in ipairs(lane.props) do
		for _, d in ipairs(entry.model:GetDescendants()) do
			if d:IsA("BasePart") then
				lane.propConns[#lane.propConns + 1] = d.Touched:Connect(function(other)
					onTouched(lane, entry, other)
				end)
			end
		end
	end
end

local function rebuildProps(lane)
	disconnectProps(lane)
	CourseBuilder.clearProps(lane)
	CourseBuilder.buildProps(lane)
	bindProps(lane)
end

---------------------------------------------------------------------
-- Resolving a run (pays out exactly once)
---------------------------------------------------------------------
local function isGrounded(lane, run)
	if not run.torso or not run.torso.Parent then
		return false
	end
	local hit = workspace:Raycast(run.torso.Position, Vector3.new(0, -Config.Run.groundRay, 0), lane.rayParams)
	return hit ~= nil
end

local function landingPad(lane, run)
	local d, x = LaunchMath.toLane(lane.cf, run.torso.Position)
	for _, pad in ipairs(Config.Course.pads) do
		local dd = d - pad.d
		if dd * dd + x * x <= pad.radius * pad.radius then
			return pad.name
		end
	end
	return nil
end

local function resolve(lane, reason)
	local run = lane.run
	if not run or run.resolved then
		return
	end
	run.resolved = true -- guard: rewards below can only ever run once for this run table

	local landing = nil
	if (reason == "settled" or reason == "timeout") and run.torso and run.torso.Parent and isGrounded(lane, run) then
		landing = landingPad(lane, run)
	end
	local result = Scoring.compute(run.maxDist, run.crateList, run.pins, landing, run.signBroken)

	local profile = DataService.get(lane.player)
	local newBest = { distance = false, props = false, score = false }
	local hatUnlocked = false
	local coinsTotal = 0
	if profile and profile.ready then
		local data = profile.data
		local baseCoins = result.coins
		local rebirths = data.rebirths or 0
		local petTier = data.petTier or 0
		local rebirthMult = 1 + rebirths * 0.5
		local petMult = run.petMultiplier or (1 + petTier * 0.25)
		local multiplier = rebirthMult * petMult
		result.baseCoins = baseCoins
		result.rebirths = rebirths
		result.petTier = petTier
		result.rebirthMultiplier = rebirthMult
		result.petMultiplier = petMult
		result.multiplier = multiplier
		local runCoins = math.floor(baseCoins * multiplier)
		local contractBonus = 0
		if run.contractId and Config.Contracts and Config.Contracts.items[run.contractId] then
			local c = Config.Contracts.items[run.contractId]
			local hitCount = c.targetType == "pins" and result.pins or result.crates
			local completed = hitCount >= c.targetCount
			if completed then
				contractBonus = c.bonusCoins or 0
			end
			result.contract = {
				id = c.id,
				name = c.name,
				goalText = c.goalText,
				completed = completed,
				bonusCoins = contractBonus,
			}
		end
		result.runCoins = runCoins
		result.contractBonus = contractBonus
		result.coins = runCoins + contractBonus
		data.coins = math.min(data.coins + result.coins, Config.Data.maxCoins)
		data.runs = data.runs + 1
		if result.distance > data.best.distance then
			data.best.distance = result.distance
			newBest.distance = true
		end
		if result.props > data.best.props then
			data.best.props = result.props
			newBest.props = true
		end
		if result.total > data.best.score then
			data.best.score = result.total
			newBest.score = true
		end
		if result.signBroken and not data.hat then
			data.hat = true
			hatUnlocked = true
			DummyBuilder.attachHatToCharacter(lane.player.Character)
		end
		coinsTotal = data.coins
		DataService.markDirty(profile)
	end

	local phrase
	if hatUnlocked then
		phrase = Config.Text.hat
		if Config.Text.reaction and Config.Text.reaction.hat then
			phrase = phrase .. "  " .. pick(Config.Text.reaction.hat)
		end
	elseif landing then
		phrase = Config.Text.landing[landing]
	elseif newBest.score and Config.Text.reaction and Config.Text.reaction.newBest then
		phrase = pick(Config.Text.reaction.newBest)
	elseif result.total <= 0 and Config.Text.reaction and Config.Text.reaction.zero then
		phrase = pick(Config.Text.reaction.zero)
	else
		phrase = pick(Config.Text.reset)
	end

	-- Session scoreboard: record this player's best score so far. Only a RESOLVED run counts, so an
	-- abandoned or failed run never appears on the board. Best-per-player is enforced in SessionBoard.
	if not ScoreboardService then
		local okMod, mod = pcall(require, script.Parent.ScoreboardService)
		if okMod and mod then
			ScoreboardService = mod
		else
			ScoreboardService = false -- don't retry on every run
		end
	end
	if ScoreboardService then
		pcall(ScoreboardService.record, lane.player, result.total)
	end

	lane.state = "Resolved"
	-- No auto-reset: the result waits for Try Again / Reset Run (brief §3). resetIn stays in the
	-- payload as nil so an older client cannot render a countdown that will never happen.
	lane.autoResetAt = nil
	PlayerState.event(lane.player, {
		t = "result",
		reason = reason,
		result = result,
		coinsTotal = coinsTotal,
		newBest = newBest,
		hatUnlocked = hatUnlocked,
		phrase = phrase,
		resetIn = nil,
		manualResult = true,
	})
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

	-- live progress for the HUD
	run.progressTimer = run.progressTimer + step
	if run.progressTimer >= R.progressInterval then
		run.progressTimer = 0
		local live = Scoring.compute(run.maxDist, run.crateList, run.pins, nil, run.signBroken)
		PlayerState.event(lane.player, {
			t = "progress",
			distance = live.distance,
			score = live.total,
			crates = live.crates,
			cratePoints = live.cratePoints,
			pins = live.pins,
			sign = live.signBroken,
		})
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
		local _, _, cf = LaunchMath.launchState(lane.cf, lane.yaw, lane.pitch, tiers.spring, lane.power)
		lane.dummy:PivotTo(cf)
	end
end

function RunController.launch(player, yaw, pitch, power, contractId)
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
	local profile = DataService.get(player)
	local powerLevel = profile and profile.data.powerLevel or 0
	local _, velocity, poseCF = LaunchMath.launchState(lane.cf, lane.yaw, lane.pitch, tiers.spring, lane.power, powerLevel)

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

	local equippedPetMult = 1
	if profile.data.equippedPetUid and Config.PetDispenser then
		for _, entry in ipairs(profile.data.petInventory or {}) do
			if entry.uid == profile.data.equippedPetUid and Config.PetDispenser.pets[entry.id] then
				equippedPetMult = Config.PetDispenser.pets[entry.id].multiplier or 1
				break
			end
		end
	elseif (profile.data.petTier or 0) > 0 then
		equippedPetMult = 1 + profile.data.petTier * 0.25
	end
	local validContractId = (type(contractId) == "string" and Config.Contracts and Config.Contracts.items[contractId]) and contractId or nil
	lane.run = {
		t0 = os.clock(),
		torso = torso,
		mainParts = mainParts,
		maxDist = 0,
		crates = 0,
		cratePoints = 0,
		crateList = {}, -- one entry per crate actually hit, so Scoring sums real values
		pins = 0,
		contractId = validContractId,
		petMultiplier = equippedPetMult,
		signBroken = false,
		resolved = false,
		speedNow = velocity.Magnitude,
		speedPrev = velocity.Magnitude,
		acc = 0,
		progressTimer = 0,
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
		PlayerState.event(player, { t = "state", state = "Ready", yaw = lane.yaw, pitch = lane.pitch, power = lane.power, phrase = pick(Config.Text.reset) })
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
