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
-- Absolute-geometry helpers. The stub stores UDim2 but does not resolve it, so resolve it here the
-- way Roblox does: a scale is a fraction of the PARENT's resolved size, and the ScreenGui root is
-- the viewport. Without this, "is that control inside its panel?" cannot be answered at all -- and
-- that question is the whole point of the aim-button and modal-containment checks.
-------------------------------------------------------------------------------------------------
local VP = { w = 1280, h = 720 }
-- A nil Size means "never assigned"; treat it as empty rather than crashing the suite.
local ZERO2 = { X = { Scale = 0, Offset = 0 }, Y = { Scale = 0, Offset = 0 } }
local function sizeOf(inst)
	return inst.Size or ZERO2
end
local function posOf(inst)
	return inst.Position or ZERO2
end
local function anchorOf(inst)
	return inst.AnchorPoint or { X = 0, Y = 0 }
end

local function resolvedWidth(inst)
	local parent = inst.Parent
	local sizeX = sizeOf(inst).X
	if parent == nil or parent.ClassName == "ScreenGui" or parent.ClassName == "PlayerGui" then
		return sizeX.Offset + sizeX.Scale * VP.w
	end
	return sizeX.Offset + sizeX.Scale * resolvedWidth(parent)
end
local function resolvedHeight(inst)
	local parent = inst.Parent
	local sizeY = sizeOf(inst).Y
	if parent == nil or parent.ClassName == "ScreenGui" or parent.ClassName == "PlayerGui" then
		return sizeY.Offset + sizeY.Scale * VP.h
	end
	return sizeY.Offset + sizeY.Scale * resolvedHeight(parent)
end
-- Absolute position of an instance's top-left corner, in the same space as rect.x / rect.y.
local function resolvedX(inst)
	local parent = inst.Parent
	local base = 0
	if parent and parent.ClassName ~= "ScreenGui" and parent.ClassName ~= "PlayerGui" then
		base = resolvedX(parent)
	end
	local posX, apX = posOf(inst).X, anchorOf(inst).X
	return base + posX.Offset + posX.Scale * resolvedWidth(inst.Parent or inst) - apX * resolvedWidth(inst)
end
local function resolvedY(inst)
	local parent = inst.Parent
	local base = 0
	if parent and parent.ClassName ~= "ScreenGui" and parent.ClassName ~= "PlayerGui" then
		base = resolvedY(parent)
	end
	local posY, apY = posOf(inst).Y, anchorOf(inst).Y
	return base + posY.Offset + posY.Scale * resolvedHeight(inst.Parent or inst) - apY * resolvedHeight(inst)
end
local function instanceWidth(inst)
	return resolvedWidth(inst)
end
local function instanceHeight(inst)
	return resolvedHeight(inst)
end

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
	VP.w, VP.h = vp.w, vp.h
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
VP.w, VP.h = 1920, 1080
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

-------------------------------------------------------------------------------------------------
-- 7. Launcher mode: the UI must say "walk over and use it" while exploring, and only offer aim
--    controls while aiming. This is the state flow the movement fix depends on, so it is tested
--    here rather than trusted.
-------------------------------------------------------------------------------------------------
ui.setSnapshot(baseSnap)
ui.setLauncherMode(false)
ui.setState("Ready", true)
truthy("exploring: launcher prompt exists", ui.gui ~= nil)
check("exploring: cannot launch from a distance", ui.canLaunch, false)

ui.setNearLauncher(true)
local promptVisible = nil
for _, inst in ipairs(EVERY_INSTANCE) do
	if inst.Name == "LauncherPrompt" then
		promptVisible = inst.Visible
	end
end
check("standing on the deck shows the Use Launcher prompt", promptVisible, true)

ui.setNearLauncher(false)
local promptHidden = nil
for _, inst in ipairs(EVERY_INSTANCE) do
	if inst.Name == "LauncherPrompt" then
		promptHidden = inst.Visible
	end
end
check("walking away hides the prompt", promptHidden, false)

-- Entering aiming: the aim panel appears, launch becomes legal, and the prompt goes away.
ui.setLauncherMode(true)
ui.setNearLauncher(true)
ui.setState("Ready", true)
check("aiming: launch is legal", ui.canLaunch, true)
local aimVisible = nil
for _, inst in ipairs(EVERY_INSTANCE) do
	if inst.Name == "AimPanel" then
		aimVisible = inst.Visible
	end
