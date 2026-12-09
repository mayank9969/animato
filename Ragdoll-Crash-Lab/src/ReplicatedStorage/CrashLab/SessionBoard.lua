--!nocheck
-- SessionBoard.lua (ModuleScript, ReplicatedStorage/CrashLab/SessionBoard)
--
-- A deliberately SMALL scoreboard: the name and best score of everyone in THIS SERVER, for this
-- session only. It is not a leaderboard system and it persists nothing.
--
--   * no DataStore, no ordering tables, no global rankings (out of scope by design)
--   * one row per player, keyed by UserId so a name change cannot create a duplicate row
--   * a player's row always shows their BEST score this session, never their latest
--   * rows are dropped when the player leaves, so the board never shows a ghost
--
-- TEXT SAFETY: the only text on a row is a Roblox username, which the platform already moderates
-- and the player cannot set to arbitrary strings inside our experience. The name is still passed
-- through `sanitizeName`, which strips anything outside a conservative charset and truncates, so
-- even a pathological username cannot break the layout or inject markup-looking text.
--
-- Pure Lua: it takes no Roblox services, so the whole thing is unit-testable off-platform.

local SessionBoard = {}

local DEFAULT_MAX = 8
local NAME_MAX = 20

--- Conservative name sanitiser. Roblox usernames are [A-Za-z0-9_], but display names may contain
--- spaces and some punctuation, so allow those and drop everything else.
function SessionBoard.sanitizeName(name)
	local s = tostring(name or "")
	s = s:gsub("[^%w_ %-%.]", "") -- letters, digits, underscore, space, hyphen, dot
	s = s:gsub("%s+", " ")
	s = s:match("^%s*(.-)%s*$") or ""
	if #s > NAME_MAX then
		s = s:sub(1, NAME_MAX)
	end
	if s == "" then
		s = "Player"
	end
	return s
end

local Board = {}
Board.__index = Board

--- @param maxEntries number|nil how many rows the HUD shows (default 8)
function SessionBoard.new(maxEntries)
	local self = setmetatable({}, Board)
	-- key (userId as string, or the fallback name) -> { key, name, score }
	self.rows = {}
	self.order = {} -- always sorted, rebuilt on change; small enough that a sort is free
	self.max = math.max(1, math.floor(maxEntries or DEFAULT_MAX))
	self.version = 0 -- bumped whenever the visible board changes, so pushes can be skipped
	return self
end

local function keyOf(player)
	if type(player) == "table" then
		if player.UserId ~= nil then
			return tostring(player.UserId)
		end
		if player.Name ~= nil then
			return "n:" .. tostring(player.Name)
		end
	end
	if player == nil then
		return nil
	end
	return tostring(player)
end

--- Recompute the sorted view. Cheap: at most a handful of rows.
function Board:rebuild()
	local list = {}
	for _, row in pairs(self.rows) do
		list[#list + 1] = row
	end
	table.sort(list, function(a, b)
		if a.score ~= b.score then
			return a.score > b.score
		end
		-- stable, deterministic tie-break so two clients render the same order
		return a.name < b.name
	end)
	self.order = list
end

--- Record a score. Returns true only when what the board SHOWS actually changed, so callers can
--- avoid spamming every client with identical payloads.
function Board:record(player, score)
	local key = keyOf(player)
	if not key then
		return false
	end
	if type(score) ~= "number" or score ~= score then -- NaN guard
		return false
	end
	score = math.floor(score)
	if score < 0 then
		score = 0
	end

	local name = SessionBoard.sanitizeName(type(player) == "table" and (player.DisplayName or player.Name) or player)
	local row = self.rows[key]
	local before = row and row.score or nil
	if not row then
		row = { key = key, name = name, score = score }
		self.rows[key] = row
	else
		row.name = name
		if score > row.score then
			row.score = score
		end
	end
	self:rebuild()

	local after = self.rows[key] and self.rows[key].score or nil
	if before ~= after then
		self.version = self.version + 1
		return true
	end
	-- Even a same-score record can change a displayed name; that does not warrant a broadcast.
	return false
end

--- Drop a player's row (they left). Returns true if a row was removed.
function Board:remove(player)
	local key = keyOf(player)
	if not key or not self.rows[key] then
		return false
	end
	self.rows[key] = nil
	self:rebuild()
	self.version = self.version + 1
	return true
end

function Board:best(player)
	local key = keyOf(player)
	local row = key and self.rows[key]
	return row and row.score or nil
end

--- The rows the HUD renders, trimmed to `max`. Each entry is {rank, name, score}. The list is
--- built fresh so a client can never hold a reference into our state.
function Board:entries()
	local out = {}
	for i = 1, math.min(#self.order, self.max) do
		local row = self.order[i]
		out[i] = { rank = i, name = row.name, score = row.score }
	end
	return out
end

function Board:count()
	return #self.order
end

function Board:clear()
	self.rows = {}
	self.order = {}
	self.version = self.version + 1
end

return SessionBoard
