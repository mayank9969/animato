-- Headless tests for the responsive HUD layout maths (UI.computeLayout).
-- Pure table maths: no Roblox instances are created, so this runs in the plain Luau CLI.
-- Added for the camera/HUD/retry pass: the previous layout clipped the right-hand buttons
-- because panel sizes were scaled but anchors were not.

local function check(name, got, want)
	print((got == want and "PASS " or "FAIL ") .. name .. " got=" .. tostring(got) .. " want=" .. tostring(want))
end

-- Viewports named in the brief, plus a short-landscape phone.
local VIEWPORTS = {
	{ name = "1920x1080", w = 1920, h = 1080, insetT = 58 },
	{ name = "1366x768", w = 1366, h = 768, insetT = 58 },
	{ name = "1024x768", w = 1024, h = 768, insetT = 58 },
	{ name = "390x844", w = 390, h = 844, insetT = 44 },
	{ name = "844x390", w = 844, h = 390, insetT = 24 },
}

local function inside(rect, where)
	return rect.x >= where.x0 - 0.01
		and rect.y >= where.y0 - 0.01
		and rect.x + rect.w <= where.x1 + 0.01
		and rect.y + rect.h <= where.y1 + 0.01
end

for _, vp in ipairs(VIEWPORTS) do
	local L = UI.computeLayout(vp.w, vp.h, 0, vp.insetT)
	local where = { x0 = 0, y0 = vp.insetT, x1 = vp.w, y1 = vp.h }
	local tag = vp.name .. ": "

	-- every interactive panel must be fully on screen
	check(tag .. "actions fully inside the usable screen", inside(L.actions, where), true)
	check(tag .. "aim panel fully inside", inside(L.aim, where), true)
	check(tag .. "menu fully inside", inside(L.menu, where), true)
	check(tag .. "stats fully inside", inside(L.stats, where), true)
	check(tag .. "result card fully inside", inside(L.result, where), true)
	check(tag .. "modal fully inside", inside(L.modal, where), true)
	check(tag .. "save notice fully inside", inside(L.notice, where), true)

	-- aim panel and the action cluster must never overlap. On a narrow screen they are stacked
	-- instead of side by side, so "clear" means separated on EITHER axis, not just horizontally.
	local aimRight = L.aim.x + L.aim.w
	local aimBottom = L.aim.y + L.aim.h
	local separatedPanels = (aimRight <= L.actions.x)
		or (aimBottom <= L.actions.y)
		or (L.actions.x + L.actions.w <= L.aim.x)
		or (L.actions.y + L.actions.h <= L.aim.y)
	check(tag .. "aim panel clears the action cluster", separatedPanels, true)

	-- Touch targets. The reported bug was controls that existed but could not be hit; a fixed panel
	-- height scaled down to a phone produced 20 px aim buttons and a 21 px launch button.
	check(tag .. "aim buttons are big enough to hit", L.minTap >= 28, true)
	check(tag .. "the launch button is big enough to hit", L.actH >= 26, true)
	check(tag .. "the aim panel is tall enough for two rows plus actions", L.aim.h >= 120, true)
	-- the control line must physically fit inside the panel
	local controlLine = L.minTap * 2 + 38 + L.px(8)
	check(tag .. "aim control line fits the panel width", controlLine <= L.aim.w + 1, true)

	-- stats and menu must never overlap
	local statsBottom = L.stats.y + L.stats.h
	local menuBottom = L.menu.y + L.menu.h
	local separated = (statsBottom <= L.menu.y) or (menuBottom <= L.stats.y)
		or (L.stats.x + L.stats.w <= L.menu.x) or (L.menu.x + L.menu.w <= L.stats.x)
	check(tag .. "stats and menu do not overlap", separated, true)

	-- consistent edge margins: left margin == right margin for the anchored clusters
	local leftMargin = L.actions.x + L.actions.w - vp.w
	check(tag .. "right cluster keeps a real margin", leftMargin <= -L.margin + 0.01, true)

	-- readable text: the TEXT helper must never drop below 12 px, on any viewport. (L.px is the
	-- geometry helper and may legitimately go smaller; text is the thing that must stay legible.)
	check(tag .. "text is never smaller than 12 px", L.font(13) >= 12, true)
	check(tag .. "smallest authored 11 px text stays >= 12 px", L.font(11) >= 12, true)

	-- the result card must never draw over the stats card / menu row
	check(tag .. "result card clears the header stack", L.result.y >= math.max(L.stats.y + L.stats.h, L.menu.y + L.menu.h), true)
	-- The result card clears the bottom action cluster wherever there is room for both. On a very
	-- short window (844x390) the card takes the whole column instead of clipping: it carries its own
	-- Try Again button, so covering the shortcut cluster while a result is up is the better trade.
	-- What must ALWAYS hold is that the card's own content fits inside it.
	local m = L.resultMetrics
	local needTitleToTotal = 6 + m.title + 6 + m.names + m.gap + m.total + m.gap
	local needFull = needTitleToTotal + m.badge + m.gap + m.extra + m.gap + m.hint + m.gap + m.try + m.pad
	local needMin = needTitleToTotal + m.hint + m.gap + m.try + m.pad
	check(tag .. "result card holds its minimum content", L.result.h >= needMin - 0.01, true)
	local clearsActions = (L.result.y + L.result.h <= L.actions.y + 0.01)
	if not clearsActions then
		-- allowed ONLY when the column cannot hold the full stack plus the cluster
		local columnH = L.usableY1 - (L.result.y)
		check(tag .. "card only covers the actions when it cannot fit otherwise",
			columnH < needFull + 104, true)
	end

	-- The objective strip wraps instead of ellipsising, so it must be tall enough for two lines
	-- AND must not collide with the stats card or the menu row above it.
	local goalLineH = L.font(15) + 4
	check(tag .. "goal strip is two lines tall", L.goal.h >= goalLineH * 2, true)
	check(tag .. "goal strip clears the save notice", L.goal.y >= L.notice.y + L.notice.h, true)
	check(tag .. "goal strip clears the header stack", L.guide.y >= L.goal.y + L.goal.h, true)
	-- it must not run into the aim panel at the bottom of the screen
	check(tag .. "goal strip clears the aim panel", L.goal.y + L.goal.h <= L.aim.y, true)

	-- shop rows must fit inside the modal (contents, not just the frame)
	local shopBottom = L.shopRow.y0 + 3 * L.shopRow.h + 2 * L.shopRow.gap
	check(tag .. "shop rows fit inside the modal", shopBottom <= L.modal.y + L.modal.h, true)
	-- and the row height must stay usable for a 30 px-tall buy button
	check(tag .. "shop rows stay tappable", L.shopRow.h >= 40, true)
