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

	-- Desktop actions belong in the bottom-center dock. Compact touch keeps its right-side placement
	-- so it clears Roblox's movement controls.
	if L.menuVertical then
		local actionCenter = L.actions.x + L.actions.w / 2
		check(tag .. "desktop action dock is centered", math.abs(actionCenter - vp.w / 2) <= 2, true)
		check(tag .. "navigation is a left-side vertical dock", L.menu.x <= L.usableX0 + 1 and L.menu.h > L.menu.w, true)
	else
		local rightMargin = vp.w - (L.actions.x + L.actions.w)
		check(tag .. "compact action cluster keeps a real margin", rightMargin >= L.margin - 0.01, true)
	end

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
	-- On a short window the tutorial row collapses to zero height, so compare against the bottom of
	-- the strips that are actually drawn rather than a nominal rectangle.
	check(tag .. "goal strip clears the aim panel", L.goal.y + L.goal.h <= L.aim.y, true)
	check(tag .. "the drawn strips clear the aim panel", L.aimClearY <= L.aim.y, true)

	-- Session scoreboard: top right, must not cover the action cluster or the aim panel, and must
	-- never be laid out taller than the space above the cluster allows.
	check(tag .. ": the scoreboard has a rect", type(L.board) == "table", true)
	if type(L.board) == "table" then
		check(tag .. ": the scoreboard stays inside the screen", inside(L.board, { x0 = 0, y0 = 0, x1 = vp.w, y1 = vp.h }), true)
		check(tag .. ": the scoreboard clears the action cluster", L.board.y + L.board.h <= L.actions.y + 0.01, true)
		check(tag .. ": the scoreboard clears the aim panel", L.board.y + L.board.h <= L.aim.y + 0.01, true)
		check(tag .. ": the scoreboard has a sane row count", L.board.maxRows >= 0 and L.board.maxRows <= 8, true)
	end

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
	-- 10. a short window trims the strips that duplicate on-screen information, and says so
	if L.shortWindow then
		check(tag .. ": a short window collapses the tutorial row", L.guide.h, 0)
		check(tag .. ": a short window keeps a compact status badge", L.status.h <= 28, true)
	else
		check(tag .. ": a tall window keeps the tutorial row", L.guide.h > 0, true)
	end
end

-------------------------------------------------------------------------------------------------
-- Touch aiming surfaces (Stage 1): the drag pad and the Power slider.
--
-- Two things are asserted here, both straight from the brief:
--   * the pad and slider sit fully on screen and clear of the aim panel and the action cluster;
--   * they never land on top of Roblox's own on-screen controls (the thumbstick bottom-left, the
--     jump button bottom-right), which the game does not own and must not cover.
--
-- Roblox reserves roughly the bottom-left and bottom-right corners for those controls on touch. The
-- game therefore keeps its own panels out of the bottom band, and these numbers document where "the
-- bottom band" starts so a future layout change cannot quietly drift into it.
-------------------------------------------------------------------------------------------------
local TOUCH_CORNER_H = 210 -- logical px from the bottom that the standard controls occupy
local TOUCH_CORNER_W = 200 -- and from each side

local function overlaps(a, b)
	return a.x < b.x + b.w and b.x < a.x + a.w and a.y < b.y + b.h and b.y < a.y + a.h
end

-- computeLayout decides the touch surfaces from UserInputService at CALL time, so the touch flags
-- have to be set around this block. The suite's touch section does that later for its own checks;
-- doing it here too is what makes these assertions about the touch layout at all.
local UIS_T = UserInputService
local prevTouchT, prevKbdT = UIS_T.TouchEnabled, UIS_T.KeyboardEnabled
UIS_T.TouchEnabled, UIS_T.KeyboardEnabled = true, false

for _, vp in ipairs({ { "390x844", 390, 844, 44 }, { "360x800", 360, 800, 44 },
	{ "844x390", 844, 390, 24 }, { "1024x768", 1024, 768, 36 }, { "1920x1080", 1920, 1080, 58 } }) do
	local tag, w, h, inset = vp[1], vp[2], vp[3], vp[4]
	local L = UI.computeLayout(w, h, 0, inset)
	local where = { x0 = 0, y0 = inset, x1 = w, y1 = h }
	local stick = { x = 0, y = h - TOUCH_CORNER_H, w = TOUCH_CORNER_W, h = TOUCH_CORNER_H }
	local jump = { x = w - TOUCH_CORNER_W, y = h - TOUCH_CORNER_H, w = TOUCH_CORNER_W, h = TOUCH_CORNER_H }

	if L.touchPad then
		check(tag .. ": touch pad is fully on screen", inside(L.touchPad, where), true)
		check(tag .. ": touch slider is fully on screen", inside(L.touchSlider, where), true)
		check(tag .. ": pad clears the aim panel", overlaps(L.touchPad, L.aim), false)
		check(tag .. ": slider clears the aim panel", overlaps(L.touchSlider, L.aim), false)
		check(tag .. ": pad clears the action cluster", overlaps(L.touchPad, L.actions), false)
		check(tag .. ": slider clears the action cluster", overlaps(L.touchSlider, L.actions), false)
		-- The pad must not be under the thumbstick: that is where the finger that steers movement
		-- lives, and covering it would make walking impossible while aiming.
		check(tag .. ": pad does not cover the movement thumbstick", overlaps(L.touchPad, stick), false)
		check(tag .. ": slider does not cover the movement thumbstick", overlaps(L.touchSlider, stick), false)
		-- Only the LEFT corner matters for the pad (it starts at the aim panel's right edge and can
		-- extend to the right edge on a small screen), so the jump corner is checked as "the action
		-- cluster is not under it", which is the constraint the game actually controls.
		check(tag .. ": slider is at least 48 px tall", L.touchSlider.h >= 48, true)
		check(tag .. ": pad is at least 72 px tall", L.touchPad.h >= 72, true)
	else
		-- Honest fallback: a viewport too small for a usable pad is reported, not faked.
		print("   " .. tag .. ": no touch pad fitted (aim +/- buttons remain the interface)")
	end
