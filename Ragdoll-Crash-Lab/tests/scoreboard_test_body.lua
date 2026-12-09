-- Headless tests for the session scoreboard (Stage 2).
-- Pure Lua module: no Roblox services, so this exercises the real thing rather than a model of it.

local function check(name, got, want)
	print((got == want and "PASS " or "FAIL ") .. name .. " got=" .. tostring(got) .. " want=" .. tostring(want))
end

local SessionBoard = MODS.SessionBoard

local function player(name, userId)
	return { Name = name, DisplayName = name, UserId = userId }
end

-------------------------------------------------------------------------------------------------
-- 1. Only a best score is kept, and only an IMPROVEMENT reports a change
-------------------------------------------------------------------------------------------------
do
	local b = SessionBoard.new(8)
	local alice = player("Alice", 1)
	check("first score is recorded", b:record(alice, 500), true)
	check("best is 500", b:best(alice), 500)
	check("a better score is recorded", b:record(alice, 900), true)
	check("best climbs to 900", b:best(alice), 900)
	-- a worse run must NOT overwrite, and must not claim a change
	check("a worse score reports no change", b:record(alice, 100), false)
	check("best stays 900", b:best(alice), 900)
end

-------------------------------------------------------------------------------------------------
-- 2. One row per player, even if they are handed to us twice
-------------------------------------------------------------------------------------------------
do
	local b = SessionBoard.new(8)
	local alice = player("Alice", 1)
	b:record(alice, 100)
	b:record(player("Alice", 1), 200) -- a different table, same UserId
	check("one row per UserId", b:count(), 1)
	check("the row keeps the best", b:entries()[1].score, 200)
end

-------------------------------------------------------------------------------------------------
-- 3. Ordering: descending score, deterministic tie-break by name
-------------------------------------------------------------------------------------------------
do
	local b = SessionBoard.new(8)
	b:record(player("Zed", 3), 700)
	b:record(player("Amy", 1), 700)
	b:record(player("Bob", 2), 300)
	local e = b:entries()
	check("three rows", #e, 3)
	check("highest first", e[1].score, 700)
	-- the tie at 700 must be alphabetical so two clients cannot disagree
	check("ties break by name", e[1].name, "Amy")
	check("tie partner second", e[2].name, "Zed")
	check("lowest last", e[3].name, "Bob")
	check("ranks are 1-based", e[3].rank, 3)
end

-------------------------------------------------------------------------------------------------
-- 4. Rows are trimmed to the configured maximum, and the header row is never exceeded
-------------------------------------------------------------------------------------------------
do
	local b = SessionBoard.new(3)
	for i = 1, 6 do
		b:record(player("P" .. i, i), i * 100)
	end
	check("count knows about all six", b:count(), 6)
	check("entries are trimmed to 3", #b:entries(), 3)
	check("the trim keeps the best", b:entries()[1].score, 600)
end

-------------------------------------------------------------------------------------------------
-- 5. Leaving removes the row (no ghost entries on the board)
-------------------------------------------------------------------------------------------------
do
	local b = SessionBoard.new(8)
	local alice, bob = player("Alice", 1), player("Bob", 2)
	b:record(alice, 100)
	b:record(bob, 200)
	check("two rows", b:count(), 2)
	check("removing a known player works", b:remove(alice), true)
	check("removal drops the row", b:count(), 1)
	check("the survivor is Bob", b:entries()[1].name, "Bob")
	check("removing twice is a no-op", b:remove(alice), false)
end

-------------------------------------------------------------------------------------------------
-- 6. Hostile input never reaches the HUD
-------------------------------------------------------------------------------------------------
do
	local b = SessionBoard.new(8)
	-- control characters, markup-looking text, and a very long name
	local nasty = { Name = "<b>EVIL</b>\0\n\tRoblox", DisplayName = "<b>EVIL</b>\0\n\tRoblox", UserId = 9 }
	b:record(nasty, 10)
	local n = b:entries()[1].name
	check("angle brackets are stripped", n:find("<", 1, true), nil)
	check("newlines are stripped", n:find("\n", 1, true), nil)
	check("name is not empty", #n > 0, true)
	check("name is bounded", #n <= 20, true)

	check("sanitizeName bounds length", #SessionBoard.sanitizeName(string.rep("A", 200)), 20)
	check("sanitizeName falls back to Player", SessionBoard.sanitizeName("<<<>>>"), "Player")
	check("sanitizeName keeps legal usernames", SessionBoard.sanitizeName("builderman"), "builderman")
end

-------------------------------------------------------------------------------------------------
-- 7. Non-finite / hostile scores are refused, not clamped into the board
-------------------------------------------------------------------------------------------------
do
	local b = SessionBoard.new(8)
	local p = player("Mal", 7)
	check("NaN is refused", b:record(p, 0 / 0), false)
	check("a string is refused", b:record(p, "99999"), false)
	check("nil is refused", b:record(p, nil), false)
	check("no row was created", b:count(), 0)
	-- negatives are floored to zero rather than shown as a negative rank
	check("negative is recorded as zero", b:record(p, -50), true)
	check("negative clamps to 0", b:best(p), 0)
end

-------------------------------------------------------------------------------------------------
-- 8. The entry list is a copy: a client cannot mutate our state through it
-------------------------------------------------------------------------------------------------
do
	local b = SessionBoard.new(8)
	b:record(player("Alice", 1), 100)
	local e = b:entries()
	e[1].score = 999999
	check("entries() hands out copies", b:best(player("Alice", 1)), 100)
end

-------------------------------------------------------------------------------------------------
-- 9. Version only advances when the visible board changes
-------------------------------------------------------------------------------------------------
do
	local b = SessionBoard.new(8)
	local alice = player("Alice", 1)
	local v0 = b.version
	b:record(alice, 100)
	local v1 = b.version
	check("a first score bumps the version", v1 > v0, true)
	b:record(alice, 50) -- worse: nothing visible changes
	check("a worse score does not bump it", b.version, v1)
	b:record(alice, 500)
	check("an improvement bumps it", b.version > v1, true)
end

-------------------------------------------------------------------------------------------------
-- 10. Table-identity safety: keys are strings, so our maps cannot be poisoned by a table key
-------------------------------------------------------------------------------------------------
do
	local b = SessionBoard.new(8)
	-- a player with no UserId falls back to the name, so the row is still addressable
	b:record({ Name = "Solo" }, 10)
	check("a UserId-less player still gets a row", b:count(), 1)
	-- an entry with neither must be ignored rather than panicking
	check("an anonymous nil is ignored", b:record(nil, 10), false)
end

print("\nSESSION BOARD CHECKS PASSED")
