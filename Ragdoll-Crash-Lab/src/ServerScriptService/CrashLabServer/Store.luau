--!nonstrict
--[[
	RAGDOLL CRASH LAB — Store.luau (server)
	DataStore wrapper around the pure DataState rules.

	Failure policy (never destroys saved progress):
	  * Load fails    -> the session is marked `temporary`; the player can still play,
	                     but nothing is ever written. A clear notice is sent to the client.
	  * Save fails    -> retried a few times; if it still fails the player is told and
	                     the state stays in memory for a later retry. Saved data is only
	                     overwritten by a successful write of real loaded progress.
	  * Studio / no API access -> a single loud warning and temporary sessions.
]]

local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.CrashLabShared.Config)
local DataState = require(ReplicatedStorage.CrashLabShared.DataState)

local Store = {}
Store.__index = Store

local function newId(): string
	return tostring(os.time()) .. "-" .. string.format("%d", math.floor(math.random() * 1e6))
end

function Store.new()
	local self = setmetatable({}, Store)
	self.store = nil
	self.available = false
	self.status = "starting"
	self.reason = ""
	self.sessions = {}
	self.saveQueue = {}
	self.saving = false
	pcall(function()
		self.store = DataStoreService:GetDataStore(Config.Data.StoreName)
	end)
	if self.store == nil then
		self.available = false
		self.status = "unavailable"
		self.reason = "DataStoreService did not provide a store"
		warn("[CrashLab] DataStore unavailable — every session will be TEMPORARY.")
	else
		self.available = true
		self.status = "ready"
		-- A cheap reachability check; failing here means temporary sessions only.
		local ok = pcall(function()
			self.store:GetAsync("__probe__")
		end)
		if not ok then
			self.status = "degraded"
			self.reason = "DataStore probe failed (Studio without API access?)"
			warn("[CrashLab] DataStore probe failed — sessions fall back to TEMPORARY if loads fail.")
		end
	end
	return self
end

function Store:keyFor(userId: number): string
	return Config.Data.KeyPrefix .. tostring(userId)
end

-- Returns state (always playable). state.temporary is true when loading failed.
function Store:Load(player: Player)
	local state = DataState.New()
	state.userKey = self:keyFor(player.UserId)

	local result = nil
	local ok, err
	if self.available then
		for attempt = 1, 3 do
			ok, err = pcall(function()
				return self.store:GetAsync(state.userKey)
			end)
			if ok then
				break
			end
			warn(string.format("[CrashLab] Load attempt %d failed for %s: %s", attempt, player.Name, tostring(err)))
			task.wait(Config.Data.RetryDelay)
		end
	end

	if ok and self.available then
		result = err -- GetAsync result on success
	elseif not self.available then
		ok = false
		err = self.reason
	end

	if ok then
		local raw = result
		if raw == nil then
			-- Brand new player: legitimate empty progress, safe to save.
			_, state = DataState.Sanitize(nil)
			state.loaded = true
			state.temporary = false
		else
			local usable, sanitized, temporary = DataState.Sanitize(raw)
			state = sanitized
			state.loaded = true
			state.temporary = temporary
			if not usable then
				warn("[CrashLab] Saved data for " .. player.Name .. " was unreadable — session is TEMPORARY, saved data left untouched.")
			end
		end
		state.sessionId = newId()
	else
		-- NEVER overwrite saved progress with defaults.
		state = DataState.New()
		state.userKey = self:keyFor(player.UserId)
		state.loaded = true
		state.temporary = true
		state.sessionId = newId()
		warn("[CrashLab] Could not load data for " .. player.Name .. " — TEMPORARY session, saving disabled. (" .. tostring(err) .. ")")
	end
	self.sessions[player.UserId] = state
	return state
end

function Store:Get(player: Player)
	return self.sessions[player.UserId]
end

-- Saves one player's state if allowed. Returns ok, reason.
function Store:Save(player: Player, state: any, isFinal: boolean?): (boolean, string?)
	state = state or self.sessions[player.UserId]
	if not state then
		return false, "no session"
	end
	if state.temporary then
		return false, "temporary session (load failed) — saved data protected"
	end
	if not DataState.CanSave(state) then
		return false, "session cannot save"
	end
	if not self.available then
		return false, "datastore unavailable"
	end

	local payload = DataState.Serialize(state)
	local attempts = if isFinal then 3 else 2
	local ok, err = false, nil
	for attempt = 1, attempts do
		ok, err = pcall(function()
			self.store:SetAsync(state.userKey, payload.data)
		end)
		if ok then
			break
		end
		warn(string.format("[CrashLab] Save attempt %d/%d failed for %s: %s", attempt, attempts, player.Name, tostring(err)))
		if attempt < attempts then
			task.wait(Config.Data.RetryDelay * attempt)
		end
	end
	if ok then
		state.dirty = false
		return true, nil
	end
	return false, "save failed: " .. tostring(err)
end

function Store:Release(player: Player)
	local state = self.sessions[player.UserId]
	if not state then
		return
	end
	if state.dirty and not state.temporary then
		local ok, reason = self:Save(player, state, true)
		if not ok and reason then
			-- Surface this; the player may be gone but the log records it.
			warn("[CrashLab] Final save for " .. player.Name .. " failed: " .. reason)
		end
	end
	self.sessions[player.UserId] = nil
end

function Store:Status(): (string, string, boolean)
	return self.status, self.reason, self.available
end

return Store