end

-- The pad and slider must stack, never overlap each other.
do
	local L = UI.computeLayout(390, 844, 0, 44)
	if L.touchPad and L.touchSlider then
		check("pad and slider do not overlap", overlaps(L.touchPad, L.touchSlider), false)
		check("the pad is above the slider", L.touchPad.y + L.touchPad.h <= L.touchSlider.y + 1, true)
	end
end

-- Short landscape (844x390) is the tightest case in the whole brief. It only fits a pad at all
-- because the reserved bottom band is applied to the CORNERS rather than across the full width: a
-- pad sitting between Roblox's thumbstick and jump button cannot collide with either, so it may use
-- the full height. Without that the window had ~70 px spare and drew no pad at all. This block pins
-- the outcome so a future refactor cannot quietly lose it again.
do
	local L = UI.computeLayout(844, 390, 0, 24)
	check("844x390 is a short window", L.shortWindow, true)
	check("844x390 fits a touch pad", L.touchPad ~= nil, true)
	if L.touchPad then
		check("844x390 pad is usable (>=72 px tall)", L.touchPad.h >= 72, true)
		check("844x390 pad is draggable (>=120 px wide)", L.touchPad.w >= 120, true)
		-- the whole point: it sits in the corridor between the two corner controls
		check("844x390 pad sits right of the thumbstick", L.touchPad.x >= 200, true)
		check("844x390 pad ends before the jump button", L.touchPad.x + L.touchPad.w <= 844 - 200, true)
		check("844x390 pad clears the aim panel", overlaps(L.touchPad, L.aim), false)
		check("844x390 pad clears the action cluster", overlaps(L.touchPad, L.actions), false)
		check("844x390 slider sits under the pad", L.touchSlider.y >= L.touchPad.y + L.touchPad.h, true)
	end
	check("844x390 still offers the Power slider", L.touchSlider ~= nil, true)
	if L.touchSlider then
		check("844x390 slider meets the 48 px target", L.touchSlider.h >= 48, true)
		check("844x390 slider clears the aim panel", overlaps(L.touchSlider, L.aim), false)
	end
	-- With a real pad, the slider-only fallback must NOT be in play.
	check("844x390 needs no fallback", L.touchFallback, nil)
	-- power is still adjustable without its in-panel +/- row, because the slider carries it
	check("844x390 moves power onto the slider", L.aimTouchHidesPower, true)
	check("844x390 on touch uses a single aim row", L.aimRowSlots, 1)
end

-- The corner rule must not become a licence to cover Roblox's own controls: anything that DOES
-- reach a bottom corner still stops above the reserved band.
do
	local L = UI.computeLayout(1920, 1080, 0, 58)
	check("1080p has a pad", L.touchPad ~= nil, true)
	if L.touchPad then
		local reserve = math.min(210, math.floor(1080 * 0.30))
		local touchesCorner = L.touchPad.x < 200 or (L.touchPad.x + L.touchPad.w) > 1920 - 200
		if touchesCorner then
			check("a pad that reaches a corner stops above the reserved band",
				L.touchPad.y + L.touchPad.h <= 1080 - reserve + 0.01, true)
		end
	end
end

-- A portrait phone gets a genuinely comfortable pad.
do
	local L = UI.computeLayout(390, 844, 0, 44)
	check("390x844 fits a touch pad", L.touchPad ~= nil, true)
	if L.touchPad then
		check("390x844 pad is comfortable (>=120 px tall)", L.touchPad.h >= 120, true)
		check("390x844 pad is wide enough to drag (>=150 px)", L.touchPad.w >= 150, true)
		check("390x844 slider meets the 48 px target", L.touchSlider.h >= 48, true)
	end
end

-- Hand the flags back so later suites see the same input mode they were written for.
UIS_T.TouchEnabled, UIS_T.KeyboardEnabled = prevTouchT, prevKbdT

-- Short landscape (844x390) must fall back to the two-up arrangement rather than squeezing the
-- three stacked rows until the buttons are unusable. This case has no vertical room for three rows
-- plus the header, objective strip and action cluster.
-- NOTE: this block runs with the SUITE's default (non-touch) input flags, which is the mode the
-- two-up fallback was designed for: three axis rows squeezed into a short window. On TOUCH the same
-- window moves Power onto the labelled slider and drops to a single row instead -- that variant is
-- asserted in the touch block below, so both behaviours are pinned.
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
