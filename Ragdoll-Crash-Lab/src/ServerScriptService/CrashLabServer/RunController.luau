--!nonstrict
--[[
	RAGDOLL CRASH LAB — RunController.luau (server)
	AUTHORITATIVE game logic for ONE player's lane.

	Run lifecycle:  ready -> launched -> settling -> result -> ready

	* The server owns launch velocity, hit validation, distance measurement, settle
	  detection and the payout. The client only receives events to visualise.
	* Every run gets a unique runId and a `finished` flag: a run can pay out exactly
	  once, so stale timers, duplicate settle callbacks and double resets are inert.
	* Only props whose LaneIndex attribute equals this lane can score for this player.
	* Distance = maximum forward horizontal progress of the body centre, measured in
	  lane-local space from the lane's launch origin (never path length).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.CrashLabShared.Config)
local Scoring = require(ReplicatedStorage.CrashLabShared.Scoring)
local Tuning = require(ReplicatedStorage.CrashLabShared.Tuning)
local DataState = require(ReplicatedStorage.CrashLabShared.DataState)

local Buster = require(script.Parent.Buster)

local RunController = {}
RunController.__index = RunController

local DEBRIS_TTL = 7

---------------------------------------------------------------------------
-- helpers
---------------------------------------------------------------------------
local function laneLocal(course: any, worldPosition: Vector3): Vector3
	return course.origin.CFrame:PointToObjectSpace(worldPosition)
end

local function radians(degrees: number): number
	return degrees * math.pi / 180
end

---------------------------------------------------------------------------
-- construction
---------------------------------------------------------------------------
function RunController.new(options)
	local self = setmetatable({}, RunController)
	self.laneIndex = options.laneIndex
	self.course = options.course
	self.remotes = options.remotes
	self.store = options.store
	self.onReleased = options.onReleased

	self.player = nil
	self.state = nil
	self.aim = { yaw = Config.Launcher.DefaultYaw, pitch = Config.Launcher.DefaultPitch }
	self.status = "ready"
	self.run = nil
	self.dummy = nil
	self.debris = {}
	self.smashed = {}
	self.connections = {}
	self.released = false
	self.lastResetClock = 0
	self.lastResetRunId = nil
	self.fireCooldownUntil = 0
	self.lastPose = nil

	self:_cacheProps()
	self:_createCameraMarker()
	self:_buildCradleBuster()
	return self
end

function RunController:_track(connection)
	table.insert(self.connections, connection)
end

function RunController:_clearConnections()
	for _, connection in ipairs(self.connections) do
		pcall(function()
			connection:Disconnect()
		end)
	end
	self.connections = {}
end

-- Small invisible marker on the lane that mirrors Buster's body centre. The client
-- follows this (a replicated attribute + CFrame) instead of trusting its own copy of
-- the ragdoll, which keeps the camera smooth and authoritative.
function RunController:_createCameraMarker()
	local marker = Instance.new("Part")
	marker.Name = "BusterMarker"
	marker.Size = Vector3.new(1, 1, 1)
	marker.Transparency = 1
	marker.Anchored = true
	marker.CanCollide = false
	marker.CanQuery = false
	marker.CanTouch = false
	marker.CastShadow = false
	marker:SetAttribute("LaneIndex", self.laneIndex)
	marker:SetAttribute("RunState", "ready")
	marker:SetAttribute("Distance", 0)
	marker.CFrame = self.course.origin.CFrame
	marker.Parent = self.course.model
	self.cameraMarker = marker
end

-- Remember every scoring prop's home pose and every pad's world position.
function RunController:_cacheProps()
	self.propList = {}
	self.propHomes = {}
	for _, descendant in ipairs(self.course.model:GetDescendants()) do
		if descendant:IsA("BasePart") and descendant:GetAttribute("PropKind") then
			table.insert(self.propList, descendant)
			self.propHomes[descendant] = {
				cframe = descendant.CFrame,
				parent = descendant.Parent,
				kind = descendant:GetAttribute("PropKind"),
			}
		end
	end
	self.pads = {}
	for _, pad in ipairs(Config.Layout.Pads) do
		local localPoint = Vector3.new(0, 0, pad.z)
		local world = self.course.origin.CFrame:PointToWorldSpace(localPoint)
		self.pads[pad.name] = { position = world, radius = pad.radius }
	end
end

-- Where a loaded Buster sits: torso centre exactly at the muzzle + clearance, head
-- pointing down the barrel line, and pulled 1.6 studs back along the body axis so the
-- whole body is behind the muzzle, never inside the barrel.
function RunController:_cradleCFrame(): CFrame
	return self:_launchPose(1.6)
end

-- Lane-local spawn pose for a launch. `pullBack` moves the body centre back along its
-- own axis (towards the operator).
function RunController:_launchPose(pullBack: number): CFrame
	local origin = self.course.origin.CFrame
	local muzzle = Tuning.MuzzleOffset(self.aim.pitch)
	return origin
		* CFrame.Angles(0, radians(self.aim.yaw), 0)
		* CFrame.new(muzzle.x, muzzle.y, muzzle.z)
		* CFrame.Angles(radians(90 - self.aim.pitch), 0, 0)
		* CFrame.new(0, 0, -pullBack)
end

function RunController:_buildCradleBuster()
	if self.dummy then
		Buster.Destroy(self.dummy)
		self.dummy = nil
	end
	if not self.course or not self.course.dummies then
		return
	end
	local rubberTier = if self.state then DataState.UpgradeTier(self.state, "rubber") else 0
	local hat = if self.state then self.state.goldenHardhat == true else false
	self.dummy = Buster.Build(self.course.dummies, self:_cradleCFrame(), self.laneIndex, rubberTier, hat)
end

function RunController:Assign(player: Player, state: any)
	self.player = player
	self.state = state
	self.laneAssignTime = os.clock()
	self:_refreshVisuals()
	self:_buildCradleBuster()
	self:PushState()
	self:Notice(Config.Messages.Loaded)
end

function RunController:Release()
	if self.released then
		return
	end
	self.released = true
	self:_clearConnections()
	if self.run and not self.run.finished then
		self.run.finished = true
		self.run.reason = "left"
	end
	self.run = nil
	if self.dummy then
		Buster.Destroy(self.dummy)
		self.dummy = nil
	end
	self:_clearDebris()
	if self.cameraMarker then
		self.cameraMarker:Destroy()
		self.cameraMarker = nil
	end
	self.player = nil
	self.state = nil
end

---------------------------------------------------------------------------
-- client -> server entry points (all ownership-checked)
---------------------------------------------------------------------------
function RunController:Notice(text: string)
	if self.player and not self.released then
		self.remotes.Notice:FireClient(self.player, { text = text })
	end
end

function RunController:PushState()
	if not self.player or not self.state or self.released then
		return
	end
	local payload = DataState.Public(self.state)
	payload.laneIndex = self.laneIndex
	payload.laneNumber = self.laneIndex
	payload.status = self.status
	payload.aim = { yaw = self.aim.yaw, pitch = self.aim.pitch }
	payload.launchSpeed = Tuning.LaunchSpeed(DataState.UpgradeTier(self.state, "spring"))
	payload.upgradeCaps = {
		spring = Config.Upgrades.spring.MaxTier,
		rubber = Config.Upgrades.rubber.MaxTier,
		bearing = Config.Upgrades.bearing.MaxTier,
	}
	self.remotes.StateEvent:FireClient(self.player, payload)
	return payload
end

function RunController:SetAim(player: Player, yaw: any, pitch: any)
	if player ~= self.player or self.released then
		return
	end
	if self.status ~= "ready" then
		return
	end
	local clean = Tuning.SanitizeAim(yaw, pitch)
	if not clean then
		return -- malformed aim: silently ignored, server keeps its last legal aim
	end
	self.aim.yaw = clean.yaw
	self.aim.pitch = clean.pitch
	if self.dummy then
		Buster.Pose(self.dummy, self:_cradleCFrame())
		end
end

function RunController:RequestLaunch(player: Player)
	if player ~= self.player or self.released or not self.state then
		return
	end
	if self.status ~= "ready" then
		return
	end
	local now = os.clock()
	if now < self.fireCooldownUntil then
		return
	end
	self.fireCooldownUntil = now + Config.Launcher.FireCooldown

	if not self.dummy or not self.dummy.model.Parent then
		self:_buildCradleBuster()
	end

	local springTier = DataState.UpgradeTier(self.state, "spring")
	local launch = Tuning.LaunchState(self.aim.yaw, self.aim.pitch, springTier)
	local origin = self.course.origin.CFrame

	-- Torso centre spawns at the muzzle + clearance (7.5 studs past the muzzle ring),
	-- pulled back 1.6 studs along the body axis: every body part starts outside the
	-- barrel, well before any velocity is applied.
	self.dummy.model:PivotTo(self:_launchPose(1.6))
	Buster.ApplySurfaceTuning(
		self.dummy,
		Tuning.SlideFriction(DataState.UpgradeTier(self.state, "bearing")),
		Tuning.Elasticity(DataState.UpgradeTier(self.state, "rubber"))
	)

	local velocityWorld = origin:VectorToWorldSpace(Vector3.new(launch.velocity.x, launch.velocity.y, launch.velocity.z))
	Buster.Launch(self.dummy, velocityWorld, Config.Physics.LaunchSpin)

	local runId = string.format("%d-%d-%d", self.laneIndex, os.time(), math.floor(os.clock() * 1000) % 1000000)
	self.status = "launched"
	if self.cameraMarker and self.cameraMarker.Parent then
		self.cameraMarker:SetAttribute("RunState", "flying")
		self.cameraMarker:SetAttribute("Distance", 0)
	end
	self.run = {
		id = runId,
		startClock = os.clock(),
		origin = origin,
		maxDistance = 0,
		crates = {},
		crateCount = 0,
		pins = {},
		pinCount = 0,
		signTouched = false,
		signBroken = false,
		landing = nil,
		stillTime = 0,
		finished = false,
		reason = nil,
		impactCooldown = 0,
	}

	self.remotes.RunEvent:FireClient(self.player, {
		kind = "Launched",
		runId = runId,
		laneIndex = self.laneIndex,
		speed = launch.speed,
		yaw = self.aim.yaw,
		pitch = self.aim.pitch,
		maxSeconds = Config.Run.MaxRunSeconds,
	})
	self:PushState()
end

function RunController:RequestBuy(player: Player, key: any)
	if player ~= self.player or not self.state or self.released then
		return
	end
	if type(key) ~= "string" then
		return
	end
	local result = DataState.TryPurchase(self.state, key)
	if not result.ok then
		local messages = {
			["max tier"] = Config.Messages.MaxTier,
			["not enough coins"] = Config.Messages.NoCoins,
		}
		self:Notice(messages[result.reason] or "PURCHASE REFUSED.")
		self:PushState()
		return
	end
	self:_refreshVisuals()
	if self.status == "ready" then
		-- Only reload the cradle dummy; a live ragdoll is never replaced mid-flight.
		self:_buildCradleBuster()
	end
	self:PushState()
	if self.store then
		local state = self.state
		task.spawn(function()
			local ok, reason = self.store:Save(player, state)
			if not ok and reason and player.Parent then
				self.remotes.Notice:FireClient(player, { text = "SAVE PENDING — " .. string.upper(reason) })
			end
		end)
	end
end

function RunController:RequestReset(player: Player)
	if player ~= self.player or self.released then
		return
	end
	self:ResetLane("manual")
end

---------------------------------------------------------------------------
-- run lifecycle
---------------------------------------------------------------------------
local function near(a: Vector3, b: Vector3, threshold: number): boolean
	return (a - b).Magnitude <= threshold
end

function RunController:_validateHits()
	local run = self.run
	local dummy = self.dummy
	if not run or run.finished or not dummy or not dummy.model.Parent then
		return
	end
	local bodyParts = {}
	for _, child in ipairs(dummy.model:GetChildren()) do
		if child:IsA("BasePart") and child:GetAttribute("Decor") ~= true then
			table.insert(bodyParts, child)
		end
	end

	for _, prop in ipairs(self.propList) do
		if prop.Parent and prop:GetAttribute("LaneIndex") == self.laneIndex and prop:GetAttribute("Busted") ~= true then
			local kind = prop:GetAttribute("PropKind")
			local propId = prop:GetAttribute("PropId")
			local threshold = (prop.Size.Magnitude / 2) + 2.6
			local touched = false
			for _, bodyPart in ipairs(bodyParts) do
				if near(bodyPart.Position, prop.Position, threshold + bodyPart.Size.Magnitude / 2) then
					touched = true
					break
				end
			end
			if touched then
				if kind == "crate" and not run.crates[propId] then
					run.crates[propId] = true
					run.crateCount += 1
					self:_smashCrate(prop)
					self:_impact(kind, propId, Config.Scoring.CratePoints, prop.Position)
				elseif kind == "pin" and not run.pins[propId] then
					run.pins[propId] = true
					run.pinCount += 1
					self:_knockPin(prop)
					self:_impact(kind, propId, Config.Scoring.PinPoints, prop.Position)
				elseif kind == "sign" and not run.signBroken then
					run.signTouched = true
					if Buster.MaxSpeed(dummy) >= Config.Physics.SignBreakSpeed then
						self:_breakSign(prop)
					end
				end
			end
		end
	end
end

function RunController:_impact(kind: string, id: string, points: number, position: Vector3)
	if not self.player or self.released then
		return
	end
	self.remotes.RunEvent:FireClient(self.player, {
		kind = "Impact",
		runId = self.run and self.run.id,
		propKind = kind,
		propId = id,
		points = points,
		position = position,
	})
end

-- One authoritative simulation step (called from Heartbeat).
function RunController:_step(dt: number)
	local run = self.run
	if not run or run.finished then
		return
	end
	local dummy = self.dummy
	if not dummy or not dummy.model.Parent then
		self:_finishRun("dummy missing")
		return
	end

	-- 1. Distance: maximum forward horizontal progress, lane-local.
	local centre = Buster.Centre(dummy)
	local localCentre = laneLocal(self.course, centre)
	if localCentre.Z > run.maxDistance then
		run.maxDistance = localCentre.Z
	end

	-- 2. Hits (server-validated, once per prop id).
	self:_validateHits()

	-- Camera / progress mirror for the client.
	if self.cameraMarker and self.cameraMarker.Parent then
		self.cameraMarker.CFrame = CFrame.new(centre)
		self.cameraMarker:SetAttribute("Distance", math.floor(run.maxDistance))
		self.cameraMarker:SetAttribute("RunState", "flying")
	end

	-- 3. Grounded and still?
	local speed = Buster.MaxSpeed(dummy)
	local grounded = false
	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.FilterDescendantsInstances = { dummy.model, self.course.effects }
	for _, child in ipairs(dummy.model:GetChildren()) do
		if child:IsA("BasePart") and child.CanCollide then
			local hit = workspace:Raycast(child.Position, Vector3.new(0, -3.6, 0), rayParams)
			if hit then
				grounded = true
				break
			end
		end
	end
	local elapsed = os.clock() - run.startClock
	local settledCandidate = grounded and speed < Config.Run.SettleSpeed and elapsed > Config.Run.MinRunSeconds
	if settledCandidate then
		run.stillTime += dt
	else
		run.stillTime = 0
	end

	-- 4. Out of bounds.
	if centre.Y < Config.Run.OutOfBoundsY then
		self:_finishRun("out of bounds")
		return
	end

	-- 5. Finish: short settled interval, or the bounded timeout. Slow flight does
	--    not finish the run because it is neither grounded nor within MinRunSeconds.
	if run.stillTime >= Config.Run.SettleSeconds then
		self:_finishRun("settled")
		return
	end
	if elapsed >= Config.Run.MaxRunSeconds then
		self:_finishRun("timeout")
	end
end

function RunController:_finishRun(reason: string)
	local run = self.run
	if not run or run.finished then
		return
	end
	run.finished = true
	run.reason = reason
	if self.dummy and self.dummy.model.Parent then
		Buster.Freeze(self.dummy)
	end
	self:_resolveRun()
end

-- Pays the run exactly once, then shows the result until reset/auto-reset.
function RunController:_resolveRun()
	local run = self.run
	if not run or run.rewardsGranted then
		return
	end
	run.rewardsGranted = true

	if self.dummy and self.dummy.model.Parent then
		local localCentre = laneLocal(self.course, Buster.Centre(self.dummy))
		local bonus, padName = Scoring.LandingBonusAt(localCentre.X, localCentre.Z)
		if bonus > 0 then
			run.landing = padName
		end
	end

	local rawStats = {
		distance = run.maxDistance,
		crates = run.crateCount,
		pins = run.pinCount,
		sign = run.signBroken,
		landing = run.landing,
	}
	local valid, stats = Scoring.ValidateRunStats(rawStats)
	if not valid then
		warn("[CrashLab] Rejected invalid run stats (" .. tostring(stats) .. "); scoring zero.")
		stats = { distance = 0, crates = 0, pins = 0, sign = false, landing = nil }
	end

	local breakdown = Scoring.Breakdown(stats)
	local payload = {
		kind = "Result",
		runId = run.id,
		breakdown = breakdown,
		stats = stats,
		reason = run.reason,
		newBest = { distance = false, props = false, score = false },
		hardhatGranted = false,
		coinsTotal = 0,
	}

	if self.player and self.state then
		local state = self.state
		DataState.AddCoins(state, breakdown.coins)
		payload.newBest = DataState.ApplyBest(state, stats.distance, stats.crates + stats.pins, breakdown.total)
		if stats.sign and not state.signBrokenEver then
			state.signBrokenEver = true
			state.dirty = true
			if DataState.GrantHardhat(state) then
				payload.hardhatGranted = true
			end
		end
		payload.coinsTotal = state.coins

		if self.store then
			local player = self.player
			task.spawn(function()
				local ok, reason = self.store:Save(player, state)
				if not ok and reason and player.Parent then
					self.remotes.Notice:FireClient(player, { text = "SAVE PENDING — " .. string.upper(reason) })
				end
			end)
		end
	else
		-- Player left mid-run: the lane is being released, nothing to pay.
		return
	end

	self.status = "result"
	if self.cameraMarker and self.cameraMarker.Parent then
		self.cameraMarker:SetAttribute("RunState", "result")
	end
	self.remotes.RunEvent:FireClient(self.player, payload)
	self:PushState()
	if payload.hardhatGranted then
		self:Notice(Config.Messages.Hardhat)
	elseif stats.sign then
		self:Notice(Config.Messages.SignBroken)
	end

	-- Bounded result screen: physics is frozen, then the lane resets itself.
	local expectedRunId = run.id
	task.delay(Config.Run.ResultCameraHold, function()
		if self.released then
			return
		end
		if self.run and self.run.id == expectedRunId and self.status == "result" then
			self:ResetLane("auto")
		end
	end)
end

function RunController:ResetLane(reason: string)
	if self.released then
		return
	end
	local oldRunId = if self.run then self.run.id else nil
	local now = os.clock()
	if oldRunId ~= nil and oldRunId == self.lastResetRunId and (now - self.lastResetClock) < 0.25 then
		return -- duplicate reset request from the same run
	end
	self.lastResetClock = now
	self.lastResetRunId = oldRunId

	-- Resolve a run that is still live (e.g. reset pressed mid-flight) exactly once.
	if self.run and not self.run.finished then
		self.run.finished = true
		self.run.reason = "reset"
		self:_resolveRun()
	end

	self.run = nil
	self.status = "ready"
	if self.cameraMarker and self.cameraMarker.Parent then
		self.cameraMarker:SetAttribute("RunState", "ready")
		self.cameraMarker:SetAttribute("Distance", 0)
		self.cameraMarker.CFrame = self.course.origin.CFrame
	end
	self:_restoreProps()
	self:_clearDebris()
	if self.dummy then
		Buster.Destroy(self.dummy)
		self.dummy = nil
	end
	self:_buildCradleBuster()

	if self.player then
		self.remotes.RunEvent:FireClient(self.player, { kind = "Reset", laneIndex = self.laneIndex, reason = reason })
		self:PushState()
	end
end

---------------------------------------------------------------------------
-- props: smash, knock, break, restore
---------------------------------------------------------------------------
function RunController:_addDebris(part: BasePart)
	self.debris[part] = true
	local count = 0
	for _ in pairs(self.debris) do
		count += 1
	end
	if count > Config.Lane.MaxDebrisPerLane then
		for candidate in pairs(self.debris) do
			if candidate ~= part then
				self.debris[candidate] = nil
				if candidate.Parent then
					candidate:Destroy()
				end
				break
			end
		end
	end
	task.delay(DEBRIS_TTL, function()
		self.debris[part] = nil
		-- Only destroy a part that is STILL debris: a lane reset may already have
		-- restored it to the course, and destroying it then would permanently remove
		-- a scoring prop.
		if part.Parent and part:GetAttribute("Busted") == true then
			part:Destroy()
		end
	end)
end

function RunController:_smashCrate(prop: BasePart)
	local home = self.propHomes[prop]
	self.smashed[prop] = home
	prop.Parent = self.course.debris
	prop.Anchored = false
	prop.CanCollide = true
	prop.CanQuery = false
	prop:SetAttribute("Busted", true)
	prop.AssemblyLinearVelocity = Vector3.new((math.random() - 0.5) * 54, math.random() * 30 + 12, (math.random() - 0.5) * 54)
	prop.AssemblyAngularVelocity = Vector3.new(math.random() * 14, math.random() * 14, math.random() * 14)
	self:_addDebris(prop)
	self:_spawnStars(prop.Position, "Yellow", 6)
end

function RunController:_knockPin(prop: BasePart)
	local home = self.propHomes[prop]
	self.smashed[prop] = home
	prop.Anchored = false
	prop.CanCollide = true
	prop.AssemblyLinearVelocity = Vector3.new((math.random() - 0.5) * 26, math.random() * 18 + 6, math.random() * 44 + 14)
	prop.AssemblyAngularVelocity = Vector3.new(math.random() * 16, math.random() * 10, math.random() * 16)
	self:_spawnStars(prop.Position + Vector3.new(0, 5, 0), "White", 6)
end

function RunController:_breakSign(prop: BasePart)
	local run = self.run
	if not run then
		return
	end
	run.signBroken = true
	local signFolder = self.course.basin:FindFirstChild("FinalSign")
	local anchorPos = prop.Position
	local face = nil
	if signFolder then
		for _, child in ipairs(signFolder:GetChildren()) do
			if child:IsA("BasePart") then
				if child:GetAttribute("PropKind") == "sign" then
					self.smashed[child] = { cframe = self.propHomes[child].cframe, parent = signFolder, kind = "sign" }
					child.Parent = self.course.debris
					child.Anchored = false
					child.CanQuery = false
					child.CanCollide = true
					child:SetAttribute("Busted", true)
					local push = child.Position - anchorPos
					if push.Magnitude < 1 then
						push = Vector3.new((math.random() - 0.5), 0.4, 1)
					end
					child.AssemblyLinearVelocity = push.Unit * (26 + math.random() * 22) + Vector3.new(0, 18 + math.random() * 12, 0)
					child.AssemblyAngularVelocity = Vector3.new(math.random() * 18, math.random() * 14, math.random() * 18)
					self:_addDebris(child)
				elseif child:GetAttribute("SignFace") then
					face = child
				end
			end
		end
	end
	if face then
		self.smashed[face] = { cframe = face.CFrame, parent = signFolder, kind = "face" }
		face.Anchored = false
		face.CanQuery = false
		face.Transparency = 1
		-- A SurfaceGui renders even when its part is fully transparent, so disable it
		-- explicitly or the unbroken text would float in mid-air.
		local surface = face:FindFirstChildOfClass("SurfaceGui")
		if surface then
			surface.Enabled = false
		end
	end
	self:_spawnStars(anchorPos, "Gold", 10)
	self:_impact("sign", "sign", Config.Scoring.SignPoints, anchorPos)
end

function RunController:_restoreProps()
	for prop, home in pairs(self.smashed) do
		-- Restoring means the part is a live prop again, so drop the debris handle
		-- first: any pending debris timer or later cleanup must not delete it.
		self.debris[prop] = nil
		if prop.Parent and home then
			prop.Anchored = true
			prop.CanCollide = true
			prop.CanQuery = true
			prop:SetAttribute("Busted", false)
			if home.kind == "face" then
				prop.Transparency = 0
				local surface = prop:FindFirstChildOfClass("SurfaceGui")
				if surface then
					surface.Enabled = true
				end
			else
				prop.Parent = home.parent or self.course.props
				prop.CFrame = home.cframe
				prop.AssemblyLinearVelocity = Vector3.zero
				prop.AssemblyAngularVelocity = Vector3.zero
			end
		end
	end
	self.smashed = {}
	-- Anything that drifted without scoring (knocked pins, sign planks that fell).
	for prop, home in pairs(self.propHomes) do
		if prop.Parent then
			local distance = (prop.Position - home.cframe.Position).Magnitude
			if distance > 0.5 or prop.Anchored == false then
				prop.Anchored = true
				prop.CFrame = home.cframe
				prop.AssemblyLinearVelocity = Vector3.zero
				prop.AssemblyAngularVelocity = Vector3.zero
				prop.CanCollide = true
				prop.CanQuery = true
			end
			if prop.Parent ~= home.parent and home.parent then
				prop.Parent = home.parent
			end
		end
	end
end

function RunController:_clearDebris()
	for part in pairs(self.debris) do
		-- Never touch a restored prop: only delete what is still marked as debris.
		if part.Parent and part:GetAttribute("Busted") == true then
			part:Destroy()
		end
	end
	self.debris = {}
	for _, child in ipairs(self.course.debris:GetChildren()) do
		child:Destroy()
	end
	for _, child in ipairs(self.course.effects:GetChildren()) do
		child:Destroy()
	end
end

---------------------------------------------------------------------------
-- presentation (bounded effects, no asset IDs)
---------------------------------------------------------------------------
function RunController:_spawnStars(position: Vector3, colorName: string, count: number)
	local folder = self.course.effects
	while #folder:GetChildren() > 30 do
		local oldest = folder:GetChildren()[1]
		if oldest then
			oldest:Destroy()
		else
			break
		end
	end
	local rgb = Config.rgb(colorName)
	local color = Color3.fromRGB(rgb[1], rgb[2], rgb[3])
	for i = 1, count do
		local star = Instance.new("Part")
		star.Name = "ComicStar"
		star.Shape = Enum.PartType.Ball
		star.Size = Vector3.new(1.1, 1.1, 1.1)
		star.Color = color
		star.Material = Enum.Material.Neon
		star.Anchored = true
		star.CanCollide = false
		star.CanQuery = false
		star.CastShadow = false
		star.Position = position
		star.Parent = folder
		local angle = (i / count) * math.pi * 2
		local offset = Vector3.new(math.cos(angle) * 4, 1.5 + math.random() * 2, math.sin(angle) * 4)
		task.spawn(function()
			local t = 0
			while t < 0.3 and star.Parent do
				star.Position = position + offset * (t / 0.3) + Vector3.new(0, math.sin(t * 20) * 0.5, 0)
				t += 0.03
				task.wait(0.03)
			end
			local fade = 0
			while fade < 0.5 and star.Parent do
				star.Transparency = fade / 0.5
				fade += 0.05
				task.wait(0.05)
			end
			if star.Parent then
				star:Destroy()
			end
		end)
	end
end

function RunController:_refreshVisuals()
	if not self.state or not self.course then
		return
	end
	local launcher = self.course.launcher
	local springTier = DataState.UpgradeTier(self.state, "spring")
	local bearingTier = DataState.UpgradeTier(self.state, "bearing")
	local rubberTier = DataState.UpgradeTier(self.state, "rubber")
	if launcher and launcher.extras then
		launcher.extras.SpringTier2.Transparency = if springTier >= 2 then 0 else 1
		launcher.extras.SpringTier3.Transparency = if springTier >= 3 then 0 else 1
		launcher.extras.GreaseHopper.Transparency = if bearingTier >= 1 then 0 else 1
		if springTier >= 1 then
			launcher.spring.Material = Enum.Material.Neon
			local rgb = Config.rgb("Orange")
			launcher.spring.Color = Color3.fromRGB(rgb[1], rgb[2], rgb[3])
		end
		if rubberTier > 0 and launcher.tank then
			local bandColors = { "Orange", "Yellow", "Green" }
			local band = bandColors[math.clamp(rubberTier, 1, 3)]
			local rgb = Config.rgb(band)
			launcher.tank.Color = Color3.fromRGB(rgb[1], rgb[2], rgb[3])
		end
	end
	local board = self.course.bestBoard
	if board then
		local surface = board:FindFirstChildOfClass("SurfaceGui")
		local label = surface and surface:FindFirstChild("Label")
		if label then
			label.Text = string.format(
				"PERSONAL BESTS\nDISTANCE: %d STUDS\nPROPS: %d\nSCORE: %d",
				self.state.best.distance,
				self.state.best.props,
				self.state.best.score
			)
		end
	end
end

function RunController:Start()
	self:_track(RunService.Heartbeat:Connect(function(dt)
		if self.released then
			return
		end
		if self.run and not self.run.finished then
			pcall(function()
				self:_step(dt)
			end)
		end
	end))
end

return RunController
