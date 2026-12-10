--!nocheck
-- DataService.lua (ModuleScript)
-- Saves coins, upgrades, personal bests and the Golden Hardhat in a DataStore.
-- SAFETY RULES:
--   * If loading fails after all retries the profile becomes "session only": it can be played with,
--     the client is told clearly, and it is NEVER written to the DataStore (saved progress cannot be overwritten).
--   * Only a successfully loaded (or confirmed-new) profile is ever saved.

local DataStoreService = game:GetService("DataStoreService")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("CrashLab"):WaitForChild("Config"))

local DataService = {}

local profiles = {}
local store = nil
local statusChanged = nil
local studioSession = false

local function setStatus(profile, status)
	if profile.status == status then return end
	profile.status = status
	if statusChanged then
		-- Status reporting must never interrupt persistence work.
		pcall(statusChanged, profile)
	end
end

function DataService.setStatusChanged(callback)
	statusChanged = type(callback) == "function" and callback or nil
end
pcall(function()
	studioSession = RunService:IsStudio()
end)
-- Studio playtests are always disposable. Do not even open the production DataStore here; live
-- saves are tested only in a separately configured published/test experience.
if not studioSession then
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(Config.Data.storeName)
	end)
	if ok then
		store = result
	else
		warn("[CrashLab] DataStore unavailable: " .. tostring(result))
	end
end

local function defaultData()
	return {
		version = 2,
		coins = 0,
		settings = {
			music = true,
			soundEffects = true,
			cameraShake = true,
			reducedMotion = false,
			showPets = true,
			showGuidance = true,
		},
		powerLevel = 0,
		rebirths = 0,
		petTier = 0,
		petInventory = {},
		equippedPetUid = nil,
		bankedEggs = {},
		lastTrip = nil,
		incubating = nil,
		hatchedCreatures = {},
		trainSpeed = 0,
		discoveredNests = {},
		daily = {},
		legacyTiers = { spring = 0, rubber = 0, bearings = 0 },
		tiers = { power = 0, speed = 0, luck = 0, carry = 0, hatch = 0, spring = 0, rubber = 0, bearings = 0 },
		best = { distance = 0, props = 0, score = 0 },
		hat = false,
		runs = 0,
	}
end

local function num(v, lo, hi, fallback)
	if type(v) ~= "number" or v ~= v then
		return fallback
	end
	return math.clamp(v, lo, hi)
end

