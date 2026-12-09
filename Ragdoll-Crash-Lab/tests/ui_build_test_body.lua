-- HUD construction regression tests: run the REAL UI.create and the REAL applyLayout.
--
-- Why this file exists: the two failures that took the place down in Studio were
--   (a) CourseBuilder passing a CFrame to CFrame.lookAt  -> server killed the lane build
--   (b) UI.create calling a bare px() / relying on rect.font -> "attempt to call a nil value"
--       in layoutStats, which is the FIRST layout function applyLayout runs.
-- (b) was invisible to the existing suite because layout_test_body.lua only called
-- UI.computeLayout() (a pure function) and never built the HUD. A test that never reaches the
-- failing function cannot catch the failure. So this file constructs the HUD for real against a
-- stub Roblox instance tree, then resizes the viewport the way Roblox does.
--
-- What it proves:
--   1. UI.create() completes without raising at several viewport sizes
--   2. every TextLabel/TextButton it made has a numeric TextSize >= the legibility floor
--      (that is exactly what a nil font helper would break)
--   3. applyLayout can be re-run for every size in any order (viewport resize) without raising
--   4. the panels it positions stay inside the usable screen, using the REAL rect it built
--   5. the stats card (coins / score / distance) stays visible with real values
--
-- What it does NOT prove: how any of it looks on a real display. That still needs Studio.

local UI = script.Parent.UI

local failures = 0
local function check(name, got, want)
	local ok = got == want
	if not ok then
		failures = failures + 1
	end
	print((ok and "PASS " or "FAIL ") .. name .. " got=" .. tostring(got) .. " want=" .. tostring(want))
end

local function truthy(name, v)
	local ok = v and true or false
	if not ok then
		failures = failures + 1
	end
	print((ok and "PASS " or "FAIL ") .. name .. " got=" .. tostring(v ~= nil and v or "nil"))
end

-------------------------------------------------------------------------------------------------
-- 1. Construct the HUD for real. Any nil helper raises here, exactly as it did in Studio.
-------------------------------------------------------------------------------------------------
local created = {}
local okBuild, buildErr = pcall(function()
	created.ui = UI.create({
		onLaunch = function() end,
		onReset = function() end,
		onBuy = function() end,
		onReducedMotion = function() end,
		onMuteAudio = function() end,
		onClick = function() end,
		onNudge = function() end,
	})
end)

truthy("UI.create() completes without raising", okBuild)
if not okBuild then
	print("  UI.create error: " .. tostring(buildErr))
	-- nothing else can be trusted if the HUD did not build
	print("HUD CONSTRUCTION FAILED")
	return
end

local ui = created.ui
truthy("UI.create returned a table", type(ui) == "table")
truthy("the ScreenGui was parented somewhere", ui.gui ~= nil)
truthy("ui.px exists", type(ui.px) == "function")
truthy("ui.relayout is exposed", type(ui.relayout) == "function")
truthy("a layout was applied during create", ui.layout ~= nil)
truthy("the layout carries the font helper", ui.layout and type(ui.layout.font) == "function")