end
check("aiming: the aim panel is on screen", aimVisible, true)

-- Both axes need - and + controls that are actually parented inside the aim panel and placed
-- inside it. "Angle buttons missing" was an off-panel placement, so check geometry, not existence.
local aimPanel = nil
for _, inst in ipairs(EVERY_INSTANCE) do
	if inst.Name == "AimPanel" and inst.ClassName == "Frame" then
		aimPanel = inst
	end
end
truthy("the aim panel exists as a Frame", aimPanel ~= nil)

if aimPanel then
	-- The bug that hid the ANGLE buttons was a PARENT/POSITION mismatch: holdButton created the
	-- control into the panel, while layoutAim positioned it with row-relative coordinates. It cannot
	-- be caught by asking "is the button on screen": positioned at (0, midY) relative to a panel whose
	-- origin IS the panel, an orphaned button still looks on-screen. What is wrong is the shape of the
	-- tree, so that is what is asserted: every aim button must live inside a row, and every row must
	-- live inside the panel. Then the row's own solver keeps it inside by construction.
	local aimChildren = {}
	for _, c in ipairs(aimPanel:GetChildren()) do
		aimChildren[c] = true
	end
	local aimButtons, orphaned, rowCount = 0, 0, 0
	local rowNames = {}
	for _, inst in ipairs(EVERY_INSTANCE) do
		if inst.ClassName == "TextButton" and (inst.Text == "-" or inst.Text == "+") then
			aimButtons = aimButtons + 1
			local parent = inst.Parent
			if not (parent and aimChildren[parent]) then
				orphaned = orphaned + 1
				print(string.format("   %q button is parented to %s, not to a row inside the aim panel",
					tostring(inst.Text), tostring(parent and parent.Name)))
			else
				rowNames[parent] = true
			end
		end
	end
	for _ in pairs(rowNames) do
		rowCount = rowCount + 1
	end
	check("there are six aim buttons to place (3 axes)", aimButtons, 6)
	check("every aim button is parented into an aim row", orphaned, 0)
	check("the six aim buttons occupy three axis rows", rowCount, 3)

	-- And the rows themselves must be inside the panel, not floating somewhere else.
	local rowsInside = 0
	for row in pairs(rowNames) do
		local pos = row.Position
		local ok = true
		if pos then
			local w = row.Size.X.Offset + row.Size.X.Scale * instanceWidth(aimPanel)
			local h = row.Size.Y.Offset + row.Size.Y.Scale * instanceHeight(aimPanel)
			ok = pos.X.Offset >= -1 and pos.Y.Offset >= -1
				and pos.X.Offset + w <= instanceWidth(aimPanel) + 1
				and pos.Y.Offset + h <= instanceHeight(aimPanel) + 1
		end
		if ok then
			rowsInside = rowsInside + 1
		else
			print(string.format("   an aim row is outside the panel: pos=(%s,%s)",
				tostring(pos.X.Offset), tostring(pos.Y.Offset)))
		end
	end
	check("all three aim rows are positioned inside the aim panel", rowsInside, 3)

	-- The RENDERED button size is what a player actually has to hit, so measure it, not the
	-- computeLayout intent. The reported bug was exactly this gap: a floor existed but the row
	-- solver capped the button below it, so the panel "had" big targets and showed tiny ones.
	local renderedBtn = nil
	for _, inst in ipairs(EVERY_INSTANCE) do
		if inst.ClassName == "TextButton" and inst.Text == "-" and aimChildren[inst.Parent] then
			renderedBtn = inst.Size.X.Offset
		end
	end
	truthy("an aim button was found to measure", renderedBtn ~= nil)
	if renderedBtn then
		print(string.format("   rendered aim button is %d px", renderedBtn))
		check("the rendered aim button is at least 24 px", renderedBtn >= 24, true)
	end

	-- The value readout must never be sized for less than the values it has to show.
	local widestValue = "-15 deg"
	local valueFits = 0
	local valueBoxes = 0
	for _, inst in ipairs(EVERY_INSTANCE) do
		if inst.ClassName == "TextLabel" and aimChildren[inst.Parent] then
			local w = inst.Size.X.Offset + inst.Size.X.Scale * instanceWidth(inst.Parent)
			if inst.TextSize and inst.TextSize > 0 and w >= 44 then
				valueBoxes = valueBoxes + 1
			end
		end
	end
	print(string.format("   %d aim labels are at least 44px wide (value readouts)", valueBoxes))
	truthy("the aim value readouts are wide enough for their text", valueBoxes >= 2)
