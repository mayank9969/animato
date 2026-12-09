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

	-- aim panel and the action cluster must never overlap
	local aimRight = L.aim.x + L.aim.w
	check(tag .. "aim panel clears the action cluster", aimRight <= L.actions.x, true)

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
	-- the result card must also clear the bottom action cluster
	check(tag .. "result card clears the actions", L.result.y + L.result.h <= L.actions.y + 0.01, true)

	-- shop rows must fit inside the modal (contents, not just the frame)
	local shopBottom = L.shopRow.y0 + 3 * L.shopRow.h + 2 * L.shopRow.gap
	check(tag .. "shop rows fit inside the modal", shopBottom <= L.modal.y + L.modal.h, true)
	-- and the row height must stay usable for a 30 px-tall buy button
	check(tag .. "shop rows stay tappable", L.shopRow.h >= 40, true)
end

-- Scaling sanity: a bigger screen must not produce smaller text than a small one.
local small = UI.computeLayout(1024, 768, 0, 58)
local big = UI.computeLayout(1920, 1080, 0, 58)
check("1920 text scale >= 1024 text scale", big.scale >= small.scale, true)
check("1920 font(20) >= 1024 font(20)", big.font(20) >= small.font(20), true)

-- A tiny 320-wide phone must still keep everything on screen (regression guard for clipping).
local tiny = UI.computeLayout(320, 568, 0, 40)
check("320-wide: actions inside", tiny.actions.x >= 0 and tiny.actions.x + tiny.actions.w <= 320, true)
check("320-wide: aim inside", tiny.aim.x >= 0 and tiny.aim.x + tiny.aim.w <= tiny.actions.x, true)
check("320-wide: modal inside", tiny.modal.x >= 0 and tiny.modal.x + tiny.modal.w <= 320, true)

-- Result card must never cover the centre of the action on desktop (brief: never centre).
local desk = UI.computeLayout(1920, 1080, 0, 58)
local resultCentreX = desk.result.x + desk.result.w / 2
check("desktop result card sits off-centre", math.abs(resultCentreX - 960) > 200, true)