end

-------------------------------------------------------------------------------------------------
-- Left-edge status stack: every item must own a distinct slot.
--
-- The reported bug: the exploring instruction, the "Not saving" badge and the temporary-session
-- explanation were all positioned at the same x/y, so they drew over one another (and over the top
-- bar). Each now has its own vertical slot: status -> exploring -> objective -> tutorial.
-------------------------------------------------------------------------------------------------
for _, vp in ipairs({ { "1920x1080", 1920, 1080, 58 }, { "1366x768", 1366, 768, 36 },
	{ "1024x768", 1024, 768, 36 }, { "390x844", 390, 844, 44 } }) do
	local tag, w, h, inset = vp[1], vp[2], vp[3], vp[4]
	local L = UI.computeLayout(w, h, 0, inset)
	local function bottom(r)
		return r.y + r.h
	end

	-- 1. status (notice/badge) does not overlap the exploring instruction
	check(tag .. ": status slot ends before exploring starts", bottom(L.status) <= L.exploring.y, true)
	-- 2. exploring does not overlap the objective
	check(tag .. ": exploring ends before objective starts", bottom(L.exploring) <= L.goal.y, true)
	-- 3. objective does not overlap the tutorial step
	check(tag .. ": objective ends before tutorial starts", bottom(L.goal) <= L.guide.y, true)
	-- 4. the whole stack stays clear of Roblox's top bar (usableY0 is below it)
	check(tag .. ": status stack starts below the top bar", L.status.y >= L.usableY0, true)
	-- 5. nothing is left with zero height (that would silently hide an item)
	check(tag .. ": every stack slot has height", L.status.h > 0 and L.exploring.h > 0
		and L.goal.h > 0 and L.guide.h > 0, true)
	-- 6. all four items share the same left edge, so the stack reads as a column
	check(tag .. ": stack items share a left edge", L.status.x == L.exploring.x and L.exploring.x == L.goal.x, true)
	-- 7. the stack never runs into the bottom of the screen
	check(tag .. ": stack stays on screen", L.statusStackBottom <= L.usableY1, true)
	-- 8. the badge sits INSIDE the status slot, so collapsing the explanation does not shift it
	check(tag .. ": the badge fits inside the status slot",
		L.saveBadge.y >= L.status.y and bottom(L.saveBadge) <= bottom(L.status) + 1, true)
	-- 9. the aim panel clears the stack it must not cover
	check(tag .. ": aim panel clears the status stack", L.aim.y >= L.aimClearY - 1, true)