-- Never trust stored data blindly: rebuild a clean table from known fields only.
local function sanitize(raw)
	local d = defaultData()
	if type(raw) ~= "table" then
		return d
	end
	d.coins = math.floor(num(raw.coins, 0, Config.Data.maxCoins, 0))
	if type(raw.settings) == "table" then
		for key, default in pairs(d.settings) do
			if type(raw.settings[key]) == "boolean" then d.settings[key] = raw.settings[key] else d.settings[key] = default end
		end
	end
	d.powerLevel = math.floor(num(raw.powerLevel, 0, Config.Progression.maxPower, 0))
	d.rebirths = math.floor(num(raw.rebirths, 0, Config.Progression.maxRebirths, 0))
	d.petTier = math.floor(num(raw.petTier, 0, #Config.Progression.petCosts, 0))
	local validEquipped = false
	if type(raw.petInventory) == "table" and Config.PetDispenser then
		local maxInv = Config.PetDispenser.maxInventory or 24
		for _, entry in ipairs(raw.petInventory) do
			if #d.petInventory >= maxInv then
				break
			end
			if type(entry) == "table" and type(entry.uid) == "string" and type(entry.id) == "string" and Config.PetDispenser.pets[entry.id] then
				table.insert(d.petInventory, { uid = entry.uid, id = entry.id })
				if raw.equippedPetUid == entry.uid then
					validEquipped = true
				end
			end
		end
	end
	d.equippedPetUid = validEquipped and raw.equippedPetUid or nil
	local oldTiers = type(raw.tiers) == "table" and raw.tiers or {}
	for _, id in ipairs({ "spring", "rubber", "bearings" }) do
		d.legacyTiers[id] = math.floor(num(oldTiers[id], 0, 10, 0))
	end
	-- Deliberate v1 -> v2 migration. Spring investment becomes Cannon Power. Legacy bounce and
	-- friction investments are retained in legacyTiers for record integrity and together grant a
	-- conservative Luck level; no ownership or wallet balance is discarded.
	local newTiers = { "power", "speed", "luck", "carry", "hatch" }
	for _, id in ipairs(newTiers) do
		d.tiers[id] = math.floor(num(oldTiers[id], 0, Config.Upgrades.maxTier, 0))
	end
	if oldTiers.power == nil then
		d.tiers.power = math.clamp(d.legacyTiers.spring, 0, Config.Upgrades.maxTier)
	end
	if oldTiers.luck == nil then
		d.tiers.luck = math.clamp(math.max(d.legacyTiers.rubber, d.legacyTiers.bearings), 0, Config.Upgrades.maxTier)
	end
	d.trainSpeed = math.floor(num(raw.trainSpeed, 0, 20, 0))
	if type(raw.bankedEggs) == "table" then
		for _, eggId in ipairs(raw.bankedEggs) do
			if Config.Nests.items[eggId] and #d.bankedEggs < 24 then table.insert(d.bankedEggs, eggId) end
		end
	end
	local tripOutcomes = { Banked = true, Captured = true, Fell = true, Empty = true }
	if type(raw.lastTrip) == "table" and type(raw.lastTrip.outcome) == "string" and tripOutcomes[raw.lastTrip.outcome] then
		local eggs = {}
		if type(raw.lastTrip.eggs) == "table" then
			for _, eggId in ipairs(raw.lastTrip.eggs) do
				if type(eggId) == "string" and Config.Nests.items[eggId] and #eggs < 4 then table.insert(eggs, eggId) end
			end
		end
		d.lastTrip = {
			outcome = raw.lastTrip.outcome,
			eggs = eggs,
			at = math.floor(num(raw.lastTrip.at, 0, 4102444800, 0)),
		}
	end
	if type(raw.discoveredNests) == "table" then
		for id, found in pairs(raw.discoveredNests) do
			if Config.Nests.items[id] and found == true then d.discoveredNests[id] = true end
		end
	end
	local dailyList = Config.DailyChallenges or {}
	if #dailyList > 0 then
		local dayNumber = math.floor(os.time() / 86400)
		local today = tostring(dayNumber)
		local challenge = dailyList[(dayNumber % #dailyList) + 1]
		local rawDaily = type(raw.daily) == "table" and raw.daily or nil
		local progress = rawDaily and rawDaily.day == today and rawDaily.id == challenge.id
			and math.floor(num(rawDaily.progress, 0, challenge.target, 0)) or 0
		d.daily = { day = today, id = challenge.id, progress = progress, claimed = progress >= challenge.target and rawDaily and rawDaily.claimed == true or false }
	end
	if type(raw.incubating) == "table" and Config.Nests.items[raw.incubating.eggId] then
		d.incubating = {
			eggId = raw.incubating.eggId,
			startedAt = math.floor(num(raw.incubating.startedAt, 0, 4102444800, os.time())),
			duration = math.floor(num(raw.incubating.duration, 3, 86400, 12)),
		}
	end
	if type(raw.hatchedCreatures) == "table" then
		for _, creature in ipairs(raw.hatchedCreatures) do
			if type(creature) == "table" and Config.Nests.items[creature.eggId] then
				table.insert(d.hatchedCreatures, {
					eggId = creature.eggId,
					hatchedAt = math.floor(num(creature.hatchedAt, 0, 4102444800, os.time())),
					lastCollect = math.floor(num(creature.lastCollect, 0, 4102444800, os.time())),
				})
			end
		end
	end
	-- Retain named v1 tier fields for systems still reading legacy launcher cosmetics while the
	-- redesign transitions them out; these are not purchaseable v2 upgrades.
	d.tiers.spring = d.legacyTiers.spring
	d.tiers.rubber = d.legacyTiers.rubber
	d.tiers.bearings = d.legacyTiers.bearings
	if type(raw.best) == "table" then
		d.best.distance = num(raw.best.distance, 0, 100000, 0)
		d.best.props = math.floor(num(raw.best.props, 0, 1000, 0))
		d.best.score = math.floor(num(raw.best.score, 0, 1e9, 0))
	end
	d.hat = raw.hat == true
	d.runs = math.floor(num(raw.runs, 0, 1e9, 0))
	return d
end

local function deepCopy(t)
	local c = {}
	for k, v in pairs(t) do
		c[k] = type(v) == "table" and deepCopy(v) or v
	end
	return c
end

local function keyFor(player)
	return "Player_" .. player.UserId
end

-- Yields. Always returns a profile with ready = true when finished.
function DataService.load(player)
	local profile = {
		player = player,
		data = defaultData(),
		loaded = false, -- true only if we really read (or confirmed absence of) saved data
		sessionOnly = false,
		ready = false,
		dirty = false,
		revision = 0,
		saving = false,
		status = "loading", -- loading | new | unsaved | saving | saved | failed | session
		qaGrantedEggs = {}, -- Studio-session annotations; never part of profile.data or a save
		qaGrantedPets = 0,
		qaLastPayout = 0,
	}
	profiles[player] = profile

	if studioSession then
		profile.sessionOnly = true
		profile.status = "session"
		profile.ready = true
		warn("[CrashLab QA] " .. player.Name .. " is using a disposable Studio profile; no DataStore reads or writes.")
		return profile
	end

	local ok, result = false, nil
	if store then
		for attempt = 1, Config.Data.loadAttempts do
			ok, result = pcall(function()
				return store:GetAsync(keyFor(player))
			end)
			if ok then
				break
			end
			warn(string.format("[CrashLab] load attempt %d failed for %s: %s", attempt, player.Name, tostring(result)))
			if attempt < Config.Data.loadAttempts then
				task.wait(Config.Data.retryDelay * attempt)
			end
		end
	end

	if profiles[player] ~= profile then
		return profile -- player left while loading
	end

	if ok then
		profile.data = sanitize(result)
		profile.loaded = true
		-- A successful nil read confirms this is a new profile, not a persisted save. Only a
		-- subsequently successful UpdateAsync may move it to "saved".
		profile.status = result == nil and "new" or "saved"
	else
		profile.sessionOnly = true
		profile.status = "session"
		warn("[CrashLab] " .. player.Name .. " is on a TEMPORARY SESSION (data failed to load). Nothing will be saved.")
	end
	profile.ready = true
	return profile
end

function DataService.get(player)
	return profiles[player]
end

-- Resets only a disposable Studio profile. Studio data is session-only from load onward.
function DataService.resetForQA(player)
	if not studioSession then return false end
	local profile = profiles[player]
	if not profile then return false end
	profile.data = defaultData()
	profile.loaded = false
	profile.sessionOnly = true
	profile.ready = true
	profile.dirty = false
	profile.status = "session"
	profile.qaGrantedEggs = {}
	profile.qaGrantedPets = 0
	profile.qaLastPayout = 0
	return true
end

function DataService.isStudioSession()
	return studioSession
end

function DataService.markDirty(profile)
	if profile then
		profile.dirty = true
		profile.revision = (profile.revision or 0) + 1
		if not profile.sessionOnly then
			setStatus(profile, "unsaved")
		end
	end
end

-- Yields. Returns true on success.
function DataService.save(profile)
	if not profile or not profile.loaded or profile.sessionOnly or not store then
		return false
	end
	if profile.saving then
		return false
	end
	profile.saving = true
	local savedRevision = profile.revision or 0
	local snapshot = deepCopy(profile.data)
	profile.dirty = false
	setStatus(profile, "saving")
	local ok, err = false, nil
	for attempt = 1, Config.Data.saveAttempts do
		ok, err = pcall(function()
			store:UpdateAsync(keyFor(profile.player), function()
				return snapshot
			end)
		end)
		if ok then
			break
		end
		warn(string.format("[CrashLab] save attempt %d failed for %s: %s", attempt, profile.player.Name, tostring(err)))
		if attempt < Config.Data.saveAttempts then
			task.wait(1.5 * attempt)
		end
	end
	profile.saving = false
	if ok then
		-- Changes made while UpdateAsync yielded were not in this snapshot. Keep them visibly
		-- unsaved instead of falsely reporting that the newest profile state reached the store.
		if (profile.revision or 0) == savedRevision and not profile.dirty then
			setStatus(profile, "saved")
		else
			profile.dirty = true
			setStatus(profile, "unsaved")
		end
	else
		profile.dirty = true
		setStatus(profile, "failed")
	end
	return ok
end

-- Yields. Final save when a player leaves, then forget the profile.
function DataService.release(player)
	local profile = profiles[player]
	if not profile then
		return
	end
	local waited = 0
	while profile.saving and waited < 8 do
		task.wait(0.25)
		waited = waited + 0.25
	end
	if profile.loaded and not profile.sessionOnly then
		DataService.save(profile)
	end
	profiles[player] = nil
end

function DataService.autosaveAll()
	for _, profile in pairs(profiles) do
		if profile.dirty and profile.loaded and not profile.sessionOnly then
			task.spawn(DataService.save, profile)
		end
	end
end

-- Yields until every dirty profile has been written (used by BindToClose).
function DataService.saveAllBlocking()
	local pending = 0
	for _, profile in pairs(profiles) do
		if profile.loaded and not profile.sessionOnly then
			pending = pending + 1
			task.spawn(function()
				local waited = 0
				while profile.saving and waited < 6 do
					task.wait(0.25)
					waited = waited + 0.25
				end
				DataService.save(profile)
				pending = pending - 1
			end)
		end
	end
	local waited = 0
	while pending > 0 and waited < 25 do
		task.wait(0.25)
		waited = waited + 0.25
	end
end

DataService._sanitize = sanitize -- pure schema conversion seam used by headless regression checks.

return DataService
