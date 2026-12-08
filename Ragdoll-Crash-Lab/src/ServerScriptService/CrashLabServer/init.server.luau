--!nonstrict
--[[
	RAGDOLL CRASH LAB — bootstrap (server)
	Explorer:  ServerScriptService > CrashLabServer   (LocalScript = false, RunContext = Legacy)

	Responsibilities
	  1. Build the environment (gravity, collision groups, lighting) and remove the
	     Studio template Baseplate so players spawn on their own lane's spawn pad.
	  2. Build ONE lane template, then clone it for each player (max 4 lanes).
	     Lane N sits at X = N * Config.Lane.Spacing and owns its own props, debris,
	     Buster and controller, so one player's run can never touch another's.
	  3. Own the wallet: data loading, runs, rewards and purchases are server-side.
	  4. Release and destroy a lane when its player leaves.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")

local Config = require(ReplicatedStorage.CrashLabShared.Config)

local Build = require(script.Build)
local Course = require(script.Course)
local Remotes = require(script.Remotes)
local RunController = require(script.RunController)
local Store = require(script.Store)

---------------------------------------------------------------------------
-- environment
---------------------------------------------------------------------------
workspace.Gravity = Config.Physics.Gravity
Lighting.Brightness = 2.2
Lighting.ClockTime = 14.5
Lighting.OutdoorAmbient = Color3.fromRGB(150, 158, 170)
Lighting.FogEnd = 1200
Lighting.FogStart = 500

Build.SetupCollisionGroups()

for _, name in ipairs({ "Baseplate", "SpawnLocation" }) do
	local existing = workspace:FindFirstChild(name)
	if existing then
		existing:Destroy()
	end
end

-- Cheap structural self-check: every scoring prop must carry its id and lane tag,
-- otherwise hits could never be validated. Warnings only; the game still runs.
local function auditLane(laneModel: Model, laneIndex: number)
	local missing, wrongLane = 0, 0
	for _, descendant in ipairs(laneModel:GetDescendants()) do
		if descendant:IsA("BasePart") and descendant:GetAttribute("PropKind") then
			if descendant:GetAttribute("PropId") == nil then
				missing += 1
			end
			if descendant:GetAttribute("LaneIndex") ~= laneIndex then
				wrongLane += 1
			end
		end
	end
	if missing > 0 or wrongLane > 0 then
		warn(string.format("[CrashLab] Lane %d audit: %d props without PropId, %d with wrong LaneIndex", laneIndex, missing, wrongLane))
	end
end

local remotes = Remotes.Setup()
local store = Store.new()

local yard = Instance.new("Model")
yard.Name = "CrashLabYard"
yard.Parent = workspace

---------------------------------------------------------------------------
-- lane template + cloning
---------------------------------------------------------------------------
local template = Course.Build(yard, 0, CFrame.new(0, 0, 0))
template.model.Name = "LaneTemplate"
for _, descendant in ipairs(template.model:GetDescendants()) do
	if descendant:IsA("BasePart") then
		descendant:SetAttribute("LaneIndex", 0)
	end
end
-- Keep the template out of the visible yard but parented (cloning needs a parent
-- only at clone time, so parking it in a folder is enough).
local templateHolder = Instance.new("Folder")
templateHolder.Name = "LaneTemplateHolder"
templateHolder.Parent = yard
template.model.Parent = templateHolder

local lanes = {} -- [Player] = lane record
local controllers = {} -- [Player] = RunController

local function laneIndexTaken(index: number): boolean
	for _, controller in pairs(controllers) do
		if controller.laneIndex == index then
			return true
		end
	end
	return false
end

local function claimLaneIndex(): number?
	for index = 1, Config.Lane.MaxPlayers do
		if not laneIndexTaken(index) then
			return index
		end
	end
	return nil
end

local function cloneLane(index: number)
	local model = template.model:Clone()
	model.Name = "Lane_" .. index
	model:SetAttribute("LaneIndex", index)
	for _, descendant in ipairs(model:GetDescendants()) do
		if descendant:IsA("BasePart") then
			descendant:SetAttribute("LaneIndex", index)
		elseif descendant:IsA("Model") then
			descendant:SetAttribute("LaneIndex", index)
		end
	end
	model:PivotTo(CFrame.new((index - 1) * Config.Lane.Spacing, 0, 0))
	model.Parent = yard
	auditLane(model, index)

	local launcher = model:FindFirstChild("Launcher")
	local barrel = launcher and launcher:FindFirstChild("Barrel")
	local origin = model:FindFirstChild("LaneOrigin")
	local bestBoard = model:FindFirstChild("PersonalBestBoard", true)
	if bestBoard then
		bestBoard:SetAttribute("BestBoard", true)
	end

	return {
		model = model,
		origin = origin,
		basin = model:FindFirstChild("Basin"),
		props = model:FindFirstChild("Props"),
		effects = model:FindFirstChild("Effects"),
		debris = model:FindFirstChild("Debris"),
		dummies = model:FindFirstChild("Dummies"),
		spawn = model:FindFirstChild("OperatorSpawn"),
		launcher = launcher and {
			model = launcher,
			barrel = barrel,
			spring = launcher:FindFirstChild("SpringAssembly"),
			tank = launcher:FindFirstChild("AirTank"),
			muzzle = barrel and barrel:FindFirstChild("MuzzleRing"),
			extras = {
				SpringTier2 = launcher:FindFirstChild("SpringTier2"),
				SpringTier3 = launcher:FindFirstChild("SpringTier3"),
				GreaseHopper = launcher:FindFirstChild("GreaseHopper"),
			},
		} or nil,
		bestBoard = bestBoard,
		laneIndex = index,
	}
end

---------------------------------------------------------------------------
-- players
---------------------------------------------------------------------------
local function sendNotice(player: Player, text: string)
	if player.Parent then
		remotes.Notice:FireClient(player, { text = text })
	end
end

local function releasePlayer(player: Player)
	local controller = controllers[player]
	controllers[player] = nil
	if controller then
		pcall(function()
			controller:Release()
		end)
	end
	local lane = lanes[player]
	lanes[player] = nil
	if lane and lane.model then
		lane.model:Destroy()
	end
	pcall(function()
		store:Release(player)
	end)
end

local function setupPlayer(player: Player)
	local state = store:Load(player)
	state.loaded = true

	local index = claimLaneIndex()
	if not index then
		sendNotice(player, Config.Messages.YardFull)
		return
	end

	local lane = cloneLane(index)
	lanes[player] = lane

	local controller = RunController.new({
		laneIndex = index,
		course = lane,
		remotes = remotes,
		store = store,
		onReleased = function()
			lanes[player] = nil
		end,
	})
	controller:Assign(player, state)
	controller:Start()
	controllers[player] = controller

	player:SetAttribute("CrashLabLane", index)

	-- Put the operator avatar at the controls, and back there after every respawn.
	local function placeCharacter(character: Model)
		local root = character:FindFirstChild("HumanoidRootPart")
		local pad = lane.spawn
		if root and pad then
			task.wait(0.15)
			if character.Parent and root.Parent then
				root.CFrame = pad.CFrame * CFrame.new(0, 3.2, 0)
			end
		end
	end
	player.CharacterAdded:Connect(function(character)
		placeCharacter(character)
	end)
	if player.Character then
		task.spawn(placeCharacter, player.Character)
	end
	if state.temporary then
		sendNotice(player, Config.Messages.TemporarySave)
		warn("[CrashLab] " .. player.Name .. " is in a TEMPORARY session; saving disabled to protect existing data.")
	end
end

Players.PlayerAdded:Connect(function(player)
	task.spawn(function()
		local ok, err = pcall(setupPlayer, player)
		if not ok then
			warn("[CrashLab] Setup failed for " .. player.Name .. ": " .. tostring(err))
			sendNotice(player, "YARD MALFUNCTION — PLEASE REJOIN.")
			releasePlayer(player)
		end
	end)
end)

Players.PlayerRemoving:Connect(function(player)
	releasePlayer(player)
end)

for _, player in ipairs(Players:GetPlayers()) do
	task.spawn(function()
		local ok, err = pcall(setupPlayer, player)
		if not ok then
			warn("[CrashLab] Setup failed for " .. player.Name .. ": " .. tostring(err))
		end
	end)
end

game:BindToClose(function()
	for player, controller in pairs(controllers) do
		local state = controller.state
		if state and state.dirty and not state.temporary then
			pcall(function()
				store:Save(player, state, true)
			end)
		end
	end
	task.wait(1)
end)

-- Autosave dirty sessions once in a while (one write per player, retried inside Store).
task.spawn(function()
	while true do
		task.wait(Config.Data.AutosaveInterval)
		for player, controller in pairs(controllers) do
			local state = controller.state
			if state and state.dirty and not state.temporary then
				local ok, reason = store:Save(player, state)
				if not ok and reason then
					sendNotice(player, "SAVE PENDING — " .. string.upper(reason))
				end
			end
		end
	end
end)

-- Client asks for a fresh snapshot (e.g. after rejoining the UI).
remotes.RequestState.OnServerEvent:Connect(function(player)
	local controller = controllers[player]
	if controller then
		controller:PushState()
	end
end)

remotes.SetAim.OnServerEvent:Connect(function(player, yaw, pitch)
	local controller = controllers[player]
	if controller then
		controller:SetAim(player, yaw, pitch)
	end
end)

remotes.RequestLaunch.OnServerEvent:Connect(function(player)
	local controller = controllers[player]
	if controller then
		controller:RequestLaunch(player)
	end
end)

remotes.RequestReset.OnServerEvent:Connect(function(player)
	local controller = controllers[player]
	if controller then
		controller:RequestReset(player)
	end
end)

remotes.RequestBuy.OnServerEvent:Connect(function(player, key)
	local controller = controllers[player]
	if controller then
		controller:RequestBuy(player, key)
	end
end)