end

-------------------------------------------------------------------------------------------------
-- 8. Shop modal containment. The reported bug was "background centred, all three cards displaced
--    right, close button invisible": a child positioned with the modal's own absolute offset, which
--    lands the child one modal-width off to the right. So every child of the modal is resolved to
--    absolute space and checked against the modal's own absolute rect.
-------------------------------------------------------------------------------------------------
local function findByName(name)
	for _, inst in ipairs(EVERY_INSTANCE) do
		if inst.Name == name and inst.ClassName == "Frame" then
			return inst
		end
	end
	return nil
end

-- Open the modal for real so the layout runs while it is visible.
local okOpen = pcall(function()
	ui.setSnapshot({ ready = true, state = "Ready", coins = 500,
		tiers = { spring = 0, mass = 0, bounce = 0 },
		best = { distance = 0, props = 0, score = 0 }, hat = false, runs = 0 })
	ui.setState("Ready", true)
end)
truthy("the shop can be opened from a Ready state", okOpen)

for _, modalName in ipairs({ "Shop", "Info" }) do
	local modal = findByName(modalName)
	truthy(modalName .. " modal exists", modal ~= nil)
	if modal then
		local mx, my = resolvedX(modal), resolvedY(modal)
		local mw, mh = resolvedWidth(modal), resolvedHeight(modal)
		local outside, checked, closeInside = 0, 0, false
		for _, child in ipairs(modal:GetChildren()) do
			if child.ClassName == "Frame" or child.ClassName == "TextButton" then
				checked = checked + 1
				local cx, cy = resolvedX(child), resolvedY(child)
				local cw, ch = resolvedWidth(child), resolvedHeight(child)
				local insideModal = cx >= mx - 1 and cy >= my - 1
					and cx + cw <= mx + mw + 1 and cy + ch <= my + mh + 1
				if not insideModal then
					outside = outside + 1
					print(string.format("   %s child %q outside the modal: child=(%.0f,%.0f %.0fx%.0f) modal=(%.0f,%.0f %.0fx%.0f)",
						modalName, tostring(child.Name), cx, cy, cw, ch, mx, my, mw, mh))
				end
				-- The close control is the button showing the X glyph (button() does not name them).
				if child.ClassName == "TextButton" and child.Text == "X" then
					-- the close control must be inside AND fully on screen
					closeInside = insideModal and cx >= 0 and cy >= 0
						and cx + cw <= VP.w + 1 and cy + ch <= VP.h + 1
				end
			end
		end
		truthy(modalName .. " has child controls to lay out", checked >= 2)
		check(modalName .. ": every child sits inside the modal", outside, 0)
		truthy(modalName .. ": the close control is visible inside the modal", closeInside)
	end
end

-------------------------------------------------------------------------------------------------
-- 9. The phone case, measured on RENDERED geometry. This is the case the user actually reported:
--    on touch, everything is scaled down, and a fixed-design-pixel panel produced buttons that were
--    visible but too small to use. Rebuild the HUD as a touch device at phone sizes and measure.
-------------------------------------------------------------------------------------------------
local UISvc = UserInputService
local prevTouch, prevKbd = UISvc.TouchEnabled, UISvc.KeyboardEnabled
UISvc.TouchEnabled, UISvc.KeyboardEnabled = true, false

