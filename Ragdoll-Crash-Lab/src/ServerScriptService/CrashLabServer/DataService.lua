--!nocheck
-- DataService.lua (ModuleScript)
-- Saves coins, upgrades, personal bests and the Golden Hardhat in a DataStore.
-- SAFETY RULES:
--   * If loading fails after all retries the profile becomes "session only": it can be played with,
--     the client is told clearly, and it is NEVER written to the DataStore (saved progress cannot be overwritten).
--   * Only a successfully loaded (or confirmed-new) profile is ever saved.

local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("CrashLab"):WaitForChild("Config"))

local DataService = {}

local profiles = {}
local store = nil
do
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
		powerLevel = 0,
		rebirths = 0,
		petTier = 0,
		petInventory = {},
		equippedPetUid = nil,
		bankedEggs = {},
		incubating = nil,
		hatchedCreatures = {},
		trainSpeed = 0,
		discoveredNests = {},
		tiers = { power = 0, speed = 0, luck = 0, carry = 0, hatch = 0 },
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
	if type(raw.tiers) == "table" then
		for _, id in ipairs(Config.Upgrades.order) do
			d.tiers[id] = math.floor(num(raw.tiers[id], 0, Config.Upgrades.maxTier, 0))
		end
	end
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
		saving = false,
		status = "loading", -- "loading" | "saved" | "session"
	}
	profiles[player] = profile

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
		profile.status = "saved"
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

function DataService.markDirty(profile)
	if profile then
		profile.dirty = true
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
	local snapshot = deepCopy(profile.data)
	profile.dirty = false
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
	if not ok then
		profile.dirty = true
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

return DataService
