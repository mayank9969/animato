--!strict
--[[
	RAGDOLL CRASH LAB — DataState.luau
	Pure player-progress state machine: sanitising saved tables, wallets, upgrade
	tiers, personal bests and the cosmetic flag. No Roblox APIs, so the CLI tests can
	exercise the exact rules the server enforces.

	Rules encoded here:
	  * Unknown / malformed data is sanitised into a valid state.
	  * A session that could not load data is marked `temporary` and `loaded=false`.
	    The server never writes a temporary session back over real progress.
	  * A purchase must be affordable and below the max tier; it debits atomically.
	  * Rewards are added by the server exactly once per run id.
]]

local Config = require("./Config")

local DataState = {}

export type Upgrades = { spring: number, rubber: number, bearing: number }

export type Best = { distance: number, props: number, score: number }

export type State = {
	schema: number,
	userKey: string?,
	coins: number,
	upgrades: Upgrades,
	best: Best,
	goldenHardhat: boolean,
	signBrokenEver: boolean,
	loaded: boolean,
	temporary: boolean,
	dirty: boolean,
}

local function clampTier(key: string, value: any): number
	local def = (Config.Upgrades :: any)[key]
	local maxTier = if def then def.MaxTier else 0
	if type(value) ~= "number" or value ~= value then
		return 0
	end
	return math.clamp(math.floor(value + 0.5), 0, maxTier)
end

local function sanitizeCount(value: any): number
	if type(value) ~= "number" or value ~= value then
		return 0
	end
	if value == math.huge or value == -math.huge then
		return 0
	end
	if value < 0 then
		return 0
	end
	if value > 1e9 then
		return 1e9
	end
	return math.floor(value + 0.5)
end

local function sanitizeBest(value: any): Best
	local best = { distance = 0, props = 0, score = 0 }
	if type(value) == "table" then
		best.distance = sanitizeCount(value.distance)
		best.props = sanitizeCount(value.props)
		best.score = sanitizeCount(value.score)
	end
	return best
end

function DataState.New(): State
	return {
		schema = Config.Data.SchemaVersion,
		userKey = nil,
		coins = 0,
		upgrades = { spring = 0, rubber = 0, bearing = 0 },
		best = { distance = 0, props = 0, score = 0 },
		goldenHardhat = false,
		signBrokenEver = false,
		loaded = false,
		temporary = false,
		dirty = false,
	}
end

-- Returns ok, state, temporary
-- "ok" means the input was usable as saved data (or was nil = brand new player).
-- A totally unusable payload still returns a playable state but flags temporary so
-- the server refuses to overwrite whatever is in the datastore.
function DataState.Sanitize(raw: any): (boolean, State, boolean)
	local state = DataState.New()
	if raw == nil then
		-- Brand new player: legitimately empty progress, safe to save later.
		state.temporary = false
		return true, state, false
	end
	if type(raw) ~= "table" then
		state.temporary = true
		return false, state, true
	end
	state.coins = sanitizeCount(raw.coins)
	if type(raw.upgrades) == "table" then
		state.upgrades.spring = clampTier("spring", raw.upgrades.spring)
		state.upgrades.rubber = clampTier("rubber", raw.upgrades.rubber)
		state.upgrades.bearing = clampTier("bearing", raw.upgrades.bearing)
	end
	state.best = sanitizeBest(raw.best)
	state.goldenHardhat = raw.goldenHardhat == true
	state.signBrokenEver = raw.signBrokenEver == true
	state.dirty = false
	return true, state, false
end

function DataState.Serialize(state: State): { schema: number, data: any }
	return {
		schema = Config.Data.SchemaVersion,
		data = {
			coins = state.coins,
			upgrades = {
				spring = state.upgrades.spring,
				rubber = state.upgrades.rubber,
				bearing = state.upgrades.bearing,
			},
			best = {
				distance = state.best.distance,
				props = state.best.props,
				score = state.best.score,
			},
			goldenHardhat = state.goldenHardhat,
			signBrokenEver = state.signBrokenEver,
		},
	}
end

function DataState.Coins(state: State): number
	return state.coins
end

function DataState.AddCoins(state: State, amount: number): number
	local add = math.max(0, math.floor(amount + 0.5))
	state.coins += add
	state.dirty = true
	return add
end

function DataState.UpgradeTier(state: State, key: string): number
	local def = (Config.Upgrades :: any)[key]
	if not def then
		return 0
	end
	return (state.upgrades :: any)[key] or 0
end

-- Attempt a purchase. Returns { ok, reason, cost, tier }.
function DataState.TryPurchase(state: State, key: string): { ok: boolean, reason: string?, cost: number?, tier: number? }
	local def = (Config.Upgrades :: any)[key]
	if not def then
		return { ok = false, reason = "unknown upgrade" }
	end
	if not state.loaded then
		return { ok = false, reason = "session not loaded yet" }
	end
	local tier = (state.upgrades :: any)[key] or 0
	if tier >= def.MaxTier then
		return { ok = false, reason = "max tier", tier = tier }
	end
	local nextTier = tier + 1
	local cost = def.Costs[nextTier]
	if type(cost) ~= "number" then
		return { ok = false, reason = "no cost defined", tier = tier }
	end
	if state.coins < cost then
		return { ok = false, reason = "not enough coins", cost = cost, tier = tier }
	end
	state.coins -= cost
	;(state.upgrades :: any)[key] = nextTier
	state.dirty = true
	return { ok = true, cost = cost, tier = nextTier }
end

-- Merge a finished run into personal bests. Returns which records changed.
function DataState.ApplyBest(state: State, distance: number, props: number, score: number): { distance: boolean, props: boolean, score: boolean }
	local changed = { distance = false, props = false, score = false }
	if distance > state.best.distance then
		state.best.distance = math.floor(distance)
		changed.distance = true
	end
	if props > state.best.props then
		state.best.props = math.floor(props)
		changed.props = true
	end
	if score > state.best.score then
		state.best.score = math.floor(score)
		changed.score = true
	end
	if changed.distance or changed.props or changed.score then
		state.dirty = true
	end
	return changed
end

function DataState.GrantHardhat(state: State): boolean
	if state.goldenHardhat then
		return false
	end
	state.goldenHardhat = true
	state.dirty = true
	return true
end

-- A temporary session must never be written back over saved progress.
function DataState.CanSave(state: State): boolean
	if state.temporary then
		return false
	end
	if not state.loaded then
		return false
	end
	return true
end

-- Snapshot for the client (never includes anything sensitive; it is all progression).
function DataState.Public(state: State): any
	return {
		coins = state.coins,
		upgrades = {
			spring = state.upgrades.spring,
			rubber = state.upgrades.rubber,
			bearing = state.upgrades.bearing,
		},
		best = {
			distance = state.best.distance,
			props = state.best.props,
			score = state.best.score,
		},
		goldenHardhat = state.goldenHardhat,
		signBrokenEver = state.signBrokenEver,
		loaded = state.loaded,
		temporary = state.temporary,
	}
end

return DataState
