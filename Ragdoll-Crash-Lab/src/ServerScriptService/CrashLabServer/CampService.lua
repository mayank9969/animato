-- Server-authoritative shared camp milestones and daily challenges.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CrashLab = ReplicatedStorage:WaitForChild("CrashLab")
local Config = require(CrashLab:WaitForChild("Config"))
local DataService = require(script.Parent.DataService)
local LaneService = require(script.Parent.LaneService)
local PlayerState = require(script.Parent.PlayerState)
local CourseBuilder = require(script.Parent.CourseBuilder)
local Remotes = require(CrashLab:WaitForChild("Remotes")).server()

local CampService = {}
local function dayKey()
	return tostring(math.floor(os.time() / 86400))
end

local function todayChallenge()
	local list = Config.DailyChallenges or {}
	if #list == 0 then return nil end
	local index = (math.floor(os.time() / 86400) % #list) + 1
	return list[index]
end

local function resetDailyIfNeeded(profile)
	local data = profile and profile.data
	if not data then return nil end
	local today = dayKey()
	if type(data.daily) ~= "table" or data.daily.day ~= today then
		local challenge = todayChallenge()
		data.daily = { day = today, id = challenge and challenge.id or "", progress = 0, claimed = false }
		DataService.markDirty(profile)
	end
	return data.daily
end

function CampService.dailySnapshot(player)
	local profile = DataService.get(player)
	if not profile or not profile.ready then return nil end
	local daily = resetDailyIfNeeded(profile)
	local challenge = todayChallenge()
	if not daily or not challenge then return nil end
	return {
		id = challenge.id,
		title = challenge.title,
		progress = math.min(daily.progress or 0, challenge.target),
		target = challenge.target,
		reward = challenge.reward,
		complete = daily.claimed == true,
	}
end

function CampService.progress(player, activity, amount)
	local profile = DataService.get(player)
	local challenge = todayChallenge()
	if not profile or not profile.ready or not challenge or challenge.activity ~= activity then return false end
	local daily = resetDailyIfNeeded(profile)
	if daily.claimed then return false end
	daily.progress = math.clamp((daily.progress or 0) + math.max(1, math.floor(amount or 1)), 0, challenge.target)
	local completed = daily.progress >= challenge.target
	if completed then
		daily.claimed = true
		profile.data.coins = math.min(Config.Data.maxCoins, profile.data.coins + challenge.reward)
	end
	DataService.markDirty(profile)
	PlayerState.push(player)
	if completed then
		Remotes.ExpeditionEvent:FireClient(player, { t = "dailyCompleted", title = challenge.title, reward = challenge.reward })
	end
	return true
end

function CampService.recordSafeReturn(player, eggsReturned)
	local world = LaneService.sharedWorld()
	if not world then return end
	local count = math.max(0, math.floor(eggsReturned or 0))
	if count == 0 then return end
	world.communityEggs = (world.communityEggs or 0) + count
	CampService.progress(player, "return", 1)
	local perMilestone = (Config.CommunityGoal and Config.CommunityGoal.eggsPerMilestone) or 12
	local reward = (Config.CommunityGoal and Config.CommunityGoal.rewardCoins) or 35
	local achieved = math.floor(world.communityEggs / perMilestone)
	world.communityMilestone = world.communityMilestone or 0
	if achieved > world.communityMilestone then
		world.communityMilestone = achieved
		CourseBuilder.updateCampDecorations(world, achieved)
		for _, member in ipairs(Players:GetPlayers()) do
			local profile = DataService.get(member)
			if profile and profile.ready then
				profile.data.coins = math.min(Config.Data.maxCoins, profile.data.coins + reward)
				DataService.markDirty(profile)
				PlayerState.push(member)
				Remotes.ExpeditionEvent:FireClient(member, { t = "campMilestone", eggs = world.communityEggs, reward = reward })
			end
		end
	else
		for _, member in ipairs(Players:GetPlayers()) do PlayerState.push(member) end
	end
end

return CampService