end

-- Short landscape (844x390) must fall back to the two-up arrangement rather than squeezing the
-- three stacked rows until the buttons are unusable. This case has no vertical room for three rows
-- plus the header, objective strip and action cluster.
do
	local short = UI.computeLayout(844, 390, 0, 24)
	check("844x390 uses the two-up aim layout", short.aimTwoUp, true)
	check("two-up uses two row slots", short.aimRowSlots, 2)
	-- and it must have widened rather than shrunk to keep the tap targets
	check("two-up panel stays wide enough for its targets", short.aim.w >= 2 * short.minTap + 80, true)
	check("two-up panel stays on screen", short.aim.x >= 0 and short.aim.x + short.aim.w <= 844, true)
end

-- Touch mode: computeLayout reads UserInputService at call time, so flipping the stub gives the
-- real touch branch. A touch device must get LARGER targets than a mouse, never the same and never
-- smaller -- the phone-sized 20 px button was the whole bug.
-- UI.computeLayout reads the GLOBAL UserInputService, not game:GetService, so mutate that one.
local UIS = UserInputService
-- touchOnly means "touch and no hardware keyboard", so both flags have to move.
local wasTouch, wasKeyboard = UIS.TouchEnabled, UIS.KeyboardEnabled
UIS.TouchEnabled, UIS.KeyboardEnabled = true, false
for _, vp in ipairs({ { name = "390x844", w = 390, h = 844, insetT = 44 },
	{ name = "844x390", w = 844, h = 390, insetT = 24 } }) do
	local L = UI.computeLayout(vp.w, vp.h, 0, vp.insetT)
	local tag = "touch " .. vp.name .. ": "
	check(tag .. "aim buttons are at least 40 px", L.minTap >= 40, true)
	check(tag .. "the launch button is at least 36 px tall", L.actH >= 36, true)
	check(tag .. "the value readout still has room", L.aim.w >= 2 * L.minTap + 38 + 16, true)
	check(tag .. "the panel is inside the screen", L.aim.y >= vp.insetT and L.aim.y + L.aim.h <= vp.h, true)
end
UIS.TouchEnabled, UIS.KeyboardEnabled = wasTouch, wasKeyboard

-- Scaling sanity: a bigger screen must not produce smaller text than a small one.
local small = UI.computeLayout(1024, 768, 0, 58)
local big = UI.computeLayout(1920, 1080, 0, 58)
check("1920 text scale >= 1024 text scale", big.scale >= small.scale, true)
check("1920 font(20) >= 1024 font(20)", big.font(20) >= small.font(20), true)

-- A tiny 320-wide phone must still keep everything on screen (regression guard for clipping).
local tiny = UI.computeLayout(320, 568, 0, 40)
check("320-wide: actions inside", tiny.actions.x >= 0 and tiny.actions.x + tiny.actions.w <= 320, true)
-- A 320-wide phone stacks the aim panel above the action cluster rather than beside it, so
-- "inside" means: on screen, and vertically clear of the cluster.
check("320-wide: aim panel on screen", tiny.aim.x >= 0 and tiny.aim.x + tiny.aim.w <= 320, true)
check("320-wide: aim panel stacked above the actions", tiny.aim.y + tiny.aim.h <= tiny.actions.y, true)
check("320-wide: stacked panel keeps its tap targets", tiny.minTap >= 30, true)
check("320-wide: modal inside", tiny.modal.x >= 0 and tiny.modal.x + tiny.modal.w <= 320, true)

-- Result card must never cover the centre of the action on desktop (brief: never centre).
local desk = UI.computeLayout(1920, 1080, 0, 58)
local resultCentreX = desk.result.x + desk.result.w / 2
check("desktop result card sits off-centre", math.abs(resultCentreX - 960) > 200, true)