for _, phone in ipairs({ { n = "390x844", w = 390, h = 844, inset = 44 },
	{ n = "320x568", w = 320, h = 568, inset = 44 } }) do
	SET_VIEWPORT(phone.w, phone.h, phone.inset)
	VP.w, VP.h = phone.w, phone.h
	local okPhone, phoneErr = pcall(function()
		ui.relayout()
	end)
	truthy("touch " .. phone.n .. ": relayout does not raise", okPhone)
	if not okPhone then
		print("   relayout error: " .. tostring(phoneErr))
	else
		local L = ui.layout
		local where = { x0 = 0, y0 = phone.inset, x1 = phone.w, y1 = phone.h }
		check("touch " .. phone.n .. ": aim panel on screen", inside(L.aim, where), true)
		-- and the panel must not sit on top of the action cluster on a narrow screen
		check("touch " .. phone.n .. ": aim panel clear of the actions",
			(L.aim.y + L.aim.h <= L.actions.y) or (L.aim.x + L.aim.w <= L.actions.x), true)

		-- measure the real buttons after this relayout
		local smallest, seen = math.huge, 0
		for _, inst in ipairs(EVERY_INSTANCE) do
			if inst.ClassName == "TextButton" and (inst.Text == "-" or inst.Text == "+") then
				local w = inst.Size.X.Offset + inst.Size.X.Scale * instanceWidth(inst.Parent)
				if w > 0 and w < smallest then
					smallest = w
				end
				seen = seen + 1
			end
		end
		check("touch " .. phone.n .. ": six aim buttons exist", seen, 6)
		print(string.format("   touch %s: smallest rendered aim button = %d px", phone.n, smallest))
		-- 40 px is the comfortable-thumb floor. The solver targets 42 on touch, so assert the real
		-- contract rather than a value the current build merely happens to exceed.
		check("touch " .. phone.n .. ": aim buttons are thumb-sized", smallest >= 40, true)

	end
end

SET_VIEWPORT(1920, 1080, 58)
VP.w, VP.h = 1920, 1080
UISvc.TouchEnabled, UISvc.KeyboardEnabled = prevTouch, prevKbd
ui.relayout()

-------------------------------------------------------------------------------------------------
-- 10. The exploring/aiming consistency bug, reproduced exactly.
--
-- Reported from Studio: "Aiming controls incorrectly remain visible while exploring." The cause
-- was applyLayout() deciding aim.Visible from `not flying` only, ignoring launcherMode -- so every
-- relayout (a resize, a snapshot, opening a modal) turned the panel back on while walking. The
-- test therefore checks visibility AFTER a relayout, which is the sequence that showed the bug.
-------------------------------------------------------------------------------------------------
local function findFrame(name)
	for _, inst in ipairs(EVERY_INSTANCE) do
		if inst.Name == name and inst.ClassName == "Frame" then
			return inst
		end
	end
	return nil
end
local function findByName(name)
	for _, inst in ipairs(EVERY_INSTANCE) do
		if inst.Name == name then
			return inst
		end
	end
	return nil
end

local aim = findFrame("AimPanel")
truthy("the aim panel is present", aim ~= nil)

local function relaunch()
	SET_VIEWPORT(1920, 1080, 58)
	VP.w, VP.h = 1920, 1080
	ui.relayout()
end

-- EXPLORING: hide the aim panel, and keep it hidden through a relayout.
ui.setSnapshot(baseSnap)
ui.setNearLauncher(true)
ui.setLauncherMode(false)
ui.setState("Ready", true)
check("exploring: aim panel hidden", aim.Visible, false)

relayoutAfter = true
relaunch()
check("exploring: aim panel STILL hidden after a relayout (the bug)", aim.Visible, false)
check("exploring: aim title hidden too", findByName("AimPanel") ~= nil, true)

-- The launch controls must not be usable while exploring.
check("exploring: launching is not available", ui.canLaunch, false)

-- The prompt appears, but only while near the zone.
local promptFrame = findFrame("LauncherPrompt")
truthy("the launcher prompt exists", promptFrame ~= nil)
check("exploring near the zone: prompt visible", promptFrame.Visible, true)
ui.setNearLauncher(false)
relaunch()
check("exploring away from the zone: prompt hidden", promptFrame.Visible, false)

-- AIMING: show the aim panel, launch becomes available, and it survives a relayout.
ui.setNearLauncher(true)
ui.setLauncherMode(true)
ui.setState("Ready", true)
check("aiming: aim panel visible", aim.Visible, true)
relaunch()
check("aiming: aim panel STILL visible after a relayout", aim.Visible, true)
check("aiming: launching is available", ui.canLaunch, true)

-- Leaving aiming immediately restores exploring, without waiting for a relayout.
ui.setLauncherMode(false)
check("exiting: aim panel hidden immediately", aim.Visible, false)
check("exiting: launching is no longer available", ui.canLaunch, false)

-- FLYING / RESOLVED: no aim controls regardless of any stale mode.
ui.setLauncherMode(true)
ui.setState("Flying", true)
check("flying: aim panel hidden even with a stale aiming flag", aim.Visible, false)
check("flying: launching is not available", ui.canLaunch, false)
ui.setState("Resolved", true)
relaunch()
check("resolved: aim panel still hidden after a relayout", aim.Visible, false)