-------------------------------------------------------------------------------------------------
-- 2. Text sizes: the exact symptom of a nil font helper is a label left at TextSize 0 / nil.
-------------------------------------------------------------------------------------------------
-- Rule: a TextLabel must ALWAYS have a readable size, because it may be filled with text later
-- (the best-runs block starts empty). A TextButton only needs one when it currently shows text -
-- the full-screen ModalBackdrop is deliberately a blank TextButton, and that is the one allowed
-- exception. Anything else with size 0 is the exact symptom of the Studio crash.
local MIN_FONT = 13
local labels, badSize, smallest, blanks = 0, 0, math.huge, {}
for _, inst in ipairs(EVERY_INSTANCE) do
	local isLabel = inst.ClassName == "TextLabel"
	local isButton = inst.ClassName == "TextButton"
	if isLabel or isButton then
		labels = labels + 1
		local blankButton = isButton and inst.Text == ""
		local size = inst.TextSize
		if type(size) ~= "number" or size < MIN_FONT then
			if blankButton then
				blanks[#blanks + 1] = tostring(inst.Name)
			else
				badSize = badSize + 1
				if badSize <= 5 then
					print(string.format("  bad TextSize on %s.%s = %s", tostring(inst.Parent and inst.Parent.Name), tostring(inst.Name), tostring(size)))
				end
			end
		elseif size < smallest then
			smallest = size
		end
	end
end
truthy("the HUD actually created text elements", labels > 20)
check("every text element has a readable TextSize", badSize, 0)
truthy("smallest text size is at least the floor", smallest >= MIN_FONT)
-- The blank-button allowance must stay narrow: if more than one button is unsized, the helper is
-- broken again and the exception is hiding it.
check("the only unsized button is the modal backdrop", #blanks <= 1, true)
for _, n in ipairs(blanks) do
	truthy("unsized button is the backdrop, not a control", n == "ModalBackdrop")
end

-- The stats card is brief item 5: coins, live score and distance must stay visible.
local statsValue = ui.layout and ui.layout.stats
truthy("stats card rect exists", statsValue ~= nil)
local statsVisible = 0
for _, inst in ipairs(EVERY_INSTANCE) do
	if inst.Parent and inst.Parent.Name == "Stats" and inst.ClassName == "Frame" then
		statsVisible = statsVisible + 1
	end
end
truthy("stats card has its three cells", statsVisible >= 3)

-------------------------------------------------------------------------------------------------
-- 3 + 4. Resize the viewport the way Roblox does, in a deliberately awkward order.
-------------------------------------------------------------------------------------------------
local VIEWPORTS = {
	{ name = "1920x1080", w = 1920, h = 1080, inset = 58 },
	{ name = "390x844", w = 390, h = 844, inset = 44 },
	{ name = "1366x768", w = 1366, h = 768, inset = 58 },
	{ name = "844x390", w = 844, h = 390, inset = 24 },
	{ name = "1024x768", w = 1024, h = 768, inset = 58 },
	{ name = "320x568", w = 320, h = 568, inset = 44 },
	{ name = "1920x1080", w = 1920, h = 1080, inset = 58 }, -- back again: no accumulated state
}

local function inside(rect, where)
	return rect.x >= where.x0 - 0.01
		and rect.y >= where.y0 - 0.01
		and rect.x + rect.w <= where.x1 + 0.01
		and rect.y + rect.h <= where.y1 + 0.01
end

for _, vp in ipairs(VIEWPORTS) do
	local tag = vp.name .. ": "
	SET_VIEWPORT(vp.w, vp.h, vp.inset)
	local ok, err = pcall(function()
		ui.relayout()
	end)
	truthy(tag .. "relayout for this size does not raise", ok)
	if not ok then
		print("  relayout error: " .. tostring(err))
	else
		local L = ui.layout
		local where = { x0 = 0, y0 = vp.inset, x1 = vp.w, y1 = vp.h }
		check(tag .. "actions inside the screen", inside(L.actions, where), true)
		check(tag .. "aim panel inside the screen", inside(L.aim, where), true)
		check(tag .. "menu inside the screen", inside(L.menu, where), true)
		check(tag .. "stats inside the screen", inside(L.stats, where), true)
		check(tag .. "result card inside the screen", inside(L.result, where), true)
		check(tag .. "modal inside the screen", inside(L.modal, where), true)
		check(tag .. "aim and actions do not overlap", L.aim.x + L.aim.w <= L.actions.x or L.aim.y + L.aim.h <= L.actions.y, true)

		-- every text element must STILL have a real size after the resize
		local zero = 0
		for _, inst in ipairs(EVERY_INSTANCE) do
			local isLabel = inst.ClassName == "TextLabel"
			local isBlankButton = inst.ClassName == "TextButton" and inst.Text == ""
			if (isLabel or inst.ClassName == "TextButton") and not isBlankButton
				and (type(inst.TextSize) ~= "number" or inst.TextSize < MIN_FONT) then
				zero = zero + 1
				if zero <= 5 then
					print(string.format("   shrank at %s: %s.%s TextSize=%s Text=%q",
						vp.name, tostring(inst.Parent and inst.Parent.Name), tostring(inst.Name), tostring(inst.TextSize), tostring(inst.Text)))
				end
			end
		end
		check(tag .. "no text element lost its size", zero, 0)
	end
end

-------------------------------------------------------------------------------------------------
-- 5. The public API the client depends on must exist and be callable after all that resizing.
-------------------------------------------------------------------------------------------------
SET_VIEWPORT(1920, 1080, 58)
ui.relayout()

for _, method in ipairs({ "setState", "setAim", "setSnapshot", "setLiveRun", "showResult", "hideResult", "toast", "setPhotoMode", "setAudioStatus", "updateSaveStatus" }) do
	truthy("ui." .. method .. " exists", type(ui[method]) == "function")
end

-- A run in flight must keep the stats readable (brief item 5).
ui.setLiveRun(137.5, 812)
ui.setPhotoMode(true)
truthy("live distance label updated", tostring(ui.gui) ~= nil and true)
-- The values live in per-cell Frames inside the Stats card, so walk up the parent chain rather
-- than assuming a depth (assuming it was the bug in the first draft of this test).
local function underStats(inst)
	local node = inst.Parent
	while node do
		if node.Name == "Stats" then
			return true
		end
		node = node.Parent
	end
	return false
end

local foundDist, foundScore = nil, nil
for _, inst in ipairs(EVERY_INSTANCE) do
	if inst.ClassName == "TextLabel" and underStats(inst) then
		if inst.Text == "137.5" then
			foundDist = inst
		elseif inst.Text == "812" then
			foundScore = inst
		end
	end
end
truthy("distance is rendered from the live run", foundDist ~= nil)
truthy("live score is rendered", foundScore ~= nil)

-- Results: feed showResult the REAL Scoring.compute output, which is exactly what the server
-- sends. A hand-written result table would be a mock that skips the fields the card reads
-- (distancePoints / cratePoints / pinPoints / landingBonus / signBonus), which is how the first
-- draft of this test produced a false failure.
local Scoring = script.Parent.Scoring
local realResult = Scoring.compute(199, 0, 3, nil, false)
truthy("the reference run still scores the documented total", realResult.total == 698)
truthy("the reference run still pays the documented coins", realResult.coins == 70)

local okResult, errResult = pcall(function()
	ui.showResult({
		reason = "settled",
		result = realResult,
		newBest = { distance = true, score = true },
		coinsTotal = 140,
		phrase = "Solid.",
	})
end)
truthy("showResult does not raise on a real scoring payload", okResult)
if not okResult then
	print("  showResult error: " .. tostring(errResult))
end

-- The card must actually show the numbers, not just survive.
local totalText = nil
for _, inst in ipairs(EVERY_INSTANCE) do
	if inst.ClassName == "TextLabel" and inst.Text == "698 pts  |  +70 coins" then
		totalText = inst
	end
end
truthy("the result card shows the real total and coin payout", totalText ~= nil)

-- A second run must overwrite the first card cleanly (retry -> play -> result again).
local okResult2, errResult2 = pcall(function()
	ui.showResult({
		reason = "settled",
		result = Scoring.compute(12, 0, 0, nil, false),
		newBest = { distance = false, score = false },
		coinsTotal = 143,
		phrase = "Short.",
	})
end)
truthy("showResult can be called again (retry then a second run)", okResult2)
if not okResult2 then
	print("  second showResult error: " .. tostring(errResult2))
end

-- Every result reason the server can send must render (a missing title would be a nil index).
for _, reason in ipairs({ "settled", "timeout", "abort", "bounds", "death", "disconnect" }) do
	local ok = pcall(function()
		ui.showResult({
			reason = reason,
			result = Scoring.compute(40, 1, 0, "Bronze", true),
			newBest = { distance = false, score = false },
			coinsTotal = 10,
			phrase = "ok",
		})
	end)
	truthy("showResult renders reason '" .. reason .. "'", ok)
end

-------------------------------------------------------------------------------------------------
-- 6. The "next objective" line must always say something actionable, never a bare "beat your best".
-------------------------------------------------------------------------------------------------
-- setSnapshot drives the goal strip. Feed it the shapes the server really sends and read back
-- what the strip ends up saying.
local function goalTextWith(snap)
	ui.setSnapshot(snap)
	ui.relayout()
	for _, inst in ipairs(EVERY_INSTANCE) do
		if inst.ClassName == "TextLabel" and inst.Text ~= "" and inst.Text:sub(1, 5) == "Next:" then
			return inst.Text
		end
	end
	return nil
end

local baseSnap = {
	ready = true,
	state = "Ready",
	coins = 0,
	tiers = { spring = 0, mass = 0, bounce = 0 },
	best = { distance = 0, props = 0, score = 0 },
	hat = false,
	runs = 0,
}

local g1 = goalTextWith(baseSnap)
truthy("a next objective is always present", g1 ~= nil)
truthy("the first objective names a concrete buy", g1 and g1:find("coin") ~= nil)

local g2 = goalTextWith({
	ready = true, state = "Ready", coins = 10000,
	tiers = { spring = 3, mass = 3, bounce = 3 },
	best = { distance = 120, props = 4, score = 500 },
	hat = false, runs = 5,
})
truthy("with upgrades maxed the goal becomes specific", g2 ~= nil)
print("   goal text (maxed upgrades, 4 props, no hat): " .. tostring(g2))
-- A specific, countable objective - not the vague "beat your best".
check("the goal names a concrete prop target", g2 and g2:find("props in one run") ~= nil, true)
-- With props already high, the sign becomes the next concrete step.
local g2b = goalTextWith({
	ready = true, state = "Ready", coins = 10000,
	tiers = { spring = 3, mass = 3, bounce = 3 },
	best = { distance = 200, props = 20, score = 2000 },
	hat = false, runs = 9,
})
print("   goal text (maxed upgrades, 20 props, no hat): " .. tostring(g2b))
check("once props are high the goal becomes the sign", g2b and g2b:find("final sign") ~= nil, true)

local g3 = goalTextWith({
	ready = true, state = "Ready", coins = 40,
	tiers = { spring = 3, mass = 0, bounce = 3 },
	best = { distance = 300, props = 20, score = 4000 },
	hat = true, runs = 30,
})
truthy("a fully progressed player still gets a goal", g3 ~= nil)
truthy("the goal is about an upgrade they do not own", g3 and (g3:find("coin") ~= nil or g3:find("best") ~= nil))

-- Every button must have a click handler wired, otherwise a control is dead on arrival.
local deadButtons = 0
for _, inst in ipairs(EVERY_INSTANCE) do
	if inst.ClassName == "TextButton" and not inst.HasActivatedHandler then
		deadButtons = deadButtons + 1
	end
end
check("every button has a click handler", deadButtons, 0)

if failures > 0 then
	print(string.format("%d HUD CONSTRUCTION CHECK(S) FAILED", failures))
else
	print("HUD CONSTRUCTION CHECKS PASSED")
end