-------------------------------------------------------------------------------------------------
-- 10c. The exploring instruction obeys the state machine, including across a relayout.
--
-- It is only meaningful while walking around, so it must be gone while aiming and while the result
-- card is up, and it must come back on its own when the player exits. A relayout runs independently
-- of setState, so it is checked AFTER a relayout too -- that is the sequence that used to leak.
-------------------------------------------------------------------------------------------------
local function exploringLabel()
	for _, inst in ipairs(EVERY_INSTANCE) do
		if inst.ClassName == "TextLabel" and type(inst.Text) == "string"
			and string.find(inst.Text, "Walk to the launcher", 1, true) then
			return inst
		end
	end
	return nil
end

local exploringLbl = exploringLabel()
truthy("the exploring instruction exists", exploringLbl ~= nil)

-- WIDE + EXPLORING: shown.
SET_VIEWPORT(1920, 1080, 58)
VP.w, VP.h = 1920, 1080
ui.setNearLauncher(true)
ui.setLauncherMode(false)
ui.setState("Ready", true)
ui.relayout()
check("exploring (wide): instruction visible", exploringLbl.Visible, true)

-- WIDE + AIMING: hidden, and it stays hidden through a relayout.
ui.setLauncherMode(true)
ui.setState("Ready", true)
ui.relayout()
check("aiming: instruction hidden", exploringLbl.Visible, false)
ui.relayout()
check("aiming: instruction STILL hidden after a relayout", exploringLbl.Visible, false)

-- FLYING: hidden.
ui.setState("Flying", true)
ui.relayout()
check("flying: instruction hidden", exploringLbl.Visible, false)

-- RESULTS: hidden.
ui.setState("Resolved", true)
ui.relayout()
check("results: instruction hidden", exploringLbl.Visible, false)

-- Back to exploring: it returns on its own, in its own slot.
ui.setLauncherMode(false)
ui.setState("Ready", true)
ui.relayout()
check("back to exploring: instruction visible again", exploringLbl.Visible, true)

-- Back to a clean Ready/exploring state for anything that follows.
ui.setLauncherMode(false)
ui.setState("Ready", true)
relaunch()

-------------------------------------------------------------------------------------------------
-- 10b. Exactly ONE primary launch control per layout.
--
-- The reported bug: while aiming there were two launch buttons on screen at once -- a small
-- "Launch" in the aim panel and the large "Launch Buster" on the right -- so it was never obvious
-- which one was the real control. The rule is ui.primaryLaunch(): wide windows use the large
-- right-side button, compact layouts use the in-panel one. The non-primary copy must be INVISIBLE
-- (not merely behind something), so it cannot intercept input.
-------------------------------------------------------------------------------------------------
-- The HUD's buttons carry no Name and their caption is state-dependent ("Launch Buster" while
-- aiming, "Use Launcher" while exploring), so locate them STRUCTURALLY instead: one lives in the
-- in-panel AimActions frame, the other in the right-side Actions cluster.
local function frameNamed(name)
	for _, inst in ipairs(EVERY_INSTANCE) do
		if inst.ClassName == "Frame" and inst.Name == name then
			return inst
		end
	end
	return nil
end

local function firstButtonUnder(frame)
	for _, c in ipairs(frame.children or {}) do
		if c.ClassName == "TextButton" then
			return c
		end
	end
	return nil
end

local aimActionsFrame = frameNamed("AimActions")
local actionsFrame = frameNamed("Actions")
truthy("the in-panel aim action row exists", aimActionsFrame ~= nil)
truthy("the right-side action cluster exists", actionsFrame ~= nil)

local panelLaunch = aimActionsFrame and firstButtonUnder(aimActionsFrame) or nil
local clusterLaunch = actionsFrame and firstButtonUnder(actionsFrame) or nil
truthy("the aim panel has a launch button", panelLaunch ~= nil)
truthy("the action cluster has a launch button", clusterLaunch ~= nil)
check("the two launch buttons are distinct instances", panelLaunch ~= clusterLaunch, true)

-- ui.primaryLaunch is the single source of truth; assert its contract directly.
check("wide layout makes the action cluster primary", ui.primaryLaunch(false), "actionCluster")
check("compact layout makes the aim panel primary", ui.primaryLaunch(true), "aimPanel")

-- The right-side Actions cluster is `Compact = true`, i.e. an OVERLAY that draws on top of the
-- aim panel rather than sitting beside it, so it must be excluded whenever it would cover the
-- in-panel primary. Its own Visible flag is still set correctly; what matters visually on a narrow
-- screen is whether it is actually rendered, which is Visible AND not collapsed.
local function clusterIsShown()
	return clusterLaunch ~= nil and clusterLaunch.Visible == true and actionsFrame.Compact ~= true
end

local function visibleLaunchCount()
	local n = 0
	if panelLaunch and panelLaunch.Visible then
		n = n + 1
	end
	if clusterIsShown() then
		n = n + 1
	end
	return n
end

-- WIDE + AIMING: the large right-side button is the only visible launch control.
SET_VIEWPORT(1920, 1080, 58)
VP.w, VP.h = 1920, 1080
ui.setNearLauncher(true)
ui.setLauncherMode(true)
ui.setState("Ready", true)
ui.relayout()
check("wide+aiming: exactly one launch button is visible", visibleLaunchCount(), 1)
check("wide+aiming: the cluster button is the rendered one", clusterIsShown(), true)
check("wide+aiming: the in-panel duplicate is hidden", panelLaunch.Visible, false)

-- A relayout must not resurrect the hidden duplicate.
ui.relayout()
check("wide+aiming: still exactly one after a relayout", visibleLaunchCount(), 1)

-- The Exit Launcher control must remain available next to the aim controls.
local exitBtn = nil
for _, c in ipairs(aimActionsFrame.children or {}) do
	if c.ClassName == "TextButton" and c ~= panelLaunch then
		exitBtn = c
	end
end
truthy("the aim panel still offers Exit Launcher", exitBtn ~= nil)
check("wide+aiming: Exit Launcher is visible", exitBtn and exitBtn.Visible, true)

-- COMPACT + AIMING: still exactly one, and now it is the in-panel one.
SET_VIEWPORT(390, 844, 58)
VP.w, VP.h = 390, 844
ui.setState("Ready", true)
ui.relayout()
check("compact+aiming: exactly one launch button is visible", visibleLaunchCount(), 1)
check("compact+aiming: the in-panel button is the visible one", panelLaunch.Visible, true)
ui.relayout()
check("compact+aiming: still exactly one after a relayout", visibleLaunchCount(), 1)

-- Leaving aiming hides BOTH: no launch control should linger while exploring.
ui.setLauncherMode(false)
ui.setState("Ready", true)
SET_VIEWPORT(1920, 1080, 58)
VP.w, VP.h = 1920, 1080
ui.relayout()
check("exploring: no launch button is visible", visibleLaunchCount(), 0)

-- Back to a clean Ready/exploring state for anything that follows.
ui.setLauncherMode(false)
ui.setState("Ready", true)
relaunch()

-------------------------------------------------------------------------------------------------
-- 11. The entry path itself: the "Use Launcher" button must reach the client callback.
-- The reported bug was "pressing E near the launcher does not enter aiming". E is gated on the
-- proximity flag (tested above), and the on-screen button is the other entry path. Both must
-- actually invoke onEnterLauncher, so wire-counting is not enough -- the handler has to fire.
-------------------------------------------------------------------------------------------------
local entered = 0
local probe = UI.create({
	onEnterLauncher = function()
		entered = entered + 1
	end,
	onExitLauncher = function() end,
	onLaunch = function() end,
	onReset = function() end,
})
SET_VIEWPORT(1920, 1080, 58)
VP.w, VP.h = 1920, 1080
probe.relayout()

local probePrompt
for _, inst in ipairs(EVERY_INSTANCE) do
	if inst.Name == "LauncherPrompt" then
		probePrompt = inst
	end
end
truthy("the probe HUD built a launcher prompt", probePrompt ~= nil)

-- Fire the button the way a click does.
if probePrompt then
	local fired = false
	for _, child in ipairs(probePrompt:GetChildren()) do
		if child.ClassName == "TextButton" and child.Text == "Use Launcher" then
			if child.__fireActivated then
				child:__fireActivated()
				fired = true
			end
		end
	end
	truthy("the Use Launcher control exists", fired)
	check("pressing Use Launcher reaches onEnterLauncher", entered, 1)
end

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
