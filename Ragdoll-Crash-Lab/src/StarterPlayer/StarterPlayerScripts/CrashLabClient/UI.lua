--!nocheck
-- UI.lua (ModuleScript, client) - the whole HUD, built from code (no image assets).
--
-- WHY THIS FILE WAS REWRITTEN
--   The old layout authored everything in pixels for a 1280x720 screen, multiplied those pixels
--   by a UIScale-ish factor, and then anchored panels to the screen edges. Two things went wrong:
--     1. px() scaled panel SIZES but the anchors stayed at 0/1, so a panel that grew past its
--        available space was clipped at the right edge (the "right-side buttons are clipped" bug).
--     2. Nothing accounted for the Roblox topbar / device safe area, so on a 390x844 phone the
--        action buttons ran off the bottom.
--   The fix is structural, not cosmetic:
--     * one LAYOUT table per breakpoint holds explicit insets and panel sizes
--     * every panel is placed with a helper that guarantees it stays inside the usable rect
--     * text sizes come from `scale`, layout sizes come from the viewport, and the two are
--       independent, so a short 1024x768 window shrinks the panels without shrinking the text
--     * modal CONTENTS are laid out from the same numbers as the modal frame
--
-- Layout rules kept from the brief: never place an opaque panel across the centre of the action;
-- the stats card is top-centre; menus are their own row; the result card lives top-right.
--
-- ASCII ONLY. Roblox's default fonts have no glyph for '✕' / '·' / '°' / '→' / '×', which is why
-- close buttons rendered as empty squares. Close buttons are now a literal "X", and every other
-- separator is ASCII ("x", "|", "-", "deg").

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CrashLab = ReplicatedStorage:WaitForChild("CrashLab")
local Config = require(CrashLab:WaitForChild("Config"))
local Scoring = require(CrashLab:WaitForChild("Scoring"))
local LaunchMath = require(CrashLab:WaitForChild("LaunchMath"))
-- Pure slider maths, shared with the input layer so the knob the player sees and the value the
-- game sends can never disagree.
local PowerSlider = require(script.Parent.PowerSlider)

local UI = {}

local TITLE_FONT = Enum.Font.FredokaOne
local TEXT_FONT = Enum.Font.GothamBold
local NAVY = Color3.fromRGB(10, 24, 58)
local NAVY_LIGHT = Color3.fromRGB(22, 46, 96)
local BLUE = Color3.fromRGB(0, 110, 255)
local YELLOW = Color3.fromRGB(255, 205, 0)
local GREEN = Color3.fromRGB(40, 190, 90)
local ORANGE = Color3.fromRGB(255, 130, 20)
local RED = Color3.fromRGB(220, 60, 50)
local GREY = Color3.fromRGB(95, 100, 112)
local WHITE = Color3.new(1, 1, 1)
local MUTED = Color3.fromRGB(170, 182, 205)
local AMBER_TEXT = Color3.fromRGB(255, 226, 150)

local CLOSE_GLYPH = "X" -- ASCII only: Roblox default fonts have no U+2715 glyph

local function new(class, props, children)
	local inst = Instance.new(class)
	local parent = nil
	for k, v in pairs(props or {}) do
		if k == "Parent" then
			parent = v
		else
			inst[k] = v
		end
	end
	for _, c in ipairs(children or {}) do
		c.Parent = inst
	end
	inst.Parent = parent
	return inst
end

local function corner(r)
	return new("UICorner", { CornerRadius = UDim.new(0, r) })
end

local function border(color, thickness)
	return new("UIStroke", { Color = color, Thickness = thickness or 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
end

local function commas(n)
	local s = tostring(math.floor(n))
	local out = string.reverse(s)
	out = string.gsub(out, "(%d%d%d)", "%1,")
	out = string.reverse(out)
	out = string.gsub(out, "^,", "")
	return out
end
UI.commas = commas

local function shortNum(n)
	local v = math.floor(n or 0)
	local abs = math.abs(v)
	if abs >= 1e12 then
		return (string.format("%.2fT", v / 1e12):gsub("%.?0+T$", "T"))
	elseif abs >= 1e9 then
		return (string.format("%.2fB", v / 1e9):gsub("%.?0+B$", "B"))
	elseif abs >= 1e6 then
		return (string.format("%.2fM", v / 1e6):gsub("%.?0+M$", "M"))
	elseif abs >= 1e3 then
		return (string.format("%.1fK", v / 1e3):gsub("%.0K$", "K"))
	end
	return tostring(v)
end
UI.shortNum = shortNum

-- Pure layout maths, exposed so the headless tests can assert it without a viewport.
-- Returns a table of concrete pixel rects for one viewport size + safe inset.
--   W,H      : viewport in pixels
--   insetL/T : safe-area insets in pixels (topbar on desktop, notch on phones)
-- Roblox's on-screen touch controls (thumbstick, jump) occupy the bottom corners. The game never
-- places its own controls in that band on touch.
--
-- The reserve is PROPORTIONAL with an absolute cap, not a fixed 210 px: Roblox scales its controls
-- with the viewport, and a fixed reserve is larger than a whole landscape phone (390 px tall), which
-- would push every game control into the top half of the screen.
local BOARD_MAX_ROWS = 8 -- mirrors Config.Scoreboard.maxRows; the server never sends more

local TOUCH_CORNER_RESERVE_MAX = 210
local TOUCH_CORNER_RESERVE_FRAC = 0.30
local function touchCornerReserve(H)
	return math.min(TOUCH_CORNER_RESERVE_MAX, math.floor(H * TOUCH_CORNER_RESERVE_FRAC))
end

function UI.computeLayout(W, H, insetL, insetT)
	insetL = insetL or 0
	insetT = insetT or 0
	local margin = W < 700 and 8 or 12
	-- Two independent scales:
	--   scale : panel geometry, driven by the SHORTER dimension so 1024x768 is not oversized
	--   font  : text, further clamped to a legibility floor. Without the floor a 1024x768 window
	--           scales 13 px labels down to 10 px, which is unreadable (this was caught by
	--           tests/layout_test_body.lua before it shipped).
	local scale = math.clamp(math.min(W / 1280, H / 720), 0.72, 1.28)
	local MIN_FONT = (W < 500) and 13 or 14
	local compact = (W < 900) or (H < 560)
	local touchOnly = UserInputService and UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled

	local rect = {
		W = W,
		H = H,
		margin = margin,
		scale = scale,
		compact = compact,
		usableX0 = insetL + margin,
		usableY0 = insetT + margin,
		usableX1 = W - margin,
		usableY1 = H - margin,
	}
	rect.usableW = rect.usableX1 - rect.usableX0
	rect.usableH = rect.usableY1 - rect.usableY0

	local function pxOf(n)
		return math.floor(n * scale + 0.5)
	end
	rect.px = pxOf
	-- Text size helper: scaled, but never below the legibility floor.
	local function fontOf(n)
		local scaled = rect.px and rect.px(n) or pxOf(n)
		return math.max(MIN_FONT, scaled)
	end
	rect.font = fontOf

	-- ---- stats card: top centre, capped so it never collides with the menu row ----
	local statsW = math.min(pxOf(430), math.floor(rect.usableW * (compact and 1.0 or 0.52)))
	local statsH = pxOf(56)
	local menuW = compact and rect.usableW or math.min(pxOf(420), rect.usableW)
	local twoRowMenu = compact and (menuW < pxOf(360))
	local rowMenuH = compact and pxOf(44) or pxOf(52)
	local menuH = twoRowMenu and (rowMenuH * 2 + 6) or rowMenuH
	rect.menuTwoRow = twoRowMenu

	if compact then
		-- phone / short window: stats on row 1, menu on row 2, both full usable width
		rect.stats = { x = rect.usableX0, y = rect.usableY0, w = rect.usableW, h = statsH }
		rect.menu = { x = rect.usableX0, y = rect.usableY0 + statsH + 6, w = rect.usableW, h = menuH }
	else
		-- desktop: stats centred, menu pinned to the top-right inside the usable rect
		rect.stats = { x = math.floor((W - statsW) / 2), y = rect.usableY0, w = statsW, h = statsH }
		rect.menu = { x = rect.usableX1 - menuW, y = rect.usableY0, w = menuW, h = menuH }
		-- if a narrow desktop would make them overlap, push the stats card down instead of clipping
		if rect.stats.x + rect.stats.w > rect.menu.x - 8 then
			rect.stats.y = rect.menu.y + rect.menu.h + 8
		end
	end

	-- ---- short-window strip economy ----
	--
	-- A landscape phone is 390 px tall. Header card, status stack, objective, tutorial, aim panel and
	-- the reserved thumbstick band together exceed that, and the status stack alone cost ~140 px of
	-- the ~240 px of usable height. On such a window the two strips that duplicate information already
	-- on screen give way, so the aiming surfaces get real room instead of a sliver:
	--
	--   * the TUTORIAL step repeats the objective's job ("Aim at the crates" vs "Next: ..."), and
	--   * the save-status notice is a one-time explanation the player can still open from the badge.
	--
	-- Neither is removed; they are laid out at zero height and simply do not draw on a short window.
	-- The save BADGE (28 px) always stays, so "not saving" is never hidden.
	local shortWindow = (rect.usableH < 520)
	rect.shortWindow = shortWindow
	-- ...and "short" drives exactly the same decisions the aiming layout reads, so there is ONE
	-- definition of a short window rather than two that can disagree.
	rect.aimTouchHidesPower = shortWindow and (touchOnly == true)

	-- ---- left-edge status stack ----
	--
	-- The reported bug: the exploring instruction, the "Not saving" badge and the temporary-session
	-- explanation were all positioned at the SAME x/y, so they drew on top of each other. Each item
	-- now owns a fixed vertical slot, top to bottom, and no slot can overlap another:
	--
	--   1. status      - the explanation (when open) OR the compact "Not saving" badge, never both
	--   2. exploring   - the walk-around instruction
	--   3. objective   - the "Next: ..." line
	--   4. tutorial    - the 1/3 2/3 3/3 step, when one applies
	--
	-- The status slot is sized for its TALLEST occupant so opening the explanation does not shift
	-- everything below it; the badge simply centres inside the slot once the notice collapses.
	local headerBottom = math.max(rect.stats.y + statsH, rect.menu.y + menuH)
	local statusH = pxOf(42)
	local exploreH = pxOf(28)
	-- On a short window the explanation slot collapses to exactly the badge height, and the tutorial
	-- row is dropped. Both are re-derived from the same numbers the layout uses, so nothing downstream
	-- has to know which mode it is in beyond reading these heights.
	local guideInStack = not shortWindow
	if shortWindow then
		statusH = pxOf(28)
	end
	local slotX = rect.usableX0
	local slotW = math.min(pxOf(430), rect.usableW)

	local stackY = headerBottom + 8
	rect.status = { x = slotX, y = stackY, w = slotW, h = statusH }
	-- The explanation takes the whole status slot; it and the badge are mutually exclusive.
	rect.notice = rect.status
	-- The badge is vertically centred in the same slot, so collapsing the notice does not move it.
	rect.saveBadge = {
		x = slotX,
		y = stackY + math.floor((statusH - pxOf(28)) / 2),
		w = math.min(pxOf(112), slotW),
		h = pxOf(28),
	}

	-- Exploring instruction: its own slot directly under the status band.
	rect.exploring = { x = slotX, y = stackY + statusH + 6, w = slotW, h = exploreH }

	-- Objective + tutorial continue the stack.
	local goalLineH = fontOf(15) + 4
	local goalH = goalLineH * 2 + 6
	local guideH = pxOf(34)
	local goalW = math.min(math.max(pxOf(320), pxOf(240)), rect.usableW)
	rect.goal = {
		x = slotX,
		y = rect.exploring.y + exploreH + 6,
		w = goalW,
		h = goalH,
	}
	rect.guide = {
		x = slotX,
		y = rect.goal.y + goalH + 4,
		w = math.min(pxOf(330), rect.usableW),
		h = guideInStack and guideH or 0,
	}
	-- The bottom of the whole stack.
	rect.statusStackBottom = rect.guide.y + guideH
	-- The bottom edge the AIM panel actually has to clear. While aiming, the exploring instruction
	-- is deliberately hidden (it is only meaningful while walking around), so its slot is free and
	-- the panel may rise past it. Reserving the full stack instead cost the panel ~34 px on a short
	-- window and pushed its tap targets under the 40 px floor on a 320x568 phone.
	-- Derived from the rectangles that were actually placed rather than from an arithmetic guess at
	-- where they landed: the old expression assumed the objective strip began exactly 6 px under the
	-- status slot, so once the short-window economy changed the slot heights it under-reported the
	-- stack's real bottom and the aim panel was allowed to ride up over the objective text.
	rect.aimClearY = math.max(rect.goal.y + rect.goal.h, rect.status.y + statusH) + rect.guide.h

	-- ---- action cluster: bottom-right, always fully inside the usable rect ----
	local actionW = compact and math.floor(rect.usableW * 0.52) or pxOf(196)
	actionW = math.max(math.min(actionW, pxOf(260)), pxOf(128))
	local actionH = compact and pxOf(104) or pxOf(122)
	rect.actions = {
		x = rect.usableX1 - actionW,
		y = rect.usableY1 - actionH,
		w = actionW,
		h = actionH,
	}

	-- ---- aim panel: bottom-left ----
	-- Layout: title, then per axis a label line and a control line, then a Launch/Exit line.
	-- The single-line version could not fit "DIRECTION" at a legible size on 1024/1366/390 wide
	-- screens -- it was being ellipsised to "DIREC...". Stacking gives the label the full panel
	-- width instead of shrinking the text.
	--
	-- The panel is now sized from its CONTENT rather than a fixed 232 design pixels. The fixed
	-- height was the reason a phone ended up with 20-24 px aim and launch buttons: everything was
	-- multiplied by a 0.72 scale, which is fine for a label and far too small for a thumb. Touch
	-- targets get a floor in real pixels, and the panel grows to hold them.
	-- These are ABSOLUTE pixel floors, deliberately not multiplied by `scale`. Scaling a tap target
	-- is the bug: at 0.72 scale a 40 px button becomes 29 px, and a 34 px launch button becomes 24.
	rect.minTap = math.max(pxOf(30), touchOnly and 42 or 30)
	rect.labelH = pxOf(15)
	rect.actH = math.max(pxOf(34), touchOnly and 40 or 32)
	-- one axis row = a label line plus a control line plus a small gap
	local rowNeed = rect.labelH + rect.minTap + pxOf(5)
	rect.aimRowH = rowNeed
	-- Three axis rows now (DIRECTION, ANGLE, POWER / DISTANCE), plus the Launch/Exit row.
	local aimRowCount = 3
	rect.aimRowCount = aimRowCount
	local aimH = pxOf(18) + rowNeed * aimRowCount + rect.actH + pxOf(12)
	-- Width: [-] value [+] plus the two gap columns, plus 16 px of panel padding. The button size in
	-- layoutAim is inner*0.22, so the panel must also be wide enough for minTap to survive that
	-- fraction -- otherwise the tap floor computed here is quietly overruled downstream.
	local tapFit = math.ceil(rect.minTap / 0.22)
	local aimNeedW = math.max(
		pxOf(8) * 2 + rect.minTap * 2 + math.max(pxOf(48), touchOnly and 76 or 0) + pxOf(8),
		tapFit + pxOf(16)
	)
	local aimW = compact and math.max(math.floor(rect.usableW * 0.42), aimNeedW) or math.max(pxOf(232), aimNeedW)
	if not rect.aimAboveActions and rect.actions and rect.actions.x > rect.usableX0 + 120 then
		aimW = math.min(aimW, rect.actions.x - rect.usableX0 - 8)
	end
	aimW = math.min(math.max(aimW, pxOf(150)), pxOf(330))
	-- Never taller than the space actually available: the panel is pinned to the bottom, so a
	-- too-tall panel would push its own title off the top of the screen.
	-- Narrow screens cannot put the aim panel and the action cluster side by side without squeezing
	-- the panel until its buttons fall under the tap floor. Stack them instead: the cluster keeps
	-- the bottom-right corner and the panel takes its own band directly above it.
	local narrow = (rect.usableW < pxOf(560))
	-- The left-edge status stack sits under the header and a 3-row aim panel is tall enough to reach
	-- it on a short landscape window, so reserve the stack's real height. This used to reserve only
	-- the objective strip, which is why the panel could still ride up into the exploring instruction.
	local goalReserve = math.max(0, rect.aimClearY - rect.status.y) + 8
	if narrow then
		aimW = math.max(aimW, pxOf(200))
	end
	local aimBottom = narrow and (rect.actions.y - 8) or rect.usableY1
	-- Leave the objective strip its space. The floor is deliberately low (pxOf(120)) so this can
	-- only ever trim slack, never the tap targets the panel was sized for.
	local stripBottom = rect.status.y + goalReserve
	aimH = math.min(aimH, math.max(pxOf(120), aimBottom - math.max(rect.usableY0, stripBottom)))
	-- Short landscape (844x390) has too little height for three stacked label+controls rows once the
	-- header, objective strip and action cluster have taken theirs. Rather than shrink the tap
	-- targets below the floor, put DIRECTION and ANGLE side by side on one row and POWER on the
	-- next: same controls, two rows instead of three.
	--
	-- On a TOUCH device the drag pad needs vertical room of its own in this same window, and there
	-- is nowhere else for it to go. The panel is therefore allowed to give up its POWER row: on
	-- touch, power is the labelled slider (a better control for a thumb than a +/- pair), so the
	-- in-panel row is redundant and the pad is what the player actually needs. Desktop and non-touch
	-- keep all three rows.
	-- NOTE: this keys off HEIGHT, not width. A landscape phone is 820 logical px wide, so a width
	-- test ("usableW < 560") was false there and the pad never got the room it needed.
	-- On touch, a short window cannot host BOTH a usable drag pad and the three axis rows. Power is
	-- the one axis that has a dedicated slider on touch, so its +/- row is what gives way -- dropping
	-- the pad instead would leave the player with the very desktop-style interface this stage exists
	-- to replace.
	rect.aimTouchHidesPower = rect.aimTouchHidesPower == true
	if rect.aimTouchHidesPower then
		aimRowCount = 1
		rect.aimRowSlots = 1
		-- ...and give the freed height back. aimH was already capped against the available space
		-- above, so without this the panel stays as tall as three rows and the pad still has
		-- nowhere to go -- the row count and the panel height have to shrink together.
		local compactH = pxOf(18) + rowNeed + rect.actH + pxOf(12)
		aimH = math.min(aimH, math.max(pxOf(96), compactH))
	end
	if aimH < pxOf(18) + rowNeed * aimRowCount + rect.actH + pxOf(12) then
		rect.aimTwoUp = true
		-- Two-up halves the width available to each axis, so the panel has to get WIDER to keep the
		-- same tap targets. A short landscape window has horizontal room to spare (the action
		-- cluster is only ~196 px on the right), so take it rather than shrinking buttons.
		local wideTarget = math.floor(rect.usableW * 0.92)
		aimW = math.max(aimW, wideTarget)
		aimW = math.min(aimW, pxOf(520))
	end
	-- The cap above was computed against aimClearY BEFORE the strip economy trimmed the stack, so on
	-- a short window the panel was still sized for the taller stack and rode up into the objective
	-- strip. Re-clamp against the stack that is actually drawn.
	-- The floor here is a floor on LEGIBILITY, not a licence to overlap: on the tightest window the
	-- available height can be smaller than the floor, and in that case the available height wins.
	-- (A panel that covers the objective strip is a worse bug than a compact panel.)
	-- NOTE ON THE FLOOR: `max(floor, drawable)` would DEFEAT the clamp whenever the floor is larger
	-- than the space available, which is exactly the tightest window. The clamp is
	-- min(aimH, drawable) with a hard sanity floor so the panel never collapses to nothing.
	local drawable = aimBottom - math.max(rect.usableY0, rect.aimClearY + 8)
	aimH = math.min(aimH, math.max(pxOf(72), drawable))
	rect.aimRowSlots = rect.aimTwoUp and 2 or aimRowCount
	rect.aimNarrow = narrow
	rect.aimBottom = aimBottom
	rect.aim = { x = rect.usableX0, y = aimBottom - aimH, w = aimW, h = aimH }

	-- ---- session scoreboard: top-right, under the menu row ----
	-- Placed after rect.actions because its height is capped by the free space above the cluster.
	-- It is only shown once a server has more than one score on it (see ui.setScoreboard), so a
	-- single-player session does not carry a "1. you" panel around for no reason.
	local boardW = math.min(pxOf(240), rect.usableW)
	local boardX = rect.usableX1 - boardW
	local boardY = rect.menu.y + menuH + 8
	-- Rows are 20 px (13 px text + leading) and the title takes 22; cap the panel at 8 rows.
	local boardRowH = 20
	local boardMaxH = 22 + boardRowH * BOARD_MAX_ROWS
	-- Capped by the free space above BOTH the action cluster and the aim panel: on a short landscape
	-- window the aim panel is tall and the board would otherwise overlap it.
	local boardLimit = math.min(rect.actions.y, rect.aim.y) - 8
	local boardRoom = math.max(0, boardLimit - boardY)
	local boardH = math.max(0, math.min(boardMaxH, boardRoom))
	rect.board = {
		x = boardX,
		y = boardY,
		w = boardW,
		h = boardH,
		rowH = boardRowH,
		titleH = 22,
		maxRows = math.max(0, math.min(BOARD_MAX_ROWS, math.floor((boardH - 22) / boardRowH))),
	}


	-- On a wider screen the aim panel and action cluster can still meet in the middle. If they
	-- would, the aim panel shrinks so both keep a gap: this is the fix for overlapping panels.
	-- The two-up layout is a stacked arrangement that already clears the cluster vertically, so it
	-- must not be shrunk horizontally -- that would undo the widening that keeps its buttons large.
	if not rect.aimNarrow and not rect.aimTwoUp then
		local gap = 8
		local overlap = (rect.aim.x + rect.aim.w + gap) - rect.actions.x
		if overlap > 0 then
			rect.aim.w = math.max(pxOf(150), rect.aim.w - overlap)
		end
	end
	-- and the aim toggle sits above the aim panel when compact
	rect.aimToggle = { x = rect.aim.x, y = math.max(rect.usableY0, rect.aim.y - pxOf(44) - 6), w = pxOf(96), h = pxOf(40) }

	-- ---- touch surfaces: drag pad + power slider ----
	--
	-- These appear ONLY on touch. They must satisfy three constraints at once, which is why the
	-- placement is searched rather than hard-coded:
	--
	--   1. never under Roblox's own controls -- the thumbstick owns the bottom-left corner and the
	--      jump button the bottom-right, so nothing of ours may enter that bottom band
	--   2. never overlapping the aim panel or the action cluster
	--   3. big enough to actually aim with: a pad below ~72 px tall is worse than no pad, because it
	--      looks like a control and behaves like a lottery
	--
	-- Two placements are tried in order, and the first that fits wins:
	--   A. the horizontal gap between the aim panel and the action cluster (short landscape)
	--   B. a column above the aim panel, full width (portrait, where there is vertical room to spare)
	--
	-- Sizes use ABSOLUTE logical pixels for the floors, not pxOf()/scale: scaling a 48 px tap target
	-- by a 0.72 UI scale produces 34 px, which is the exact bug this project already fixed once for
	-- the +/- buttons. Above the floor, the scaled design size is used.
	rect.touchPad = nil
	rect.touchSlider = nil
	do
		local gap = pxOf(8)
		-- Roblox's own touch controls live in this band; the game keeps out of it entirely.
		local safeBottom = H - touchCornerReserve(H)
		local minSliderH = 48 -- absolute px
		local minPadH = 72 -- absolute px
		local minPadW = 120 -- absolute px
		local wantSliderH = math.max(minSliderH, pxOf(56))
		local needH = minPadH + wantSliderH + gap

		-- The reserved band is full width, but Roblox's own controls only occupy the two BOTTOM
		-- CORNERS. A control placed horizontally between them cannot collide with the thumbstick or
		-- the jump button at any height, so reserving the whole band across the whole width threw
		-- away ~150 px of usable height on a 844x390 landscape phone -- enough to be the difference
		-- between no pad and a real one. The limit therefore depends on where the rect sits.
		local cornerW = 200 -- absolute px, the same footprint the layout tests assert against
		local midFree = (rect.usableW - 2 * cornerW) >= minPadW
		local function bottomFor(x, w)
			if midFree and x >= cornerW and x + w <= rect.usableW - cornerW then
				return rect.usableY1
			end
			return safeBottom
		end
		-- ...and the widest rect that is still corner-free, for the strategies that can use it.
		local function midWidth(x)
			if not midFree then
				return 0
			end
			return math.min(rect.usableX1, rect.usableW - cornerW) - math.max(x, cornerW)
		end

		local function fits(x, y, w, h)
			if w < minPadW or h < needH then
				return false
			end
			if x < rect.usableX0 or y < rect.usableY0 then
				return false
			end
			if x + w > rect.usableX1 or y + h > bottomFor(x, w) then
				return false
			end
			-- clear of the aim panel and the action cluster
			local function hit(a, b)
				return a.x < b.x + b.w and b.x < a.x + a.w and a.y < b.y + b.h and b.y < a.y + a.h
			end
			if hit({ x = x, y = y, w = w, h = h }, rect.aim) then
				return false
			end
			if hit({ x = x, y = y, w = w, h = h }, rect.actions) then
				return false
			end
			return true
		end

		local placed = nil
		-- ORDER MATTERS. A portrait phone has ~380 px of width and almost no horizontal slack, so a
		-- full-width band is far more usable there than a narrow column, even though the column is
		-- taller. The band is therefore tried first whenever it is genuinely wide; the right-hand
		-- column is the fallback for windows that are wide and short.
		local bandY = math.max(rect.usableY0, rect.aimClearY + gap)
		local bandH = rect.aim.y - gap - bandY
		local bandW = rect.usableX1 - rect.usableX0
		local wideEnough = bandW >= pxOf(300)
		if wideEnough and bandH >= needH and fits(rect.usableX0, bandY, bandW, bandH) then
			placed = { x = rect.usableX0, y = bandY, w = bandW, h = math.min(bandH, needH + pxOf(120)) }
		end

		-- A0. the full-width band ABOVE the aim panel, between the status stack and the panel.
		-- This is the band the short-window strip economy exists to create, and it is the only place
		-- with horizontal room on a 390 px-tall window.
		local topY = math.max(rect.usableY0, rect.aimClearY + gap)
		local topH = rect.aim.y - gap - topY
		local topW = rect.usableX1 - rect.usableX0
		-- Only preferred when it is this or nothing (the short-window case). A generous portrait or
		-- desktop window gets a bigger pad from one of the strategies below.
		if topH >= needH and topH < needH + pxOf(120) and fits(rect.usableX0, topY, topW, topH) then
			placed = { x = rect.usableX0, y = topY, w = topW, h = topH }
		end

		-- A. the gap between the aim panel and the action CLUSTER, and above the cluster
		--
		-- On a short landscape window the action cluster is a small band at the bottom and there is
		-- a lot of width to its left, below the aim panel too. So the right-hand column runs from
		-- aimClearY all the way to the safe bottom, and the width is measured to the cluster's LEFT
		-- edge -- not confined to the horizontal slot between the two panels, which was empty on
		-- exactly the viewport that needed it. The cluster itself is excluded by the y extent.
		local gapX = rect.aim.x + rect.aim.w + gap
		local gapW = math.max(rect.usableX1 - gapX, 0)
		local gapY = math.max(rect.usableY0, rect.aimClearY + gap)
		-- Prefer the corner-free width: it may run the full height instead of stopping at the
		-- reserved band, and that is exactly what a short landscape window needs.
		local midW = midWidth(gapX)
		if not placed and midW >= minPadW and fits(gapX, gapY, midW, rect.usableY1 - gapY) then
			placed = { x = gapX, y = gapY, w = midW, h = math.min(rect.usableY1 - gapY, needH + pxOf(160)) }
		end
		local gapH = bottomFor(gapX, gapW) - gapY
		if not placed and fits(gapX, gapY, gapW, gapH) then
			placed = { x = gapX, y = gapY, w = gapW, h = gapH }
		end

		-- B. a column above the aim panel, spanning the full usable width
		if not placed then
			local colY = rect.statusStackBottom + gap
			local colH = rect.aim.y - gap - colY
			local colW = rect.usableX1 - rect.usableX0
			-- Prefer a right-biased column: the barrel is drawn centre-left, so the pad sits over the
			-- emptier side of the screen and does not hide the cannon it is aiming.
			local colX = rect.usableX0
			if fits(colX, colY, colW, colH) then
				placed = { x = colX, y = colY, w = colW, h = math.min(colH, needH + pxOf(120)) }
				-- centre it in the column so it reads as a deliberate control, not a leftover band
				placed.y = colY + math.max(0, math.floor((colH - placed.h) / 2))
			end
		end

		if placed then
			local padH = placed.h - wantSliderH - gap
			rect.touchPad = { x = placed.x, y = placed.y, w = placed.w, h = padH }
			rect.touchSlider = { x = placed.x, y = placed.y + padH + gap, w = placed.w, h = wantSliderH }
		else
			-- A landscape phone at 844x390 has ~36 px spare once the header, status stack, aim panel
			-- and the reserved thumbstick band have had their share. A 36 px "drag pad" would look
			-- like a control and behave like a lottery, so it is deliberately NOT drawn. What still
			-- fits is the labelled Power slider, which is the one touch control that needs a single
			-- axis, so a short landscape window gets a real slider and keeps the -/+ aim buttons.
			--
			-- This is recorded in rect.touchFallback so the HUD and TESTING.md can state it plainly
			-- rather than claiming every viewport has every control.
			local slY = safeBottom - wantSliderH
			local slX = math.max(rect.usableX0, rect.aim.x + rect.aim.w + gap)
			local slW = rect.usableX1 - slX
			-- The slider only needs to clear the aim panel and the action cluster horizontally when
			-- it would otherwise be drawn over them; on a short landscape window it sits in the
			-- right-hand column, above the cluster, where that is already true.
			local function hit(a, b)
				return a.x < b.x + b.w and b.x < a.x + a.w and a.y < b.y + b.h and b.y < a.y + a.h
			end
			local slRect = { x = slX, y = slY, w = slW, h = wantSliderH }
			if slY >= rect.aimClearY and slW >= minPadW
				and not hit(slRect, rect.aim) and not hit(slRect, rect.actions) then
				rect.touchSlider = slRect
				rect.touchFallback = "slider-only"
			end
		end
	end

	-- ---- result card: never over the centre of the action ----
	-- The card is sized from its own vertical stack. Fixed 300-330 design-pixel heights did not know
	-- how tall the wrapped instruction line was, so on a small card the breakdown and the total were
	-- drawn on top of each other. The same numbers are published here and consumed by layoutResult,
	-- so there is exactly one place that decides how tall a piece of the card is.
	local rTitleFont = fontOf(19)
	local rNamesFont = fontOf(14)
	local rBadgeFont = fontOf(13)
	local rExtraFont = fontOf(13)
	local rHintFont = fontOf(12)
	rect.resultMetrics = {
		pad = 10,
		gap = 4,
		title = rTitleFont + 10,
		names = rNamesFont * 6 + 8,
		total = rTitleFont + 12,
		badge = rBadgeFont + 9,
		extra = rExtraFont + 10,
		hint = (rHintFont + 3) * 2,
		try = math.max(pxOf(44), rTitleFont + 26),
	}
	local rm = rect.resultMetrics
	local resultNeedH = 6 + rm.title + 6 + rm.names + rm.gap
		+ rm.total + rm.gap + rm.badge + rm.gap + rm.extra + rm.gap
		+ rm.hint + rm.gap + rm.try + rm.pad
	local resultW = compact and rect.usableW or math.max(pxOf(330), pxOf(300))
	local resultH = math.max(pxOf(300), resultNeedH)
	rect.result = {
		x = compact and rect.usableX0 or (rect.usableX1 - resultW),
		y = rect.usableY0 + (compact and 0 or pxOf(62)),
		w = resultW,
		h = math.min(resultH, rect.usableH - (compact and pxOf(120) or 0)),
	}
	if compact then
		-- compact: start BELOW the header stack so the result card never draws over the stats card
		-- or the menu row (overlapping panels were one of the reported bugs).
		rect.result.y = headerBottom + 8
		-- How much room to leave for the bottom action cluster. Normally the card keeps clear of it.
		-- A short landscape window (844x390) has ~236 px of column and the card needs ~290, so on
		-- those sizes the card takes the whole column and covers the cluster. That is a deliberate
		-- trade: the card is the only thing the player needs while a result is up, it carries its
		-- own Try Again button, and a clipped result is worse than a covered shortcut.
		local columnH = rect.usableY1 - rect.result.y
		local reserve = pxOf(104)
		if columnH - reserve < resultNeedH then
			-- no room for both: give the card everything, and recover a little by tucking it up
			-- against the header instead of leaving an 8 px gap it cannot afford.
			reserve = 0
			rect.result.y = headerBottom
			columnH = rect.usableY1 - rect.result.y
		end
		rect.result.h = math.max(pxOf(200), math.min(resultH, columnH - reserve))
		-- A short landscape window has very little vertical room left over. When the card cannot
		-- hold its stack at full size, drop the two optional lines (the personal-best badge and the
		-- hint) rather than letting the fixed rows collide. The numbers -- breakdown, total and Try
		-- Again -- are what the card exists for, and they are never sacrificed.
		local stackWithoutOptional = resultNeedH - rm.badge - rm.gap - rm.extra - rm.gap - rm.hint - rm.gap
		if rect.result.h < stackWithoutOptional then
			rect.resultMetrics.dropOptional = true
			rect.resultMetrics.dropBadge = true
		elseif rect.result.h < resultNeedH then
			rect.resultMetrics.dropBadge = true
		end
	end

	-- goal + guide strip positions are built above, as part of the left-edge status stack
	-- (rect.status -> rect.exploring -> rect.goal -> rect.guide). They are deliberately NOT
	-- recomputed here: the previous duplicate block re-anchored them to rect.notice and re-created
	-- the overlap this stack exists to prevent.

	-- ---- keyboard hint: bottom centre, above the action row ----
	rect.hint = {
		x = rect.usableX0,
		y = rect.usableY1 - actionH - pxOf(26),
		w = math.max(rect.usableW - actionW - pxOf(24), pxOf(200)),
		h = pxOf(18),
	}

	-- ---- modals: sized to the usable rect, with the row maths derived from the same height ----
	local modalW = math.min(pxOf(580), rect.usableW)
	local modalH = math.min(pxOf(460), rect.usableH)
	rect.modal = {
		x = math.floor((W - modalW) / 2),
		y = math.max(rect.usableY0, math.floor((H - modalH) / 2)),
		w = modalW,
		h = modalH,
	}
	-- shop: one row per upgrade; the rows must fit inside modalH minus header/footer
	local rowCount = #Config.Upgrades.order
	local innerTop = pxOf(56)
	local innerBottom = pxOf(46)
	local rowSpace = rect.modal.h - innerTop - innerBottom
	local rowGap = pxOf(6)
	local rowH = math.floor((rowSpace - rowGap * (rowCount - 1)) / rowCount)
	rect.shopRow = { y0 = rect.modal.y + innerTop, h = rowH, gap = rowGap, w = rect.modal.w - pxOf(20) }

	rect.touchOnly = touchOnly
	return rect
end

function UI.create(cb)
	-- Every callback the UI can raise gets a no-op default. A missing handler must never throw from
	-- inside a button's Activated handler (that is how a "dead button" becomes a broken screen), and
	-- the tests drive this widget tree with no client attached at all.
	cb = cb or {}
	for _, name in ipairs({
		"onLaunch", "onReset", "onExitLauncher", "onEnterLauncher", "onNudge", "onBuy",
		"onClick", "onReducedMotion", "onMuteAudio", "onMuteMusic", "onCycleCosmetic",
	}) do
		if cb[name] == nil then
			cb[name] = function() end
		end
	end
	local player = Players.LocalPlayer
	local isTouch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	local gui = new("ScreenGui", {
		Name = "CrashLabUI",
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = 10,
		-- TRUE on purpose: the GUI then spans the whole viewport and computeLayout() applies the
		-- topbar / safe-area inset exactly ONCE. With IgnoreGuiInset = false Roblox offsets the
		-- whole GUI below the topbar AND our inset would push it down again (double-counted).
		IgnoreGuiInset = true,
		Parent = player:WaitForChild("PlayerGui"),
	})

	local ui = {
		gui = gui,
		hold = { yaw = 0, pitch = 0, power = 0 },
		holdSince = { yaw = 0, pitch = 0, power = 0 },
		isTouch = isTouch,
		layout = nil,
		state = "Loading",
	}
	local compact = false
	local scale = 1
	local bannerFrame, bannerLabel

	-- Public pixel scale. NOTE: this used to be the ONLY definition, as ui.px - and the layout
	-- functions below called a bare px(...), which resolved to nothing and raised "attempt to
	-- call a nil value" on the first one that ran. px() below is the local those functions
	-- actually reach; ui.px stays for callers that go through the table.
	function ui.px(n)
		return math.floor(n * scale + 0.5)
	end

	local function px(n)
		return math.floor(n * scale + 0.5)
	end

	-------------------------------------------------------------------------------------------------
	-- primitives
	-------------------------------------------------------------------------------------------------
	local function frame(name, solid, parent)
		local f = new("Frame", {
			Name = name,
			AnchorPoint = Vector2.new(0, 0),
			BackgroundColor3 = NAVY,
			BackgroundTransparency = solid and 0.08 or 1,
			BorderSizePixel = 0,
			Parent = parent or gui,
		})
		if solid then
			corner(10).Parent = f
			border(Color3.fromRGB(38, 62, 110), 2).Parent = f
		end
		return f
	end

	local function label(parent, text, textSize, color, font, xAlign)
		return new("TextLabel", {
			BackgroundTransparency = 1,
			Text = text,
			TextSize = textSize,
			TextColor3 = color or WHITE,
			Font = font or TEXT_FONT,
			TextXAlignment = xAlign or Enum.TextXAlignment.Center,
			TextWrapped = true,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Parent = parent,
		})
	end

	local function button(parent, text, color, textSize)
		local b = new("TextButton", {
			Text = text,
			BackgroundColor3 = color,
			TextColor3 = WHITE,
			Font = TEXT_FONT,
			TextSize = textSize or 20,
			AutoButtonColor = true,
			BorderSizePixel = 0,
			TextWrapped = true,
			Parent = parent,
		}, { corner(8), border(Color3.fromRGB(0, 0, 0), 2) })
		-- Uniform press feedback: every button gets its own listener, so a new button can never
		-- be added silently without a click. The sound itself (and its rate limiting) lives in
		-- Sfx.lua; this only reports that a press happened.
		b.Activated:Connect(function()
			if cb.onClick then
				cb.onClick(b)
			end
		end)
		return b
	end

	-- Places a child inside a parent rect with explicit pixel offsets, so nothing can drift outside.
	local function place(inst, rect, x, y, w, h)
		inst.AnchorPoint = Vector2.new(0, 0)
		inst.Position = UDim2.fromOffset(rect.x + (x or 0), rect.y + (y or 0))
		inst.Size = UDim2.fromOffset(w or rect.w, h or rect.h)
	end

	-------------------------------------------------------------------------------------------------
	-- stats card (top centre)
	-------------------------------------------------------------------------------------------------
	local stats = frame("Stats", true)
	local _statsAccent = new("Frame", {
		Name = "Accent",
		BackgroundColor3 = YELLOW,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(10, 0),
		Size = UDim2.new(0, 46, 0, 3),
		Parent = stats,
	}, { corner(2) })
	local function cell(index, title)
		local f = new("Frame", {
			BackgroundTransparency = 1,
			Position = UDim2.new((index - 1) / 3, 0, 0, 0),
			Size = UDim2.new(1 / 3, 0, 1, 0),
			Parent = stats,
		})
		local t = label(f, title, 13, MUTED)
		t.Position = UDim2.new(0, 0, 0, 4)
		t.Size = UDim2.new(1, 0, 0, 14)
		local value = label(f, "0", 24, WHITE, TITLE_FONT)
		value.Position = UDim2.new(0, 0, 0, 18)
		value.Size = UDim2.new(1, 0, 0, 32)
		value.TextTruncate = Enum.TextTruncate.None
		return value, t
	end
	local coinsLabel, coinsTitle = cell(1, "COINS")
	local scoreLabel, scoreTitle = cell(2, "RUN SCORE")
	local distLabel, distTitle = cell(3, "DISTANCE")
	ui.statsHidden = false

	-------------------------------------------------------------------------------------------------
	-- menu row
	-------------------------------------------------------------------------------------------------
	local menu = frame("Menu", false)
	local shopBtn = button(menu, "  UPGRADES", BLUE, 16)
	local progressionBtn = button(menu, "  PROGRESSION", BLUE, 16)
	local petsBtn = button(menu, "PETS", YELLOW, 15)
	petsBtn.TextColor3 = Color3.fromRGB(24, 28, 36)
	local infoBtn = button(menu, "RECORDS & HELP", GREY, 15)

	-- Original UI icon for Upgrades: orange spring coils + chunky wrench badge
	local upgIcon = new("Frame", {
		Name = "UpgradesIcon",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(6, 0),
		Size = UDim2.new(0, 20, 1, 0),
		Parent = shopBtn,
	})
	for i = 1, 3 do
		new("Frame", {
			BackgroundColor3 = ORANGE,
			BorderSizePixel = 0,
			Position = UDim2.new(0, 1, 0.5, -8 + (i - 1) * 5),
			Size = UDim2.fromOffset(8, 3),
			Parent = upgIcon,
		}, { new("UICorner", { CornerRadius = UDim.new(1, 0) }) })
	end
	new("Frame", {
		BackgroundColor3 = YELLOW,
		BorderSizePixel = 0,
		Position = UDim2.new(0, 11, 0.5, -7),
		Size = UDim2.fromOffset(6, 14),
		Parent = upgIcon,
	}, { new("UICorner", { CornerRadius = UDim.new(0, 2) }) })

	-- Original UI icon for Progression: upward arrow + yellow coin badge
	local progIcon = new("Frame", {
		Name = "ProgressionIcon",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(6, 0),
		Size = UDim2.new(0, 20, 1, 0),
		Parent = progressionBtn,
	})
	new("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 0, 0.5, -9),
		Size = UDim2.fromOffset(10, 18),
		Font = TITLE_FONT,
		Text = "^",
		TextColor3 = GREEN,
		TextSize = 18,
		Parent = progIcon,
	})
	new("Frame", {
		BackgroundColor3 = YELLOW,
		BorderSizePixel = 0,
		Position = UDim2.new(0, 9, 0.5, -6),
		Size = UDim2.fromOffset(10, 10),
		Parent = progIcon,
	}, {
		new("UICorner", { CornerRadius = UDim.new(1, 0) }),
		new("UIStroke", { Color = ORANGE, Thickness = 1.5 }),
	})
	local shopBadge = new("Frame", {
		Name = "ShopBadge",
		BackgroundColor3 = YELLOW,
		BorderSizePixel = 0,
		Size = UDim2.fromOffset(14, 14),
		Visible = false,
		Parent = shopBtn,
	}, { corner(7) })

	-------------------------------------------------------------------------------------------------
	-- save notice + badge
	-------------------------------------------------------------------------------------------------
	local notice = frame("SaveNotice", true)
	notice.BackgroundColor3 = Color3.fromRGB(96, 62, 10)
	notice.Visible = false
	local noticeLabel = label(notice, "", 14, AMBER_TEXT, TEXT_FONT, Enum.TextXAlignment.Left)
	noticeLabel.Position = UDim2.fromOffset(10, 0)
	noticeLabel.Size = UDim2.new(1, -48, 1, 0)
	noticeLabel.TextWrapped = true
	noticeLabel.TextTruncate = Enum.TextTruncate.None
	local noticeClose = button(notice, CLOSE_GLYPH, GREY, 16)
	local saveBadge = button(gui, "Not saving", Color3.fromRGB(150, 104, 16), 13)
	saveBadge.Visible = false

	-------------------------------------------------------------------------------------------------
	-- goal + guide strips
	-------------------------------------------------------------------------------------------------
	local goal = frame("Goal", false)
	local goalLabel = label(goal, "", 15, AMBER_TEXT, TEXT_FONT, Enum.TextXAlignment.Left)
	goalLabel.Size = UDim2.fromScale(1, 1)
	-- Wrap rather than ellipsis: the next objective is the one line that tells the player what to
	-- do next, so "Next: hit 5 props in one r..." is worse than two shorter lines.
	goalLabel.TextWrapped = true
	goalLabel.TextTruncate = Enum.TextTruncate.None

	-------------------------------------------------------------------------------------------------
	-- session scoreboard (name + best score this session; nothing persists)
	-------------------------------------------------------------------------------------------------
	local board = frame("Scoreboard", true)
	board.Visible = false
	local boardTitle = label(board, "THIS SERVER", 13, YELLOW, TEXT_FONT, Enum.TextXAlignment.Left)
	local boardRows = {}
	for i = 1, BOARD_MAX_ROWS do
		-- Created once and reused: rebuilding labels on every score change would leak instances and
		-- make the panel flicker.
		local row = label(board, "", 13, WHITE, TEXT_FONT, Enum.TextXAlignment.Left)
		row.TextTruncate = Enum.TextTruncate.AtEnd
		boardRows[i] = { label = row, name = "", score = "", mine = false, used = false }
	end

	local guide = frame("Guide", true)
	guide.Visible = false
	local guideLabel = label(guide, "", 15, WHITE, TEXT_FONT, Enum.TextXAlignment.Left)
	guideLabel.Position = UDim2.fromOffset(10, 0)
	guideLabel.Size = UDim2.new(1, -44, 1, 0)
	local guideClose = button(guide, CLOSE_GLYPH, GREY, 14)
	guideClose.AnchorPoint = Vector2.new(1, 0)
	guideClose.Size = UDim2.fromOffset(24, 24)

	-------------------------------------------------------------------------------------------------
	-- aim panel (bottom left)
	-------------------------------------------------------------------------------------------------
	local aim = frame("AimPanel", true)
	local contractBtns = {}
	local selectedContractId = nil
	local function renderContractBtns()
		if not (Config.Contracts and Config.Contracts.order) then
			return
		end
		for _, cid in ipairs(Config.Contracts.order) do
			local btn = contractBtns[cid]
			local item = Config.Contracts.items[cid]
			if btn and item then
				local active = (selectedContractId == cid)
				local badge = active and "[ON]" or (cid == "pinShot" and "[P]" or "[C]")
				btn.Text = string.format("%s %s", badge, item.shortLabel or item.name)
				btn.BackgroundColor3 = active and GREEN or Color3.fromRGB(48, 56, 74)
				btn.TextColor3 = active and Color3.fromRGB(20, 24, 32) or WHITE
			end
		end
	end
	if Config.Contracts and Config.Contracts.order then
		for _, cid in ipairs(Config.Contracts.order) do
			local item = Config.Contracts.items[cid]
			local cbtn = button(aim, item.shortLabel or item.name, Color3.fromRGB(48, 56, 74), 12)
			cbtn.Name = "Contract_" .. cid
			cbtn.TextWrapped = false
			cbtn.Activated:Connect(function()
				selectedContractId = (selectedContractId == cid) and nil or cid
				renderContractBtns()
				if cb.onSelectContract then
					cb.onSelectContract(selectedContractId)
				end
			end)
			contractBtns[cid] = cbtn
		end
		renderContractBtns()
	end
	function ui.setContract(cid)
		selectedContractId = cid
		renderContractBtns()
	end
	local aimTitle = label(aim, "AIM", 13, YELLOW, TEXT_FONT, Enum.TextXAlignment.Left)
	local yawLabel, pitchLabel, powerLabel
	local aimRows = {}
	local function holdButton(parent, axis, dir)
		-- `parent` is the ROW. These used to be created straight into `aim` while layoutAim
		-- positioned them at row-relative coordinates, so they landed in the wrong place and the
		-- ANGLE buttons fell outside the panel entirely (the angle row sits lowest, so its buttons
		-- were the ones clipped away). Parenting to the row makes the positions mean what they say.
		local b = button(parent, dir < 0 and "-" or "+", BLUE, 22)
		b.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				ui.hold[axis] = dir
				ui.holdSince[axis] = os.clock()
				cb.onNudge(axis, dir * Config.Aim.quantum)
			end
		end)
		return b
	end
	local function buildAimRow(index, title, axis, initial)
		local row = new("Frame", { BackgroundTransparency = 1, Parent = aim })
		local t = label(row, title, 13, YELLOW, TEXT_FONT, Enum.TextXAlignment.Left)
		local minus = holdButton(row, axis, -1)
		local value = label(row, initial, 20, WHITE, TITLE_FONT)
		value.TextTruncate = Enum.TextTruncate.None
		local plus = holdButton(row, axis, 1)
		aimRows[axis] = { row = row, title = t, minus = minus, value = value, plus = plus }
		return value
	end
	-- Renamed from YAW / PITCH to DIRECTION / ANGLE (brief §4).
	yawLabel = buildAimRow(1, "DIRECTION", "yaw", "0 deg")
	pitchLabel = buildAimRow(2, "ANGLE", "pitch", "25 deg")
	-- Power/distance: a third axis the operator can set. It changes reach only, never scoring.
	powerLabel = buildAimRow(3, "POWER / DISTANCE", "power", "50%")

	-------------------------------------------------------------------------------------------------
	-- Touch aiming surfaces: a bounded drag pad and a labelled Power slider.
	--
	-- These are created for every device but only SHOWN on touch (see applyLayout), because a mouse
	-- looks at the barrel while a thumb cannot. They are deliberately separate frames rather than
	-- scaled-down desktop widgets, and each one reports its own on-screen rect through
	-- ui.touchRegions() so the input layer can arbitrate ownership against the real geometry
	-- instead of guessing from a constant.
	-------------------------------------------------------------------------------------------------
	local touchPad = frame("AimPad", true)
	touchPad.BackgroundColor3 = Color3.fromRGB(10, 16, 28)
	touchPad.BackgroundTransparency = 0.35
	touchPad.Visible = false
	local touchPadLabel = label(touchPad, "DRAG TO AIM", 13, Color3.fromRGB(150, 180, 220), TEXT_FONT)
	touchPadLabel.TextWrapped = false
	touchPadLabel.TextTruncate = Enum.TextTruncate.None
	local touchPadHint = label(touchPad, "\u{2194} direction   \u{2195} angle", 13, MUTED, TEXT_FONT)
	touchPadHint.TextWrapped = false

	local powerTrack = frame("PowerTrack", true)
	powerTrack.BackgroundColor3 = Color3.fromRGB(14, 22, 38)
	powerTrack.BackgroundTransparency = 0.2
	powerTrack.Visible = false
	local powerFill = frame("PowerFill", true)
	powerFill.Parent = powerTrack
	powerFill.BackgroundColor3 = GREEN
	powerFill.BackgroundTransparency = 0.15
	local powerKnob = frame("PowerKnob", true)
	powerKnob.Parent = powerTrack
	powerKnob.BackgroundColor3 = WHITE
	powerKnob.BackgroundTransparency = 0
	local powerTitle = label(powerTrack, "POWER", 13, YELLOW, TEXT_FONT, Enum.TextXAlignment.Left)
	powerTitle.TextWrapped = false
	local powerValue = label(powerTrack, "50%", 16, WHITE, TITLE_FONT, Enum.TextXAlignment.Right)
	powerValue.TextWrapped = false

	-- Launch and Exit used to BOTH live in the aim panel as well as the action cluster, which put two
	-- "Launch" buttons on screen at once while aiming. Exactly one primary launch control now exists
	-- per layout (see ui.primaryLaunch): the large right-side "Launch Buster" on a wide window, and
	-- the compact in-panel button on a phone / small window. The in-panel copy is created here but
	-- its visibility is driven by that one rule, and it is the SAME single instance -- there is still
	-- exactly one onLaunch connection per button, so no launch can ever be fired twice.
	local aimActions = new("Frame", { Name = "AimActions", BackgroundTransparency = 1, Parent = aim })
	local aimLaunch = button(aimActions, "Launch Buster", GREEN, 17)
	local aimExit = button(aimActions, "Exit Launcher", GREY, 13)
	aimLaunch.Activated:Connect(function()
		cb.onLaunch()
	end)
	aimExit.Activated:Connect(function()
		cb.onExitLauncher()
	end)

	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			ui.hold.yaw = 0
			ui.hold.pitch = 0
			ui.hold.power = 0
		end
	end)

	-------------------------------------------------------------------------------------------------
	-- action cluster (bottom right)
	-------------------------------------------------------------------------------------------------
	local actions = frame("Actions", false)
	local launchBtn = button(actions, "Launch Buster", GREEN, 24)
	local resetBtn = button(actions, "Reset Run", ORANGE, 17)
	launchBtn.Activated:Connect(function()
		cb.onLaunch()
	end)
	resetBtn.Activated:Connect(function()
		cb.onReset()
	end)

	local hint = frame("Hint", false)
	local hintLabel = label(hint, "Drag to aim  |  Q/E  Z/X  [ ]  |  F launch", 13, MUTED, TEXT_FONT, Enum.TextXAlignment.Right)
	hintLabel.Size = UDim2.fromScale(1, 1)

	-------------------------------------------------------------------------------------------------
	-- launcher prompt (exploring mode)
	-------------------------------------------------------------------------------------------------
	-- Shown whenever the player is walking around and standing near the launcher. It is a real
	-- button, so it works with mouse, touch and gamepad (Activated fires for all three), and it is
	-- the only thing that enters aiming mode.
	local prompt = frame("LauncherPrompt", true)
	prompt.Visible = false
	prompt.BackgroundColor3 = Color3.fromRGB(24, 32, 54)
	local promptLabel = label(prompt, "USE LAUNCHER", 18, WHITE, TITLE_FONT)
	local promptSub = label(prompt, "", 12, Color3.fromRGB(200, 214, 255), TEXT_FONT)
	local useBtn = button(prompt, "Use Launcher", GREEN, 18)
	useBtn.Activated:Connect(function()
		cb.onEnterLauncher()
	end)
	local promptKeyHint = label(prompt, "E", 14, YELLOW, TITLE_FONT)

	local exploringBanner = label(gui, "Walk to the launcher and press E  |  Drag to look around", 14, Color3.fromRGB(220, 232, 255), TEXT_FONT)
	exploringBanner.Visible = false
	exploringBanner.BackgroundColor3 = Color3.fromRGB(16, 22, 38)
	exploringBanner.BackgroundTransparency = 0.25
	corner(8).Parent = exploringBanner

	-------------------------------------------------------------------------------------------------
	-- compact aim toggle
	-------------------------------------------------------------------------------------------------
	local aimToggle = button(gui, "AIM", BLUE, 17)
	aimToggle.Visible = false
	local aimOpen = true
	aimToggle.Activated:Connect(function()
		aimOpen = not aimOpen
		aim.Visible = aimOpen
		aimToggle.Text = aimOpen and "HIDE AIM" or "AIM"
	end)

	-------------------------------------------------------------------------------------------------
	-- modal backdrop + shop + help
	-------------------------------------------------------------------------------------------------
	local backdrop = new("TextButton", {
		Name = "ModalBackdrop",
		Text = "",
		AutoButtonColor = false,
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.45,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		Visible = false,
		Parent = gui,
	})

	local shop = frame("Shop", true)
	shop.Visible = false
	local shopTitle = label(shop, "UPGRADE BAY", 24, YELLOW, TITLE_FONT, Enum.TextXAlignment.Left)
	local shopCoins = label(shop, "0 coins", 17, WHITE, TITLE_FONT, Enum.TextXAlignment.Right)
	local shopClose = button(shop, CLOSE_GLYPH, RED, 20)
	local shopNote = label(shop, "", 13, AMBER_TEXT, TEXT_FONT, Enum.TextXAlignment.Left)

	local rows = {}
	for _, id in ipairs(Config.Upgrades.order) do
		local item = Config.Upgrades.items[id]
		local row = new("Frame", { BackgroundColor3 = NAVY_LIGHT, BorderSizePixel = 0, Parent = shop }, { corner(8) })
		local nameLabel = label(row, item.name, 18, WHITE, TITLE_FONT, Enum.TextXAlignment.Left)
		local blurbLabel = label(row, item.blurb, 13, YELLOW, TEXT_FONT, Enum.TextXAlignment.Left)
		local effect = label(row, "", 13, MUTED, TEXT_FONT, Enum.TextXAlignment.Left)
		local pips = {}
		for p = 1, Config.Upgrades.maxTier do
			pips[p] = new("Frame", { BackgroundColor3 = GREY, BorderSizePixel = 0, Parent = row }, { corner(10) })
		end
		local buy = button(row, "BUY", GREEN, 18)
		buy.Activated:Connect(function()
			cb.onBuy(id)
		end)
		rows[id] = { row = row, name = nameLabel, blurb = blurbLabel, effect = effect, pips = pips, buy = buy }
	end

	local progressionToggle = button(shop, "Progression", BLUE, 14)
	progressionToggle.Name = "ProgressionToggle"
	progressionToggle.Position = UDim2.new(0, 10, 1, -38)
	progressionToggle.Size = UDim2.fromOffset(120, 34)
	local progressionRows = {}
	local showingProgression = false
	local confirmRebirth = false
	local rebirthLabel = ""
	local rebirthConfirmLabel = "Confirm rebirth: reset ALL coins and power levels"
	for _, id in ipairs({ "powerLevel", "petTier", "rebirths" }) do
		local action = button(shop, "", BLUE, 15)
		action.Name = id
		action.Visible = false
		action.TextWrapped = true
		action.Activated:Connect(function()
			if id == "rebirths" and not confirmRebirth then
				confirmRebirth = true
				action.Text = rebirthConfirmLabel
				return
			end
			confirmRebirth = false
			if id == "rebirths" then action.Text = rebirthLabel end
			cb.onBuy(id)
		end)
		progressionRows[id] = action
	end
	-- Small Safety Duck UI thumbnail on the Pet card
	local duckThumb = new("Frame", {
		Name = "SafetyDuckThumb",
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 8, 0.5, -18),
		Size = UDim2.fromOffset(36, 36),
		Parent = progressionRows.petTier,
	})
	new("Frame", {
		BackgroundColor3 = YELLOW,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(6, 12),
		Size = UDim2.fromOffset(22, 18),
		Parent = duckThumb,
	}, { new("UICorner", { CornerRadius = UDim.new(1, 0) }) })
	new("Frame", {
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(9, 6),
		Size = UDim2.fromOffset(16, 8),
		Parent = duckThumb,
	}, { new("UICorner", { CornerRadius = UDim.new(1, 0) }) })
	new("Frame", {
		BackgroundColor3 = ORANGE,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(25, 16),
		Size = UDim2.fromOffset(9, 5),
		Parent = duckThumb,
	}, { new("UICorner", { CornerRadius = UDim.new(0, 2) }) })

	local function setShopTab(showProg)
		showingProgression = showProg == true
		confirmRebirth = false
		progressionToggle.Text = showingProgression and "Upgrades" or "Progression"
		for _, entry in pairs(rows) do entry.row.Visible = not showingProgression end
		for _, action in pairs(progressionRows) do action.Visible = showingProgression end
		shopNote.Visible = true
		if showingProgression then
			shopNote.Text = "Shot Power = this launch only. Power Lv = persists until rebirth."
		else
			shopNote.Text = "Upgrades apply on your next launch and persist across rebirths."
		end
	end
	progressionToggle.Activated:Connect(function()
		setShopTab(not showingProgression)
	end)

	local info = frame("Info", true)
	info.Visible = false

	-- Pet Dispenser modal (Hatch 1, Hatch 3, Auto Hatch, Odds, Reveal + Skip + Equip)
	local dispenserModal = frame("PetDispenserModal", true)
	dispenserModal.Visible = false
	dispenserModal.AnchorPoint = Vector2.new(0.5, 0.5)
	dispenserModal.Position = UDim2.fromScale(0.5, 0.5)
	dispenserModal.Size = UDim2.new(0.92, 0, 0.82, 0)
	local dispTitle = label(dispenserModal, "PET DISPENSER", 22, YELLOW, TITLE_FONT, Enum.TextXAlignment.Left)
	dispTitle.Position = UDim2.fromOffset(16, 12)
	dispTitle.Size = UDim2.new(1, -70, 0, 28)
	local dispClose = button(dispenserModal, "X", RED, 18)
	dispClose.Position = UDim2.new(1, -48, 0, 10)
	dispClose.Size = UDim2.fromOffset(38, 34)
	local dispBalance = label(dispenserModal, "Coins: 0 | Bag: 0/24", 15, WHITE, TEXT_FONT, Enum.TextXAlignment.Left)
	dispBalance.Position = UDim2.fromOffset(16, 44)
	dispBalance.Size = UDim2.new(1, -32, 0, 22)
	local dispOdds = label(dispenserModal, "", 13, Color3.fromRGB(205, 215, 235), TEXT_FONT, Enum.TextXAlignment.Left)
	dispOdds.Position = UDim2.fromOffset(16, 68)
	dispOdds.Size = UDim2.new(1, -32, 0, 56)
	dispOdds.TextWrapped = true
	if Config.PetDispenser and Config.PetDispenser.order then
		local lines = {}
		for _, pid in ipairs(Config.PetDispenser.order) do
			local p = Config.PetDispenser.pets[pid]
			table.insert(lines, string.format("%s (%s): %d%% | x%.2f coins", p.name, p.rarity, p.weight, p.multiplier))
		end
		dispOdds.Text = table.concat(lines, "\n")
	end
	local hatch1Btn = button(dispenserModal, "Hatch 1 (150)", BLUE, 16)
	hatch1Btn.Position = UDim2.new(0, 16, 0, 132)
	hatch1Btn.Size = UDim2.new(0.47, -12, 0, 44)
	local hatch3Btn = button(dispenserModal, "Hatch 3 (450)", GREEN, 16)
	hatch3Btn.Position = UDim2.new(0.51, 0, 0, 132)
	hatch3Btn.Size = UDim2.new(0.47, -12, 0, 44)
	local autoBatch = 1
	local autoLimit = 3
	local autoActive = false
	local autoRemaining = 0
	local autoBtn = button(dispenserModal, "Auto Hatch: 1x3 (Max 450)", Color3.fromRGB(58, 66, 86), 14)
	autoBtn.Position = UDim2.new(0, 16, 0, 184)
	autoBtn.Size = UDim2.new(0.62, -16, 0, 40)
	local autoStartBtn = button(dispenserModal, "Start Auto", ORANGE, 15)
	autoStartBtn.Position = UDim2.new(0.64, 0, 0, 184)
	autoStartBtn.Size = UDim2.new(0.34, -12, 0, 40)
	local dispStatus = label(dispenserModal, "Ready to hatch!", 14, YELLOW, TEXT_FONT, Enum.TextXAlignment.Left)
	dispStatus.Position = UDim2.fromOffset(16, 232)
	dispStatus.Size = UDim2.new(1, -32, 0, 56)
	dispStatus.TextWrapped = true
	local dispEquipBtn = button(dispenserModal, "Equip Last", GREEN, 15)
	dispEquipBtn.Position = UDim2.new(0, 16, 1, -54)
	dispEquipBtn.Size = UDim2.new(0.47, -12, 0, 40)
	dispEquipBtn.Visible = false
	local dispSkipBtn = button(dispenserModal, "Skip", GREY, 15)
	dispSkipBtn.Position = UDim2.new(0.51, 0, 1, -54)
	dispSkipBtn.Size = UDim2.new(0.47, -12, 0, 40)
	dispSkipBtn.Visible = false
	local lastHatchedUid = nil

	-- Pets Inventory modal
	local petsModal = frame("PetsInventoryModal", true)
	petsModal.Visible = false
	petsModal.AnchorPoint = Vector2.new(0.5, 0.5)
	petsModal.Position = UDim2.fromScale(0.5, 0.5)
	petsModal.Size = UDim2.new(0.92, 0, 0.82, 0)
	local petsTitle = label(petsModal, "PET INVENTORY", 22, YELLOW, TITLE_FONT, Enum.TextXAlignment.Left)
	petsTitle.Position = UDim2.fromOffset(16, 12)
	petsTitle.Size = UDim2.new(1, -70, 0, 28)
	local petsClose = button(petsModal, "X", RED, 18)
	petsClose.Position = UDim2.new(1, -48, 0, 10)
	petsClose.Size = UDim2.fromOffset(38, 34)
	local petsSummary = label(petsModal, "Active multiplier: x1.00", 15, WHITE, TEXT_FONT, Enum.TextXAlignment.Left)
	petsSummary.Position = UDim2.fromOffset(16, 44)
	petsSummary.Size = UDim2.new(1, -32, 0, 24)
	local petsListFrame = new("ScrollingFrame", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(12, 74),
		Size = UDim2.new(1, -24, 1, -86),
		CanvasSize = UDim2.fromOffset(0, 0),
		ScrollBarThickness = 6,
		Parent = petsModal,
	})
	local infoTitle = label(info, "RECORDS & HELP", 24, YELLOW, TITLE_FONT, Enum.TextXAlignment.Left)
	local infoClose = button(info, CLOSE_GLYPH, RED, 20)
	local bestsTitle = label(info, "BEST RUNS", 14, MUTED, TEXT_FONT, Enum.TextXAlignment.Left)
	local bestsText = label(info, "", 16, WHITE, TEXT_FONT, Enum.TextXAlignment.Left)
	local helpTitle = label(info, "HOW SCORING WORKS", 14, MUTED, TEXT_FONT, Enum.TextXAlignment.Left)
	local helpLabel = label(info, "", 14, Color3.fromRGB(220, 230, 255), TEXT_FONT, Enum.TextXAlignment.Left)
	local ex = Scoring.examples()
	local tierEx = Scoring.tierExample and Scoring.tierExample() or nil
	local tierLine = "Crates pay by distance:"
	for _, t in ipairs(Config.Scoring.crateTiers or {}) do
		tierLine = tierLine .. string.format("  %s %d", t.id, t.points)
	end
	local helpLines = {
		"Score = floor(distance x 2) + props + landing + sign",
		-- A flat "Crate 50" line would now be WRONG: the value depends on the stack. State the
		-- per-tier rates and show a mixed example so the sum-of-values rule is visible in-game.
		tierLine,
		string.format("Pin %d  |  Sign %s", Config.Scoring.pin, commas(Config.Scoring.sign)),
		string.format("Landing: Bronze %d, Silver %d, Gold %d (one only)", Config.Scoring.landing.Bronze, Config.Scoring.landing.Silver, Config.Scoring.landing.Gold),
		"Each prop scores once per run. Coins = ceil(score / 10)",
		string.format("Example: %s = %s pts = %d coins", ex[1].text, commas(ex[1].result.total), ex[1].result.coins),
		string.format("Example: %s = %s pts = %d coins", ex[2].text, commas(ex[2].result.total), ex[2].result.coins),
	}
	if tierEx then
		helpLines[#helpLines + 1] = string.format("Mixed: %s = %s pts", tierEx.text, commas(tierEx.result.total))
	end
	local tail = {
		"Break the final sign to unlock the Golden Hardhat.",
		"",
		"CONTROLS",
		"Walk up to the launcher and press E (or tap Use Launcher).",
		"While aiming: drag to aim, or use the - / + buttons.",
		"Q/E = direction, Z/X = angle, [ and ] = power.",
		"F or Enter = launch. Esc = leave the launcher.",
	}
	for _, line in ipairs(tail) do
		helpLines[#helpLines + 1] = line
	end
	helpLabel.Text = table.concat(helpLines, "\n")
	-- OUTFIT: cycles the three original cosmetics. Session-only by design, so the button is the
	-- whole UI - there is no shop entry, no purchase and no save.
	local outfitBtn = button(info, "OUTFIT: ...", GREY, 15)
	local outfitLabel = label(info, "", 12, MUTED, TEXT_FONT, Enum.TextXAlignment.Left)
	local reducedBtn = button(info, "MOTION: ON", GREY, 15)
	local reduced = false
	reducedBtn.Activated:Connect(function()
		reduced = not reduced
		reducedBtn.Text = reduced and "MOTION: OFF" or "MOTION: ON"
		reducedBtn.BackgroundColor3 = reduced and GREEN or GREY
		cb.onReducedMotion(reduced)
	end)

	-- Sound: one honest status line plus TWO INDEPENDENT mutes - effects and music. The status
	-- line is filled from Sfx.summary(), so this panel can never claim the game has audio it does
	-- not have, and the music button reports the music layer's own state.
	local audioLabel = label(info, "", 12, MUTED, TEXT_FONT, Enum.TextXAlignment.Left)
	audioLabel.TextWrapped = false
	local audioBtn = button(info, "SOUND: ON", GREY, 15)
	local musicBtn = button(info, "MUSIC: ON", GREY, 15)
	local muted = false
	local musicMuted = false
	audioBtn.Activated:Connect(function()
		muted = not muted
		audioBtn.Text = muted and "SOUND: OFF" or "SOUND: ON"
		audioBtn.BackgroundColor3 = muted and GREY or GREEN
		if cb.onMuteAudio then
			cb.onMuteAudio(muted)
		end
	end)
	musicBtn.Activated:Connect(function()
		musicMuted = not musicMuted
		musicBtn.Text = musicMuted and "MUSIC: OFF" or "MUSIC: ON"
		musicBtn.BackgroundColor3 = musicMuted and GREY or GREEN
		if cb.onMuteMusic then
			cb.onMuteMusic(musicMuted)
		end
	end)
	outfitBtn.Activated:Connect(function()
		if cb.onCycleCosmetic then
			cb.onCycleCosmetic()
		end
	end)

	-- Both buttons live in the info panel; layoutInfoModal positions them.
	ui.outfitButton = outfitBtn
	ui.outfitLabel = outfitLabel
	ui.musicButton = musicBtn
	ui.audioButton = audioBtn
	ui.audioLabel = audioLabel

	-------------------------------------------------------------------------------------------------
	-- result card
	-------------------------------------------------------------------------------------------------
	local result = frame("Result", true)
	result.Visible = false
	local resultTitle = label(result, "RUN COMPLETE", 19, YELLOW, TITLE_FONT)
	local resultNames = label(result, "", 14, MUTED, TEXT_FONT, Enum.TextXAlignment.Left)
	local resultValues = label(result, "", 14, WHITE, TEXT_FONT, Enum.TextXAlignment.Right)
	local resultTotal = label(result, "", 20, WHITE, TITLE_FONT)
	local bestBadge = label(result, "NEW BEST", 13, Color3.fromRGB(255, 226, 150), TEXT_FONT, Enum.TextXAlignment.Left)
	bestBadge.BackgroundColor3 = Color3.fromRGB(64, 96, 20)
	bestBadge.BackgroundTransparency = 0.15
	bestBadge.Visible = false
	corner(6).Parent = bestBadge
	local resultExtra = label(result, "", 13, YELLOW, TEXT_FONT)
	corner(6).Parent = resultExtra
	-- Shorter wording, wrapped, and given two lines of height: at 1024 and on phones the full
	-- sentence needs ~240 px and the card only offers ~210-236, so a single clipped line was
	-- dropping the second half of the instruction.
	local resultHint = label(result, "Press Try Again when ready.", 12, MUTED, TEXT_FONT)
	resultHint.TextWrapped = true
	resultHint.TextTruncate = Enum.TextTruncate.None
	local tryAgain = button(result, "Try Again", GREEN, 20)
	local tryPins = button(result, "Try the Pins", BLUE, 18)
	tryPins.Name = "TryThePins"
	tryPins.Visible = false
	tryPins.Activated:Connect(function()
		if ui.resetting then
			return
		end
		ui.resetting = true
		tryPins.Text = "LOADING PINS..."
		if cb.onTryPins then
			cb.onTryPins()
		else
			cb.onRetry()
		end
	end)
	tryAgain.Activated:Connect(function()
		if ui.resetting then
			return
		end
		ui.resetting = true
		tryAgain.Text = "RESETTING..."
		cb.onReset()
	end)

	-------------------------------------------------------------------------------------------------
	-- toast
	-------------------------------------------------------------------------------------------------
	local toastFrame = frame("Toast", true)
	toastFrame.Visible = false
	local toastLabel = label(toastFrame, "", 17, YELLOW, TITLE_FONT)
	toastLabel.Size = UDim2.fromScale(1, 1)
	local toastToken = 0

	-------------------------------------------------------------------------------------------------
	-- banner
	-------------------------------------------------------------------------------------------------
	bannerFrame = frame("Banner", true)
	bannerFrame.BackgroundColor3 = Color3.fromRGB(120, 78, 8)
	bannerFrame.Visible = false
	bannerLabel = label(bannerFrame, "", 16, Color3.fromRGB(255, 236, 170), TITLE_FONT)
	bannerLabel.Size = UDim2.fromScale(1, 1)
	local bannerToken = 0

	-------------------------------------------------------------------------------------------------
	-- layout
	-------------------------------------------------------------------------------------------------
	local function safeInsets()
		local ok, topLeft = pcall(function()
			return GuiService.TopbarInset.Min
		end)
		if ok and topLeft then
			return 0, topLeft.Y
		end
		return 0, 0
	end

	local function layoutShopModal(rect)
		local m = rect.modal
		place(shop, m)
		shopTitle.Position = UDim2.fromOffset(16, 10)
		shopTitle.Size = UDim2.fromOffset(math.floor(m.w * 0.55), px(32))
		shopTitle.TextSize = rect.font(24)
		shopCoins.Position = UDim2.fromOffset(math.floor(m.w * 0.55), 16)
		shopCoins.Size = UDim2.fromOffset(m.w - math.floor(m.w * 0.55) - 68, px(24))
		shopCoins.TextSize = rect.font(17)
		-- CLOSE BUTTON.
		-- This used to be `place(shopClose, m, m.w - px(52), ...)`, which resolved to an ABSOLUTE
		-- position of m.x + m.w - 52. shopClose's parent is `shop`, and `shop` is itself already at
		-- m.x, so the modal offset was counted twice and the X landed past the right edge of the
		-- panel - invisible. Positions inside the modal must be PARENT-relative.
		shopClose.AnchorPoint = Vector2.new(1, 0)
		shopClose.Position = UDim2.fromOffset(m.w - px(10), px(8))
		shopClose.Size = UDim2.fromOffset(px(44), px(36))
		shopClose.TextSize = rect.font(20)

		local R = rect.shopRow
		for i, id in ipairs(Config.Upgrades.order) do
			local row = rows[id]
			-- Same bug: rows are children of `shop`, so their position must be relative to the
			-- panel, not to the screen. Using m.x here pushed every card right by the modal's own
			-- x offset - the "cards displaced outside the modal towards the right edge" symptom.
			local y = R.y0 - m.y + (i - 1) * (R.h + R.gap)
			place(row.row, { x = px(10), y = 0, w = R.w, h = R.h }, 0, y)
			local rw = R.w
			row.name.Position = UDim2.fromOffset(12, 4)
			row.name.Size = UDim2.fromOffset(math.floor(rw * 0.55), px(22))
			row.name.TextSize = rect.font(18)
			row.blurb.Position = UDim2.fromOffset(12, px(26))
			row.blurb.Size = UDim2.fromOffset(math.floor(rw * 0.55), px(16))
			row.blurb.TextSize = rect.font(13)
			row.effect.Position = UDim2.fromOffset(12, px(44))
			row.effect.Size = UDim2.fromOffset(math.floor(rw * 0.55), px(16))
			row.effect.TextSize = rect.font(13)
			local pipSize = math.min(px(18), math.max(10, math.floor((rw * 0.42 - 16) / Config.Upgrades.maxTier) - 4))
			for p, pip in ipairs(row.pips) do
				pip.AnchorPoint = Vector2.new(0, 0)
				pip.Position = UDim2.fromOffset(math.floor(rw * 0.56) + (p - 1) * (pipSize + 4), px(6))
				pip.Size = UDim2.fromOffset(pipSize, pipSize)
				corner(math.floor(pipSize / 2)).Parent = pip
			end
			local buyW = math.min(px(200), math.max(px(88), math.floor(rw * 0.40)))
			row.buy.AnchorPoint = Vector2.new(1, 0)
			row.buy.Position = UDim2.fromOffset(rw - px(8), math.max(px(28), math.floor(R.h * 0.42)))
			row.buy.Size = UDim2.fromOffset(buyW, math.max(px(30), math.floor(R.h * 0.48)))
			row.buy.TextSize = rect.font(17)
		end
		for index, id in ipairs({ "powerLevel", "petTier", "rebirths" }) do
			local action = progressionRows[id]
			action.Position = UDim2.fromOffset(px(10), R.y0 - m.y + (index - 1) * (R.h + R.gap))
			action.Size = UDim2.fromOffset(R.w, R.h)
		end
		shopNote.Position = UDim2.fromOffset(140, m.h - px(34))
		shopNote.Size = UDim2.fromOffset(math.max(0, m.w - 150), px(24))
		shopNote.TextSize = rect.font(13)
	end

	local function layoutInfoModal(rect)
		local m = rect.modal
		place(info, m)
		infoTitle.Position = UDim2.fromOffset(16, 10)
		infoTitle.Size = UDim2.fromOffset(m.w - 100, px(32))
		infoTitle.TextSize = rect.font(24)
		-- Parent-relative, exactly like the shop close button (see the comment there).
		infoClose.AnchorPoint = Vector2.new(1, 0)
		infoClose.Position = UDim2.fromOffset(m.w - px(10), px(8))
		infoClose.Size = UDim2.fromOffset(px(44), px(36))
		infoClose.TextSize = rect.font(20)

		local y = px(48)
		bestsTitle.Position = UDim2.fromOffset(16, y)
		bestsTitle.Size = UDim2.fromOffset(m.w - 32, px(16))
		bestsTitle.TextSize = rect.font(13)
		y = y + px(20)
		bestsText.Position = UDim2.fromOffset(16, y)
		bestsText.Size = UDim2.fromOffset(m.w - 32, px(78))
		bestsText.TextSize = rect.font(15)
		y = y + px(84)
		helpTitle.Position = UDim2.fromOffset(16, y)
		helpTitle.Size = UDim2.fromOffset(m.w - 32, px(16))
		helpTitle.TextSize = rect.font(13)
		y = y + px(20)
		local reducedH = px(42)
		local audioLineH = px(20)
		local helpH = math.max(px(80), m.h - y - reducedH - audioLineH - px(22))
		helpLabel.Position = UDim2.fromOffset(16, y)
		helpLabel.Size = UDim2.fromOffset(m.w - 32, helpH)
		helpLabel.TextSize = rect.font(13)
		-- settings stack: status line, then the two toggles side by side
		local audioY = m.h - reducedH - audioLineH - px(12)
		audioLabel.Position = UDim2.fromOffset(16, audioY)
		audioLabel.Size = UDim2.fromOffset(m.w - 32, audioLineH)
		audioLabel.TextSize = rect.font(12)
		-- Outfit row, ABOVE the settings row: a full-width button plus its one-line blurb.
		local outfitH = math.max(px(30), reducedH)
		local outfitY = m.h - reducedH - outfitH - audioLineH - px(20)
		outfitBtn.AnchorPoint = Vector2.new(0, 0)
		outfitBtn.Position = UDim2.fromOffset(16, outfitY)
		outfitBtn.Size = UDim2.fromOffset(m.w - 32, outfitH)
		outfitBtn.TextSize = rect.font(13)
		outfitLabel.Position = UDim2.fromOffset(16, outfitY + outfitH + px(2))
		outfitLabel.Size = UDim2.fromOffset(m.w - 32, audioLineH)
		outfitLabel.TextSize = rect.font(12)

		-- THREE controls on one row: reduced motion, sound, music. Each needs a real tap target,
		-- so the row is split in thirds rather than halves - and on a narrow modal the text is
		-- shortened rather than the buttons being shrunk below usability.
		local thirdW = math.floor((m.w - 32 - px(8) * 2) / 3)
		local rowY = m.h - reducedH - px(10)
		reducedBtn.AnchorPoint = Vector2.new(0, 0)
		reducedBtn.Position = UDim2.fromOffset(16, rowY)
		reducedBtn.Size = UDim2.fromOffset(thirdW, reducedH)
		reducedBtn.TextSize = rect.font(13)
		audioBtn.AnchorPoint = Vector2.new(0, 0)
		audioBtn.Position = UDim2.fromOffset(16 + thirdW + px(8), rowY)
		audioBtn.Size = UDim2.fromOffset(thirdW, reducedH)
		audioBtn.TextSize = rect.font(13)
		musicBtn.AnchorPoint = Vector2.new(0, 0)
		musicBtn.Position = UDim2.fromOffset(16 + (thirdW + px(8)) * 2, rowY)
		musicBtn.Size = UDim2.fromOffset(thirdW, reducedH)
		musicBtn.TextSize = rect.font(13)
		-- the labels have to fit a third of the width, so shorten them in place
		reducedBtn.Text = reduced and "MOTION: OFF" or "MOTION: ON"
		audioBtn.Text = muted and "SOUND: OFF" or "SOUND: ON"
		musicBtn.Text = musicMuted and "MUSIC: OFF" or "MUSIC: ON"
	end

	local function layoutResult(rect, r)
		-- The card is a single vertical stack, laid out bottom-up from the Try Again button. Every
		-- element's height is derived from its own font, so a two-line hint pushes the badge and the
		-- breakdown up instead of drawing over them. The previous version used fixed design-pixel
		-- offsets (px(194), px(250)...) that did not know how tall the hint actually was, which is
		-- how the instruction line ended up clipped.
		place(result, r)
		local w, h = r.w, r.h
		-- Heights come from computeLayout (rect.resultMetrics) so the card's own height and its
		-- contents can never disagree. Nothing here invents a size.
		local m = rect.resultMetrics
		local pad, gap = m.pad, m.gap
		local innerW = w - pad * 2
		local titleFont = rect.font(19)
		local namesFont = rect.font(14)
		local totalFont = rect.font(19)
		local badgeFont = rect.font(13)
		local extraFont = rect.font(13)
		local hintFont = rect.font(12)
		local titleH, namesH, totalH = m.title, m.names, m.total
		local badgeH, extraH, hintH, tryH = m.badge, m.extra, m.hint, m.try

		-- Optional rows are dropped only when the card is genuinely too short (a landscape phone).
		-- The breakdown, the total and Try Again always survive.
		local showBadge = (m.dropBadge ~= true)
		local showExtra = true
		local showHint = (m.dropOptional ~= true)
		bestBadge.Visible = showBadge
		resultExtra.Visible = showExtra
		resultHint.Visible = showHint

		-- bottom-up
		local tryY = h - tryH - pad
		local hintY = showHint and (tryY - hintH - gap) or tryY
		local extraY = showExtra and (hintY - extraH - gap) or hintY
		local badgeY = showBadge and (extraY - badgeH - gap) or extraY
		local totalY = badgeY - totalH - gap
		-- the breakdown fills the space between the title and the total
		local namesY = titleH + 6
		local namesAllotted = totalY - namesY - gap

		resultTitle.AnchorPoint = Vector2.new(0, 0)
		resultTitle.Position = UDim2.fromOffset(pad, 6)
		resultTitle.Size = UDim2.fromOffset(innerW, titleH)
		resultTitle.TextSize = titleFont

		resultNames.AnchorPoint = Vector2.new(0, 0)
		resultNames.Position = UDim2.fromOffset(pad + 2, namesY)
		resultNames.Size = UDim2.fromOffset(math.floor(w * 0.55), math.max(namesH, namesAllotted))
		resultNames.TextSize = namesFont
		resultNames.TextWrapped = false
		resultNames.TextTruncate = Enum.TextTruncate.None

		resultValues.AnchorPoint = Vector2.new(0, 0)
		resultValues.Position = UDim2.fromOffset(math.floor(w * 0.56), namesY)
		resultValues.Size = UDim2.fromOffset(w - math.floor(w * 0.56) - pad - 2, math.max(namesH, namesAllotted))
		resultValues.TextSize = namesFont
		resultValues.TextWrapped = false
		resultValues.TextTruncate = Enum.TextTruncate.None

		resultTotal.AnchorPoint = Vector2.new(0, 0)
		resultTotal.Position = UDim2.fromOffset(pad, totalY)
		resultTotal.Size = UDim2.fromOffset(innerW, totalH)
		resultTotal.TextSize = totalFont
		resultTotal.TextWrapped = false
		resultTotal.TextTruncate = Enum.TextTruncate.None

		bestBadge.AnchorPoint = Vector2.new(0, 0)
		bestBadge.Position = UDim2.fromOffset(pad, badgeY)
		bestBadge.Size = UDim2.fromOffset(math.min(px(120), innerW), badgeH)
		bestBadge.TextSize = badgeFont

		resultExtra.AnchorPoint = Vector2.new(0, 0)
		resultExtra.Position = UDim2.fromOffset(pad, extraY)
		resultExtra.Size = UDim2.fromOffset(innerW, extraH)
		resultExtra.TextSize = extraFont
		resultExtra.TextWrapped = true
		resultExtra.TextTruncate = Enum.TextTruncate.None

		resultHint.AnchorPoint = Vector2.new(0, 0)
		resultHint.Position = UDim2.fromOffset(pad, hintY)
		resultHint.Size = UDim2.fromOffset(innerW, hintH)
		resultHint.TextSize = hintFont

		tryAgain.AnchorPoint = Vector2.new(0, 0)
		tryPins.AnchorPoint = Vector2.new(0, 0)
		if tryPins.Visible then
			local halfW = math.floor((innerW - px(8)) / 2)
			tryAgain.Position = UDim2.fromOffset(pad, tryY)
			tryAgain.Size = UDim2.fromOffset(halfW, tryH)
			tryPins.Position = UDim2.fromOffset(pad + halfW + px(8), tryY)
			tryPins.Size = UDim2.fromOffset(innerW - halfW - px(8), tryH)
		else
			tryAgain.Position = UDim2.fromOffset(pad, tryY)
			tryAgain.Size = UDim2.fromOffset(innerW, tryH)
		end
		tryAgain.TextSize = math.max(16, rect.font(19))
		tryPins.TextSize = math.max(15, rect.font(17))
	end

	local function layoutAim(rect)
		local r = rect.aim
		place(aim, r)
		aimTitle.Position = UDim2.fromOffset(10, 4)
		aimTitle.Size = UDim2.fromOffset(px(34), px(14))
		aimTitle.TextSize = rect.font(12)
		if Config.Contracts and Config.Contracts.order then
			local cx0 = px(46)
			local cGap = px(4)
			local cw = math.max(px(60), math.floor((r.w - cx0 - 8 - cGap) / 2))
			local ch = px(20)
			for idx, cid in ipairs(Config.Contracts.order) do
				local cbtn = contractBtns[cid]
				if cbtn then
					cbtn.Position = UDim2.fromOffset(cx0 + (idx - 1) * (cw + cGap), 2)
					cbtn.Size = UDim2.fromOffset(cw, ch)
					cbtn.TextSize = math.max(10, rect.font(11))
				end
			end
		end
		local inner = r.w - 16 -- 8 px padding each side
		-- third row: the Launch / Exit pair, pinned to the bottom of the panel.
		-- actH comes from computeLayout, which floors it at a tappable size on touch devices.
		local actH = math.min(rect.actH, math.max(px(24), r.h - px(60)))
		local actY = r.h - actH - px(6)
		aimActions.Position = UDim2.fromOffset(8, actY)
		aimActions.Size = UDim2.fromOffset(inner, actH)
		local exitW = math.floor(inner * 0.42)
		aimExit.AnchorPoint = Vector2.new(0, 0)
		aimExit.Position = UDim2.fromOffset(0, 0)
		aimExit.Size = UDim2.fromOffset(inner - exitW - px(4), actH)
		aimExit.TextSize = rect.font(12)
		aimLaunch.AnchorPoint = Vector2.new(0, 0)
		aimLaunch.Position = UDim2.fromOffset(inner - exitW, 0)
		aimLaunch.Size = UDim2.fromOffset(exitW, actH)
		aimLaunch.TextSize = rect.font(15)
		-- The axis rows share what is left above the action row. Normally one row per axis; on a
		-- short landscape window DIRECTION and ANGLE sit side by side (see rect.aimTwoUp) so all
		-- three axes keep full-size tap targets instead of being squeezed.
		local rowCount = rect.aimRowSlots or 3
		local rowH = math.floor((actY - px(18)) / rowCount)
		local btn = math.min(rect.minTap, math.max(px(24), math.floor(inner * 0.3)))
		local rowGap = px(3)
		local valueW = math.min(math.floor(inner - btn * 2 - rowGap * 2 - px(2)), math.max(px(46), math.floor(inner * 0.3)))
		valueW = math.max(px(38), valueW)
		local labelH = rect.labelH
		local twoUp = rect.aimTwoUp == true
		-- In the two-up layout each half-row is a self-contained control strip, so the button and
		-- value widths are derived from the half width rather than the full panel width.
		local halfW = math.floor((inner - px(6)) / 2)
		local function sizeFor(width)
			-- Derive the button width from the space actually available instead of taking a fixed 22%
			-- share. The share under-served narrow half-rows: a 129 px half-row rendered 28 px buttons
			-- while still leaving ~24 px unused, i.e. it broke the 40 px touch floor on a 320-wide
			-- phone purely because of the fraction, not because the row was full. Reserve a readable
			-- minimum for the value box, then give the buttons the remainder up to the tap floor.
			local gap2 = rowGap * 2
			local minValue = math.max(px(34), math.floor(width * 0.28))
			local b = math.min(rect.minTap, math.floor((width - minValue - gap2) / 2))
			b = math.max(px(24), b)
			local v = math.min(math.floor(width - b * 2 - gap2), math.max(minValue, math.floor(width * 0.34)))
			return b, math.max(px(34), v)
		end
		local ORDER = { "yaw", "pitch", "power" }
		for i, axis in ipairs(ORDER) do
			local row = aimRows[axis]
			-- slot: two-up puts yaw+pitch on slot 1 (left/right halves) and power on slot 2
			local slot = (twoUp and i < 3) and 1 or (twoUp and 2 or i)
			local slotY = px(18) + (slot - 1) * rowH
			local x0, w
			if twoUp and i < 3 then
				local side = (i == 1) and 0 or (halfW + px(6))
				x0, w = side, halfW
			elseif twoUp then
				-- POWER is ALONE in the second slot, so it may use the full panel width. It used to be
				-- confined to halfW, which halved its +/- buttons and dropped them under the 40 px touch
				-- floor on a 320-wide phone (30 px measured) even though the rest of the row was empty.
				x0, w = 0, inner
			else
				x0, w = 0, inner
			end
			row.row.Position = UDim2.fromOffset(8 + x0, slotY)
			row.row.Size = UDim2.fromOffset(w, rowH)
			local btnW, valW = btn, valueW
			if twoUp then
				btnW, valW = sizeFor(w)
			end

			-- line 1: the axis name, full width, never ellipsised
			row.title.Position = UDim2.fromOffset(0, 0)
			row.title.Size = UDim2.fromOffset(w, labelH)
			row.title.TextSize = rect.font(12)
			row.title.TextWrapped = false
			row.title.TextTruncate = Enum.TextTruncate.None

			-- line 2: [-] value [+] laid out left to right with explicit arithmetic, so the three
			-- parts can never overlap or fall outside the panel.
			local midY = labelH + math.max(0, math.floor((rowH - labelH - btnW) / 2))
			row.minus.AnchorPoint = Vector2.new(0, 0)
			row.minus.Position = UDim2.fromOffset(0, midY)
			row.minus.Size = UDim2.fromOffset(btnW, btnW)
			row.minus.TextSize = rect.font(20)
			row.value.AnchorPoint = Vector2.new(0, 0)
			row.value.Position = UDim2.fromOffset(btnW + rowGap, midY)
			row.value.Size = UDim2.fromOffset(valW, btnW)
			row.value.TextSize = rect.font(17)
			row.plus.AnchorPoint = Vector2.new(0, 0)
			row.plus.Position = UDim2.fromOffset(btnW + rowGap + valW + rowGap, midY)
			row.plus.Size = UDim2.fromOffset(btnW, btnW)
			row.plus.TextSize = rect.font(20)
		end
	end

	-- Places the touch drag pad and the Power slider, and publishes their absolute rects so the
	-- input layer can hit-test against the geometry that was ACTUALLY laid out. Returns nothing;
	-- ui.touchRegions() is the reader.
	local function layoutTouchSurfaces(rect)
		local show = (rect.touchPad ~= nil) and isTouch
		touchPad.Visible = show and ui.aimVisible(ui.state) and (ui.launcherMode == true)
		powerTrack.Visible = touchPad.Visible
		if not show then
			ui.touchPadRect = nil
			ui.touchSliderRect = nil
			return
		end
		local p = rect.touchPad
		place(touchPad, p)
		touchPadLabel.Position = UDim2.fromOffset(px(10), px(6))
		touchPadLabel.Size = UDim2.fromOffset(p.w - px(20), px(16))
		touchPadLabel.TextSize = rect.font(13)
		touchPadHint.Position = UDim2.fromOffset(px(10), p.h - px(22))
		touchPadHint.Size = UDim2.fromOffset(p.w - px(20), px(16))
		touchPadHint.TextSize = rect.font(13)

		local sl = rect.touchSlider
		place(powerTrack, sl)
		local innerPad = px(10)
		local titleW = math.max(px(52), math.floor(sl.w * 0.22))
		powerTitle.Position = UDim2.fromOffset(innerPad, px(4))
		powerTitle.Size = UDim2.fromOffset(titleW, px(16))
		powerTitle.TextSize = rect.font(13)
		powerValue.Position = UDim2.fromOffset(sl.w - innerPad - titleW, px(4))
		powerValue.Size = UDim2.fromOffset(titleW, px(16))
		powerValue.TextSize = rect.font(15)

		-- The track occupies the lower band of the slider frame; the knob is a square sized to hit
		-- the 48 px floor on touch.
		local knob = math.max(px(28), math.min(px(40), math.floor(sl.h * 0.44)))
		local trackY = sl.h - knob - px(6)
		local trackW = sl.w - innerPad * 2
		local trackH = math.max(px(6), math.floor(knob * 0.26))
		powerFill.Position = UDim2.fromOffset(innerPad, trackY + math.floor((knob - trackH) / 2))
		powerFill.Size = UDim2.fromOffset(trackW, trackH)
		powerKnob.Size = UDim2.fromOffset(knob, knob)
		powerKnob.Position = UDim2.fromOffset(innerPad, trackY)

		-- Publish absolute rects. The slider's HIT area is the whole frame (a 48 px tall band), not
		-- the thin track: a thumb should not have to find a 6 px line.
		ui.touchPadRect = { name = "aimPad", x = p.x, y = p.y, w = p.w, h = p.h }
		ui.touchSliderRect = { name = "powerSlider", x = sl.x, y = sl.y, w = sl.w, h = sl.h }
		-- Geometry the UI needs for drawing the knob consistently with PowerSlider's maths.
		ui.powerSliderMetrics = { knob = knob, trackW = trackW, pad = innerPad, trackY = trackY }
		-- Re-apply the current value so the knob is never stale after a resize.
		if ui.setPowerSlider then
			ui.setPowerSlider(ui.powerValue or Config.Power.default)
		end
	end

	local function layoutActions(rect)
		local r = rect.actions
		place(actions, r)
		local launchH = math.floor(r.h * 0.56)
		launchBtn.AnchorPoint = Vector2.new(0, 0)
		launchBtn.Position = UDim2.fromOffset(0, 0)
		launchBtn.Size = UDim2.fromOffset(r.w, launchH)
		launchBtn.TextSize = math.min(rect.font(24), math.max(rect.font(15), math.floor(launchH * 0.40)))
		resetBtn.AnchorPoint = Vector2.new(0, 0)
		resetBtn.Position = UDim2.fromOffset(0, launchH + px(8))
		resetBtn.Size = UDim2.fromOffset(r.w, r.h - launchH - px(8))
		resetBtn.TextSize = math.min(rect.font(18), math.max(rect.font(12), math.floor((r.h - launchH - px(8)) * 0.40)))
	end

	local function layoutStats(rect)
		local r = rect.stats
		place(stats, r)
		-- Every size goes through the rect helpers: rect.font() for text (it has the legibility
		-- floor) and rect.px() for geometry. Mixing in a bare px() here is what broke the HUD.
		local titleSize = rect.font(12)
		local valueSize = rect.font(22)
		coinsTitle.TextSize, scoreTitle.TextSize, distTitle.TextSize = titleSize, titleSize, titleSize
		coinsLabel.TextSize, scoreLabel.TextSize, distLabel.TextSize = valueSize, valueSize, valueSize
	end

	local function layoutMenu(rect)
		local r = rect.menu
		place(menu, r)
		local gap = px(6)
		shopBtn.AnchorPoint = Vector2.new(0, 0)
		progressionBtn.AnchorPoint = Vector2.new(0, 0)
		infoBtn.AnchorPoint = Vector2.new(0, 0)
		if rect.menuTwoRow then
			local half = math.floor((r.w - gap) / 2)
			local rowH = math.floor((r.h - gap) / 2)
			shopBtn.Position = UDim2.fromOffset(0, 0)
			shopBtn.Size = UDim2.fromOffset(half, rowH)
			progressionBtn.Position = UDim2.fromOffset(half + gap, 0)
			progressionBtn.Size = UDim2.fromOffset(r.w - half - gap, rowH)
			local half2 = math.floor((r.w - gap) / 2)
			petsBtn.AnchorPoint = Vector2.new(0, 0)
			petsBtn.Position = UDim2.fromOffset(0, rowH + gap)
			petsBtn.Size = UDim2.fromOffset(half2, r.h - rowH - gap)
			infoBtn.Position = UDim2.fromOffset(half2 + gap, rowH + gap)
			infoBtn.Size = UDim2.fromOffset(r.w - half2 - gap, r.h - rowH - gap)
			shopBtn.TextSize = math.min(rect.font(15), math.max(rect.font(11), math.floor(rowH * 0.34)))
			progressionBtn.TextSize = math.min(rect.font(15), math.max(rect.font(11), math.floor(rowH * 0.34)))
			petsBtn.TextSize = math.min(rect.font(14), math.max(rect.font(11), math.floor(rowH * 0.32)))
			infoBtn.TextSize = math.min(rect.font(14), math.max(rect.font(11), math.floor(rowH * 0.32)))
			shopBadge.Position = UDim2.fromOffset(half - 20, 2)
		else
			local quarter = math.floor((r.w - gap * 3) / 4)
			shopBtn.Position = UDim2.fromOffset(0, 0)
			shopBtn.Size = UDim2.fromOffset(quarter, r.h)
			progressionBtn.Position = UDim2.fromOffset(quarter + gap, 0)
			progressionBtn.Size = UDim2.fromOffset(quarter, r.h)
			petsBtn.AnchorPoint = Vector2.new(0, 0)
			petsBtn.Position = UDim2.fromOffset((quarter + gap) * 2, 0)
			petsBtn.Size = UDim2.fromOffset(quarter, r.h)
			infoBtn.Position = UDim2.fromOffset((quarter + gap) * 3, 0)
			infoBtn.Size = UDim2.fromOffset(r.w - (quarter + gap) * 3, r.h)
			shopBtn.TextSize = math.min(rect.font(14), math.max(rect.font(10), math.floor(r.h * 0.30)))
			progressionBtn.TextSize = math.min(rect.font(14), math.max(rect.font(10), math.floor(r.h * 0.30)))
			petsBtn.TextSize = math.min(rect.font(14), math.max(rect.font(10), math.floor(r.h * 0.30)))
			infoBtn.TextSize = math.min(rect.font(13), math.max(rect.font(10), math.floor(r.h * 0.28)))
			shopBadge.Position = UDim2.fromOffset(quarter - 20, 2)
		end
	end

	-- The relayout, exposed under two names: ui.applyLayout for code that wants a fresh layout, and
	-- ui.relayout for the viewport/safe-area hooks. Both are the same function so they can never
	-- drift apart.
	local function applyLayoutNow()
		local camera = workspace.CurrentCamera
		local vp = camera and camera.ViewportSize or Vector2.new(1280, 720)
		local insetL, insetT = safeInsets()
		local rect = UI.computeLayout(vp.X, vp.Y, insetL, insetT)
		ui.layout = rect
		compact = rect.compact
		scale = rect.scale
		ui.compact = compact
		local pxOf = function(n)
			return math.floor(n * scale + 0.5)
		end

		layoutStats(rect)
		layoutMenu(rect)
		layoutAim(rect)
		layoutTouchSurfaces(rect)
		layoutActions(rect)
		layoutShopModal(rect)
		layoutInfoModal(rect)
		layoutResult(rect, rect.result)

		-- status slot: the explanation and the badge are the same slot and never show together
		-- (see ui.updateSaveStatus), so neither can cover the other.
		place(notice, rect.notice)
		noticeLabel.TextSize = rect.font(13)
		noticeClose.AnchorPoint = Vector2.new(1, 0)
		noticeClose.Position = UDim2.new(1, -6, 0, (rect.notice.h - pxOf(28)) / 2)
		noticeClose.Size = UDim2.fromOffset(pxOf(26), pxOf(26))
		noticeClose.TextSize = rect.font(15)
		place(saveBadge, rect.saveBadge)
		saveBadge.TextSize = rect.font(13)

		-- session scoreboard: rows are laid out here, contents are set by ui.setScoreboard
		place(board, rect.board)
		boardTitle.Position = UDim2.fromOffset(10, 4)
		boardTitle.Size = UDim2.new(1, -20, 0, rect.board.titleH - 4)
		boardTitle.TextSize = rect.font(13)
		boardTitle.Visible = rect.board.maxRows > 0
		for i, row in ipairs(boardRows) do
			local r = row.label
			if i <= rect.board.maxRows then
				r.Position = UDim2.fromOffset(10, rect.board.titleH + (i - 1) * rect.board.rowH)
				r.Size = UDim2.new(1, -20, 0, rect.board.rowH)
				r.TextSize = rect.font(13)
				r.Visible = row.used
			else
				r.Visible = false
			end
		end

		-- goal + guide
		place(goal, rect.goal)
		goalLabel.TextSize = rect.font(15)
		place(guide, rect.guide)
		guideLabel.TextSize = rect.font(14)
		guideClose.AnchorPoint = Vector2.new(1, 0)
		guideClose.Position = UDim2.new(1, -4, 0, (rect.guide.h - pxOf(24)) / 2)
		guideClose.Size = UDim2.fromOffset(pxOf(24), pxOf(24))
		guideClose.TextSize = rect.font(14)

		-- launcher prompt: lower centre, clear of both the aim panel and the action cluster
		do
			local pw = math.clamp(math.floor(rect.usableW * 0.40), px(230), px(360))
			local ph = px(96)
			local px0 = math.floor((rect.W - pw) / 2)
			-- keep it between the aim panel and the action cluster where they exist
			local leftLimit = (ui.launcherMode and rect.usableX0) or (rect.aim.x + (aim.Visible and rect.aim.w or 0) + 8)
			local rightLimit = rect.usableX1 - rect.actions.w - 8
			if pw > (rightLimit - leftLimit) then
				pw = math.max(px(200), rightLimit - leftLimit)
			end
			px0 = math.clamp(px0, leftLimit, math.max(leftLimit, rightLimit - pw))
			local py0 = rect.usableY1 - ph - px(12)
			prompt.AnchorPoint = Vector2.new(0, 0)
			prompt.Position = UDim2.fromOffset(px0, py0)
			prompt.Size = UDim2.fromOffset(pw, ph)
			promptLabel.Position = UDim2.fromOffset(12, 6)
			promptLabel.Size = UDim2.fromOffset(pw - 60, px(22))
			promptLabel.TextSize = rect.font(17)
			promptKeyHint.AnchorPoint = Vector2.new(1, 0)
			promptKeyHint.Position = UDim2.fromOffset(pw - 10, px(6))
			promptKeyHint.Size = UDim2.fromOffset(px(24), px(22))
			promptKeyHint.TextSize = rect.font(14)
			useBtn.AnchorPoint = Vector2.new(0, 0)
			useBtn.Position = UDim2.fromOffset(12, ph - px(40))
			useBtn.Size = UDim2.fromOffset(pw - 24, px(32))
			useBtn.TextSize = rect.font(16)
			promptSub.Position = UDim2.fromOffset(12, px(30))
			promptSub.Size = UDim2.fromOffset(pw - 24, px(18))
			promptSub.TextSize = rect.font(12)
		end

		-- exploring banner: its OWN slot in the left-edge stack, directly below the status band.
		-- It used to be placed at rect.notice.y, i.e. exactly on top of the "Not saving" badge.
		do
			exploringBanner.AnchorPoint = Vector2.new(0, 0)
			exploringBanner.Position = UDim2.fromOffset(rect.exploring.x, rect.exploring.y)
			exploringBanner.Size = UDim2.fromOffset(rect.exploring.w, rect.exploring.h)
			exploringBanner.TextSize = rect.font(13)
			exploringBanner.TextXAlignment = Enum.TextXAlignment.Left
		end

		-- hint (never on touch). Only while aiming: this is the Q/E Z/X [ ] cheat-sheet and it has
		-- no meaning while walking around.
		place(hint, rect.hint)
		hintLabel.TextSize = rect.font(13)
		hint.Visible = (not isTouch) and (not compact) and (ui.state == "Ready") and ui.launcherMode == true

		-- compact aim toggle
		place(aimToggle, rect.aimToggle)
		aimToggle.TextSize = rect.font(16)
		aimToggle.Visible = compact and (ui.state == "Ready") and ui.launcherMode == true

		-- toast + banner
		local toastW = math.min(pxOf(520), rect.usableW)
		toastFrame.AnchorPoint = Vector2.new(0.5, 1)
		toastFrame.Position = UDim2.fromOffset(math.floor(vp.X / 2), rect.usableY1 - pxOf(8))
		toastFrame.Size = UDim2.fromOffset(toastW, pxOf(34))
		toastLabel.TextSize = rect.font(16)

		bannerFrame.AnchorPoint = Vector2.new(0.5, 0)
		bannerFrame.Size = UDim2.fromOffset(math.min(pxOf(580), rect.usableW), pxOf(40))
		bannerFrame.Position = UDim2.fromOffset(math.floor(vp.X / 2), -pxOf(48))
		bannerLabel.TextSize = rect.font(15)

		-- State-driven visibility for the aim panel / toggle.
		--
		-- This MUST agree with ui.setState(). It previously only asked "are we flying?", so every
		-- relayout (a resize, a snapshot, opening a modal) made the aim panel visible again while
		-- the player was walking around -- the reported bug where the aiming controls stayed on
		-- screen during exploration. launcherMode is the source of truth, exactly as in setState.
		local showAim = ui.aimVisible(ui.state)
		if compact then
			aim.Visible = showAim and aimOpen
			aimToggle.Visible = showAim
		else
			aim.Visible = showAim
			aimToggle.Visible = false
		end
		-- Everything in the aim panel is meaningless while exploring, so keep it in lockstep with
		-- the panel itself rather than relying on the parent alone.
		aimTitle.Visible = aim.Visible
		-- Keep the primary-launch rule in lockstep with setState so a resize cannot expose both
		-- launch controls at once, nor hide the only one that should be there.
		--
		-- `compact` is derived HERE, which is why the cluster button has to be resolved here too:
		-- a layout change that arrives after the last setState would otherwise leave the previous
		-- layout's primary showing. Both paths now apply the identical rule, so the result does
		-- not depend on whether the resize or the state change came first.
		local primary = ui.primaryLaunch(compact)
		launchBtn.Visible = (ui.state == "Ready") and ui.launcherMode and (primary == "actionCluster")
		aimLaunch.Visible = showAim and (primary == "aimPanel")
		aimExit.Visible = showAim
		-- Same rule the state machine uses, re-applied after every relayout.
		ui.syncStatusStack()
	end

	-------------------------------------------------------------------------------------------------
	-- transitions
	-------------------------------------------------------------------------------------------------
	local function setModal(which)
		confirmRebirth = false
		progressionRows.rebirths.Text = rebirthLabel
		local wasOpen = ui.modalOpen
		shop.Visible = (which == "shop")
		info.Visible = (which == "info")
		dispenserModal.Visible = (which == "dispenser")
		petsModal.Visible = (which == "pets")
		if which ~= "dispenser" and autoActive then
			autoActive = false
			autoStartBtn.Text = "Start Auto"
		end
		backdrop.Visible = shop.Visible or info.Visible or dispenserModal.Visible or petsModal.Visible
		ui.modalOpen = backdrop.Visible
		-- Opening a modal must drop any gesture that is in flight. Otherwise a finger that was
		-- steering the aim, or resting on the Power track, keeps owning it underneath the panel and
		-- the barrel jumps the moment the modal closes. Fires on TRANSITION only, so a click that
		-- merely toggles between two panels does not re-run the cleanup for no reason.
		if ui.modalOpen and not wasOpen and ui.onModalOpened then
			ui.onModalOpened()
		end
	end

	-------------------------------------------------------------------------------------------------
	-- public API
	-------------------------------------------------------------------------------------------------
	function ui.toast(text, color)
		if not text or text == "" then
			return
		end
		toastToken = toastToken + 1
		local token = toastToken
		toastLabel.Text = text
		toastLabel.TextColor3 = color or YELLOW
		toastFrame.Visible = true
		task.delay(2.0, function()
			if token == toastToken then
				toastFrame.Visible = false
			end
		end)
	end

	local function fmtAngle(v)
		if v == math.floor(v) then
			return string.format("%d deg", v)
		end
		return string.format("%.1f deg", v)
	end

	function ui.setAim(yaw, pitch, power)
		yawLabel.Text = fmtAngle(yaw)
		pitchLabel.Text = fmtAngle(pitch)
		if powerLabel then
			if type(power) == "number" then
				powerLabel.Text = string.format("%d%%", math.floor(power + 0.5))
			else
				powerLabel.Text = "--"
			end
		end
		if type(power) == "number" then
			ui.setPowerSlider(power)
		end
	end

	--- The touch surfaces' absolute rects, topmost last (the slider overlaps nothing, but the
	--- ordering contract is what TouchInput.regionAt relies on). Empty when they are not shown, so
	--- a desktop client simply has no touch regions to arbitrate.
	--- Replace the visible board. `entries` is the server's list of {rank, name, score}.
	--- The panel shows itself only when there is more than one player on the board: in a solo
	--- session a one-row leaderboard is noise, and it would occupy space the aim panel needs.
	--- `selfName` marks the local player's own row so they can find themselves at a glance.
	--- Show which outfit the local player has on, and what the next press will switch to.
	function ui.setCosmetic(name, blurb, nextName)
		if not (outfitBtn and outfitLabel) then
			return
		end
		if name then
			outfitBtn.Text = string.format("OUTFIT: %s  (next: %s)", tostring(name), tostring(nextName or "?"))
			outfitLabel.Text = tostring(blurb or "")
		else
			outfitBtn.Text = "OUTFIT: standard"
			outfitLabel.Text = ""
		end
	end

	function ui.setScoreboard(entries, selfName)
		local n = (type(entries) == "table") and #entries or 0
		local shown = 0
		for i, row in ipairs(boardRows) do
			local e = entries and entries[i]
			if e and i <= BOARD_MAX_ROWS then
				local mine = (selfName ~= nil and e.name == selfName)
				row.label.Text = string.format("%d. %s  %s", e.rank or i, tostring(e.name or "?"), commas(e.score or 0))
				row.label.TextColor3 = mine and YELLOW or WHITE
				row.used = true
				shown = shown + 1
			else
				row.label.Text = ""
				row.used = false
			end
		end
		boardRows.shown = shown
		local laid = ui.layout
		local room = laid and laid.board and laid.board.maxRows or 0
		board.Visible = n > 1 and shown > 0 and room > 0
		-- Rows are positioned by applyLayout, which also owns board.Visible=false while the panel
		-- has nothing to show, so placement must be refreshed after the contents change.
		if board.Visible then
			applyLayoutNow()
		end
	end

	function ui.touchRegions()
		if not (touchPad.Visible or powerTrack.Visible) then
			return { __count = 0 }
		end
		local out = { __count = 0 }
		if ui.touchPadRect and touchPad.Visible then
			out[#out + 1] = ui.touchPadRect
			out.__count = #out
		end
		if ui.touchSliderRect and powerTrack.Visible then
			out[#out + 1] = ui.touchSliderRect
			out.__count = #out
		end
		return out
	end

	--- Draw the Power slider for a value. Kept separate from setAim so a resize can repaint the
	--- knob without going through an aim update.
	function ui.setPowerSlider(value)
		ui.powerValue = value
		if not (powerTrack.Visible and ui.powerSliderMetrics) then
			if powerValue then
				powerValue.Text = string.format("%d%%", math.floor((tonumber(value) or 0) + 0.5))
			end
			return
		end
		local m = ui.powerSliderMetrics
		local slider = PowerSlider.new(Config.Power.min, Config.Power.max, Config.Power.quantum)
		local f = slider:fraction(value)
		if powerValue then
			powerValue.Text = slider:label(value)
		end
		powerKnob.Position = UDim2.fromOffset(m.pad + math.floor(slider:knobX(value, m.trackW, m.knob)), m.trackY)
		powerFill.Size = UDim2.fromOffset(math.max(0, math.floor(m.trackW * f)), powerFill.Size.Y.Offset)
	end

	function ui.setRun(distance, score)
		distLabel.Text = string.format("%.1f", distance)
		scoreLabel.Text = commas(score)
	end

	function ui.setLiveRun(distance, score)
		-- keeps coins / live score / distance on screen during flight (brief §4)
		distLabel.Text = string.format("%.1f", distance)
		scoreLabel.Text = commas(score)
	end

	-- state: "Loading" | "Ready" | "Flying" | "Resolved"
	-- launcherMode: false = READY/EXPLORING (normal third-person walking), true = READY/AIMING
	-- (the elevated launcher view, movement held). Only meaningful while ui.state == "Ready".
	ui.launcherMode = false
	ui.nearLauncher = false
	ui.state = "Loading"

	--- Enter/leave aiming mode. The client owns the camera + controls; the UI only reflects it.
	--- Re-applies visibility using the state we already know, without needing a new snapshot.
	function ui.setLauncherMode(on)
		ui.launcherMode = (on == true)
		-- Re-run the visibility pass with the readiness the last snapshot reported, so entering or
		-- leaving aiming never invents a launchable state the server has not confirmed.
		ui.setState(ui.state, ui.ready == true)
	end

	--- Near-launcher flag drives the "Use Launcher" prompt while exploring.
	function ui.setNearLauncher(near)
		local changed = (ui.nearLauncher ~= (near == true))
		ui.nearLauncher = (near == true)
		if changed and ui.state == "Ready" then
			ui.setState(ui.state, ui.ready == true)
		end
	end

	--- True when the player is walking around rather than aiming.
	function ui.isExploring()
		return ui.state == "Ready" and not ui.launcherMode
	end

	--- Single source of truth for "are the aim controls supposed to be on screen?".
	--- Both setState() and applyLayout() call this, so a relayout can never disagree with the
	--- state machine and expose the aim panel while the player is walking around.
	function ui.aimVisible(state)
		local st = state or ui.state
		if st ~= "Ready" then
			return false
		end
		return ui.launcherMode == true
	end

	--- Which single control is the PRIMARY way to launch, for the current layout.
	---
	--- Aiming used to show two: a small "Launch" inside the aim panel and the large "Launch Buster"
	--- on the right. Both were legal at the same time, so the player had to guess which one mattered.
	--- There is now exactly one per layout:
	---   * wide window : the large right-side "Launch Buster" (the obvious, thumb-sized primary)
	---   * compact     : the in-panel "Launch Buster", because on a phone the action cluster sits
	---                   under the movement thumb-stick and is a poor primary target
	--- The loser is made INVISIBLE, so it cannot intercept input. Both buttons keep their single
	--- existing onLaunch connection -- no new event wiring is added by this rule.
	function ui.primaryLaunch(compactLayout)
		return (compactLayout == true) and "aimPanel" or "actionCluster"
	end

	function ui.setState(state, ready)
		ui.state = state
		ui.ready = (ready == true)
		local canLaunch = ready and state == "Ready" and ui.launcherMode
		launchBtn.BackgroundColor3 = canLaunch and GREEN or GREY
		-- The result card carries its own Try Again button, so the big launch button is hidden
		-- while a result is showing rather than offering a second way to do the same thing.
		-- Final visibility is decided below, together with the one-primary-launch rule; setting it
		-- here unconditionally used to re-show the cluster button on every state change and defeat
		-- that rule on compact layouts.
		resetBtn.Visible = (state ~= "Loading") and (state ~= "Resolved")
		if not ready or state == "Loading" then
			launchBtn.Text = "LOADING..."
		elseif state == "Flying" then
			launchBtn.Text = "BUSTER IN FLIGHT"
		elseif not ui.launcherMode then
			-- Exploring: the way to fire is to walk over and use the launcher, so the button says so
			-- instead of pretending to launch from across the deck.
			launchBtn.Text = "Use Launcher"
		else
			launchBtn.Text = "Launch Buster"
		end
		ui.canLaunch = canLaunch

		local flying = (state == "Flying" or state == "Resolved")
		local showAim = ui.aimVisible(state)
		if compact then
			aim.Visible = showAim and aimOpen
		else
			aim.Visible = showAim
		end
		aimToggle.Visible = compact and showAim
		actions.Visible = (not flying) and (state ~= "Resolved")
		-- While exploring the action cluster is only useful for the shop, so keep the big
		-- launch/reset pair out of the way and let the launcher prompt do the talking.
		-- Exactly one primary launch control per layout (see ui.primaryLaunch). The non-primary copy
		-- is hidden here AND in applyLayout, from the same rule, so a relayout cannot resurrect it.
		local primary = ui.primaryLaunch(compact)
		launchBtn.Visible = (state == "Ready") and ui.launcherMode and (primary == "actionCluster")
		aimLaunch.Visible = showAim and (primary == "aimPanel")
		aimExit.Visible = showAim
		resetBtn.Visible = (state ~= "Loading") and (state ~= "Resolved") and ui.launcherMode
		shopBtn.Visible = not flying
		progressionBtn.Visible = not flying
		petsBtn.Visible = not flying
		infoBtn.Visible = not flying
		prompt.Visible = (state == "Ready") and (not ui.launcherMode) and ui.nearLauncher == true
		-- The objective strip and the exploring instruction are owned solely by syncStatusStack, so
		-- there is exactly one place that decides whether they show. assign them nowhere else: doing
		-- so is how the strips and the badge drifted out of sync (and overlapped) in the first place.
		ui.syncStatusStack()
		hint.Visible = (not compact) and (not isTouch) and (not flying) and ui.launcherMode
		if flying then
			setModal(nil)
		end
		if state == "Ready" then
			ui.resetting = false
			tryAgain.Text = "Try Again"
			ui.hideResult()
			ui.setRun(0, 0)
		end
	end

	function ui.setSnapshot(snap)
		local p = Config.Progression
		local level, pet, rebirths = snap.powerLevel or 0, snap.petTier or 0, snap.rebirths or 0
		local coins = snap.coins or 0
		confirmRebirth = false

		-- Cannon Power card: separate current state from next purchase
		if level < p.maxPower then
			local cost = p.powerBaseCost * 2 ^ level
			local need = math.max(0, cost - coins)
			local statusLine = need > 0 and string.format("Need %s more coins", commas(need)) or "Ready to buy!"
			progressionRows.powerLevel.Text = string.format(
				"Cannon Power\nCurrent: Level %d · +%d%% launch speed\nUpgrade to Level %d · %s coins\n%s",
				level, level * 8, level + 1, commas(cost), statusLine
			)
			progressionRows.powerLevel.BackgroundColor3 = need == 0 and BLUE or Color3.fromRGB(48, 54, 68)
			progressionRows.powerLevel.TextColor3 = need == 0 and WHITE or Color3.fromRGB(175, 182, 198)
		else
			progressionRows.powerLevel.Text = string.format("Cannon Power\nCurrent: Level %d (MAX) · +%d%% launch speed", level, level * 8)
			progressionRows.powerLevel.BackgroundColor3 = Color3.fromRGB(48, 54, 68)
			progressionRows.powerLevel.TextColor3 = Color3.fromRGB(175, 182, 198)
		end

		-- Pets card: show owned/equipped state, next pet, and affordability
		local petBonusPct = pet * 25
		local nextPetBonusPct = (pet + 1) * 25
		if p.petCosts[pet + 1] then
			local cost = p.petCosts[pet + 1]
			local need = math.max(0, cost - coins)
			local curText = pet >= 1 and string.format("Current: %s (+%d%% base payout)", p.petNames[pet], petBonusPct) or "Current: No pet equipped"
			local statusLine = need > 0 and string.format("Need %s more coins", commas(need)) or "Ready to buy!"
			progressionRows.petTier.Text = string.format(
				"Pets\n%s\nNext: %s · %s coins (+%d%% base)\n%s",
				curText, p.petNames[pet + 1], commas(cost), nextPetBonusPct, statusLine
			)
			progressionRows.petTier.BackgroundColor3 = need == 0 and BLUE or Color3.fromRGB(48, 54, 68)
			progressionRows.petTier.TextColor3 = need == 0 and WHITE or Color3.fromRGB(175, 182, 198)
		else
			progressionRows.petTier.Text = string.format("Pets\nCurrent: %s (MAX) · +%d%% base payout", p.petNames[pet] or "Golden Gizmo", petBonusPct)
			progressionRows.petTier.BackgroundColor3 = Color3.fromRGB(48, 54, 68)
			progressionRows.petTier.TextColor3 = Color3.fromRGB(175, 182, 198)
		end

		-- Rebirth card: show current/next multiplier, exact cost, and affordability
		local curMult = 1 + rebirths * 0.5
		local nextMult = 1 + (rebirths + 1) * 0.5
		if rebirths < p.maxRebirths then
			local cost = p.rebirthBaseCost * 2 ^ rebirths
			local need = math.max(0, cost - coins)
			local canRebirth = (level >= 3) and (need == 0)
			local reqLine = level < 3 and "Need Power Level 3" or (need > 0 and string.format("Need %s more coins", commas(need)) or "Ready to rebirth!")
			rebirthLabel = string.format(
				"Rebirth %d\nCurrent: x%.1f · Next: x%.1f (+50%% base)\nRequires: Power Lv. 3 + %s coins\n%s",
				rebirths + 1, curMult, nextMult, commas(cost), reqLine
			)
			rebirthConfirmLabel = string.format(
				"Confirm Rebirth: Reset coins & Power Lv\nKeep Pets & Upgrades | x%.1f -> x%.1f\nCost: %s coins",
				curMult, nextMult, commas(cost)
			)
			progressionRows.rebirths.BackgroundColor3 = canRebirth and BLUE or Color3.fromRGB(48, 54, 68)
			progressionRows.rebirths.TextColor3 = canRebirth and WHITE or Color3.fromRGB(175, 182, 198)
		else
			rebirthLabel = "Rebirth maxed"
			rebirthConfirmLabel = "Rebirth maxed"
			progressionRows.rebirths.BackgroundColor3 = Color3.fromRGB(48, 54, 68)
			progressionRows.rebirths.TextColor3 = Color3.fromRGB(175, 182, 198)
		end
		progressionRows.rebirths.Text = rebirthLabel
		coinsLabel.Text = (snap.coins or 0) >= 10000 and shortNum(snap.coins) or commas(snap.coins)
		shopCoins.Text = commas(snap.coins) .. " coins"
		local inv = snap.petInventory or {}
		local maxInv = Config.PetDispenser and Config.PetDispenser.maxInventory or 24
		dispBalance.Text = string.format("Coins: %s | Bag: %d/%d", commas(coins), #inv, maxInv)
		local eqMult = snap.equippedPetMultiplier or 1
		if eqMult <= 1 and (snap.petTier or 0) > 0 then
			eqMult = 1 + snap.petTier * 0.25
		end
		petsSummary.Text = string.format("Active multiplier: x%.2f | Bag: %d/%d", eqMult, #inv, maxInv)
		for _, child in ipairs(petsListFrame:GetChildren()) do
			child:Destroy()
		end
		for idx, entry in ipairs(inv) do
			local pInfo = Config.PetDispenser and Config.PetDispenser.pets[entry.id]
			if pInfo then
				local isEq = (snap.equippedPetUid == entry.uid)
				local rowBtn = button(
					petsListFrame,
					string.format("%s (%s) | x%.2f coins | %s", pInfo.name, pInfo.rarity, pInfo.multiplier, isEq and "EQUIPPED (Tap to Unequip)" or "Tap to Equip"),
					isEq and GREEN or Color3.fromRGB(48, 56, 74),
					14
				)
				rowBtn.Position = UDim2.fromOffset(0, (idx - 1) * 44)
				rowBtn.Size = UDim2.new(1, -8, 0, 38)
				rowBtn.Activated:Connect(function()
					if cb.onEquipPet then
						cb.onEquipPet(entry.uid)
					end
				end)
			end
		end
		petsListFrame.CanvasSize = UDim2.fromOffset(0, #inv * 44)
		bestsText.Text = string.format(
			"Best distance:  %.1f studs\nBest props hit:  %d\nBest score:  %s\nGolden Hardhat:  %s",
			snap.best.distance,
			snap.best.props,
			commas(snap.best.score),
			snap.hat and "UNLOCKED" or "locked (break the sign)"
		)
		for _, id in ipairs(Config.Upgrades.order) do
			local item = Config.Upgrades.items[id]
			local row = rows[id]
			local tier = snap.tiers[id] or 0
			local nextCost = item.costs[tier + 1]
			for p, pip in ipairs(row.pips) do
				pip.BackgroundColor3 = (p <= tier) and YELLOW or GREY
			end
			local effectText
			if id == "spring" then
				effectText = string.format("Launch speed: %d studs/s", math.floor(LaunchMath.speed(tier) + 0.5))
				if nextCost then
					effectText = effectText .. string.format("  ->  %d", math.floor(LaunchMath.speed(tier + 1) + 0.5))
				end
			else
				local list = (id == "rubber") and Config.Physics.dummy.elasticityByTier or Config.Physics.dummy.frictionByTier
				local name = (id == "rubber") and "Bounciness" or "Sliding friction"
				effectText = string.format("%s: %.2f", name, list[tier + 1])
				if nextCost then
					effectText = effectText .. string.format("  ->  %.2f", list[tier + 2])
				end
			end
			row.effect.Text = effectText
			if nextCost then
				row.buy.Text = "BUY  " .. nextCost
				row.buy.BackgroundColor3 = (snap.coins >= nextCost) and GREEN or GREY
			else
				row.buy.Text = "MAXED"
				row.buy.BackgroundColor3 = GREY
			end
		end

		-- Next objective. "Beat your best" on its own says nothing about HOW, so once the cheap
		-- upgrades are gone the goal names the one concrete thing that would raise the score:
		-- the next unbroken item on the board. Falls back to the next upgrade the wallet cannot
		-- yet afford, then to a first score.
		local springTier = snap.tiers.spring or 0
		local nextUpgrade, nextCost = nil, nil
		for _, id in ipairs(Config.Upgrades.order) do
			local item = Config.Upgrades.items[id]
			local tier = (snap.tiers and snap.tiers[id]) or 0
			if tier < Config.Upgrades.maxTier then
				nextUpgrade = item.name
				nextCost = item.costs[tier + 1]
				break
			end
		end
		local best = snap.best or {}
		local bestScore = best.score or 0
		if springTier < 1 then
			goalLabel.Text = string.format("Next: %s - %d coins (you have %d)", Config.Upgrades.items.spring.name, Config.Upgrades.items.spring.costs[1], snap.coins)
		elseif not best.props or (best.props or 0) < 10 then
			-- the reachable, specific goal: more props before you run out of speed
			goalLabel.Text = string.format("Next: hit %d props in one run (best %d)", math.max((best.props or 0) + 1, 3), best.props or 0)
		elseif bestScore > 0 and not (snap.hat or best.hat) then
			goalLabel.Text = "Next: break the final sign for the Golden Hardhat"
		elseif nextUpgrade and nextCost and snap.coins and snap.coins >= nextCost then
			goalLabel.Text = string.format("Next: buy %s - affordable now", nextUpgrade)
		elseif nextUpgrade and nextCost then
			goalLabel.Text = string.format("Next: %s - %d coins (you have %d)", nextUpgrade, nextCost, snap.coins or 0)
		elseif bestScore > 0 then
			goalLabel.Text = string.format("Next: beat your best score of %s", commas(bestScore))
		else
			goalLabel.Text = "Next: set your first best score"
		end

		local springCost = Config.Upgrades.items.spring.costs[springTier + 1]
		if springCost and snap.coins >= springCost then
			ui.setShopHint(string.format("SHOP: %s available - %d coins", Config.Upgrades.items.spring.name, springCost))
		else
			ui.setShopHint(nil)
		end

		ui.updateSaveStatus(snap.status)
	end

	-------------------------------------------------------------------------------------------------
	-- SAVE STATUS (brief §5)
	-- One explanation when temporary-session mode begins, then a compact badge only. The notice is
	-- never reopened by later snapshots, and nothing ever claims data was saved when it was not.
	-------------------------------------------------------------------------------------------------
	ui.saveStatus = nil
	ui.sessionExplained = false

	-- One-line hint at the bottom of the shop: "SPRING available - N coins", or nil to clear it.
	-- This was CALLED from setSnapshot() but never defined, so the first state snapshot would have
	-- raised "attempt to call a nil value" and killed the HUD right after the two startup fixes.
	function ui.setShopHint(text)
		shopNote.Text = text or ""
		shopNote.Visible = (text ~= nil and text ~= "")
	end

	-- Honest audio reporting. Pass Sfx.summary(); this panel never guesses.
	function ui.setAudioStatus(text)
		audioLabel.Text = tostring(text or "")
	end

	-- Used by tests / the build to assert the control exists rather than assuming it does.
	ui.audioControls = { label = audioLabel, button = audioBtn }

	--- Single source of truth for the left-edge status stack.
	---
	--- Called from BOTH setState and applyLayout. Visibility here is derived purely from state, so a
	--- resize (which runs applyLayout without a state change) cannot resurrect a strip that the
	--- state machine has turned off, and cannot hide one it turned on.
	function ui.syncStatusStack()
		local exploring = (ui.state == "Ready") and (not ui.launcherMode)
		if exploringBanner then
			exploringBanner.Visible = exploring and (not isTouch) and (not compact)
		end
		if goal then
			goal.Visible = (ui.state == "Ready")
		end
	end

	function ui.updateSaveStatus(status)
		ui.saveStatus = status
		if status == "session" then
			if not ui.sessionExplained then
				ui.sessionExplained = true
				notice.Visible = true
				notice.BackgroundColor3 = Color3.fromRGB(96, 62, 10)
				noticeLabel.Text = "Temporary session - progress will NOT be saved."
				-- auto-collapse after a short read, but the badge stays for the whole session
				local token = (ui.noticeToken or 0) + 1
				ui.noticeToken = token
				task.delay(10, function()
					if ui.noticeToken == token and ui.saveStatus == "session" then
						notice.Visible = false
					end
				end)
			end
			saveBadge.Visible = true
			saveBadge.Text = "Not saving"
		elseif status == "loading" then
			notice.Visible = true
			notice.BackgroundColor3 = Color3.fromRGB(30, 60, 120)
			noticeLabel.Text = "Loading your saved progress..."
			saveBadge.Visible = false
		elseif status == "saved" then
			notice.Visible = false
			saveBadge.Visible = false
		else
			notice.Visible = false
			saveBadge.Visible = false
		end
	end

	noticeClose.Activated:Connect(function()
		ui.noticeToken = (ui.noticeToken or 0) + 1
		notice.Visible = false
	end)
	saveBadge.Activated:Connect(function()
		-- tapping the badge re-opens the explanation, but it is never automatic
		if ui.saveStatus == "session" then
			notice.Visible = true
			ui.noticeToken = (ui.noticeToken or 0) + 1
		end
	end)

	petsBtn.Activated:Connect(function()
		setModal(petsModal.Visible and nil or "pets")
	end)
	petsClose.Activated:Connect(function()
		setModal(nil)
	end)
	dispClose.Activated:Connect(function()
		autoActive = false
		autoStartBtn.Text = "Start Auto"
		setModal(nil)
	end)
	function ui.openDispenser()
		dispStatus.Text = "Ready to hatch!"
		dispEquipBtn.Visible = false
		dispSkipBtn.Visible = false
		setModal("dispenser")
	end
	function ui.closeDispenser()
		autoActive = false
		autoStartBtn.Text = "Start Auto"
		if dispenserModal.Visible then
			setModal(nil)
		end
	end
	local function updateAutoLabel()
		local costPer = (autoBatch == 3) and Config.PetDispenser.tripleCost or Config.PetDispenser.hatchCost
		local totalBatches = math.floor(autoLimit / autoBatch)
		autoBtn.Text = string.format("Auto: %dx%d (Max %s)", autoBatch, totalBatches, commas(totalBatches * costPer))
	end
	autoBtn.Activated:Connect(function()
		if autoActive then return end
		if autoBatch == 1 and autoLimit == 3 then
			autoBatch, autoLimit = 1, 5
		elseif autoBatch == 1 and autoLimit == 5 then
			autoBatch, autoLimit = 3, 6
		elseif autoBatch == 3 and autoLimit == 6 then
			autoBatch, autoLimit = 3, 9
		else
			autoBatch, autoLimit = 1, 3
		end
		updateAutoLabel()
	end)
	autoStartBtn.Activated:Connect(function()
		if autoActive then
			autoActive = false
			autoStartBtn.Text = "Start Auto"
			dispStatus.Text = "Auto Hatch stopped."
			return
		end
		autoActive = true
		autoRemaining = autoLimit
		autoStartBtn.Text = "Stop Auto"
		dispStatus.Text = string.format("Auto Hatching (%d left)...", autoRemaining)
		if cb.onHatchPet then
			cb.onHatchPet(autoBatch)
		end
	end)
	hatch1Btn.Activated:Connect(function()
		if autoActive then return end
		dispStatus.Text = "Hatching 1..."
		if cb.onHatchPet then cb.onHatchPet(1) end
	end)
	hatch3Btn.Activated:Connect(function()
		if autoActive then return end
		dispStatus.Text = "Hatching 3..."
		if cb.onHatchPet then cb.onHatchPet(3) end
	end)
	dispEquipBtn.Activated:Connect(function()
		if lastHatchedUid and cb.onEquipPet then
			cb.onEquipPet(lastHatchedUid)
		end
	end)
	dispSkipBtn.Activated:Connect(function()
		dispSkipBtn.Visible = false
		if autoActive and autoRemaining > 0 and cb.onHatchPet then
			cb.onHatchPet(autoBatch)
		end
	end)
	function ui.onHatchResult(res)
		if not res or not res.ok then
			autoActive = false
			autoStartBtn.Text = "Start Auto"
			dispStatus.Text = (res and res.reason) or "Hatch failed"
			dispSkipBtn.Visible = false
			return
		end
		local names = {}
		for _, entry in ipairs(res.hatched or {}) do
			local p = Config.PetDispenser.pets[entry.id]
			table.insert(names, p and string.format("%s (x%.2f)", p.name, p.multiplier) or entry.id)
			lastHatchedUid = entry.uid
		end
		dispStatus.Text = "Hatched: " .. table.concat(names, ", ")
		dispEquipBtn.Visible = lastHatchedUid ~= nil
		dispSkipBtn.Visible = true
		if autoActive then
			autoRemaining = math.max(0, autoRemaining - #(res.hatched or {}))
			if autoRemaining >= autoBatch then
				dispStatus.Text = dispStatus.Text .. string.format(" | Auto: %d left", autoRemaining)
				task.delay(0.35, function()
					if autoActive and dispenserModal.Visible and cb.onHatchPet then
						cb.onHatchPet(autoBatch)
					end
				end)
			else
				autoActive = false
				autoStartBtn.Text = "Start Auto"
			end
		end
	end
	shopBtn.Activated:Connect(function()
		if shop.Visible and not showingProgression then
			setModal(nil)
		else
			setShopTab(false)
			setModal("shop")
		end
	end)
	progressionBtn.Activated:Connect(function()
		if shop.Visible and showingProgression then
			setModal(nil)
		else
			setShopTab(true)
			setModal("shop")
		end
	end)
	infoBtn.Activated:Connect(function()
		if info.Visible then
			setModal(nil)
		else
			setModal("info")
		end
	end)
	shopClose.Activated:Connect(function()
		setModal(nil)
	end)
	infoClose.Activated:Connect(function()
		setModal(nil)
	end)
	backdrop.Activated:Connect(function()
		setModal(nil)
	end)

	-------------------------------------------------------------------------------------------------
	-- guide (session only)
	-------------------------------------------------------------------------------------------------
	local guideStep = 0
	local function renderGuide()
		if guideStep >= 3 or ui.guideDismissed then
			guide.Visible = false
			return
		end
		guide.Visible = true
		if guideStep == 0 then
			guideLabel.Text = "1/3  Aim at the crates."
		elseif guideStep == 1 then
			guideLabel.Text = "2/3  Launch Buster!"
		else
			guideLabel.Text = "3/3  Buy a Heavy Spring upgrade."
		end
	end
	guideClose.Activated:Connect(function()
		ui.guideDismissed = true
		guide.Visible = false
	end)
	function ui.guideAdvance(step)
		guideStep = math.max(guideStep, step)
		renderGuide()
	end
	function ui.guideOfferUpgrade(show)
		if show and guideStep < 2 then
			guideStep = 2
		end
		renderGuide()
	end

	-------------------------------------------------------------------------------------------------
	-- banner
	-------------------------------------------------------------------------------------------------
	function ui.banner(text, seconds)
		bannerToken = bannerToken + 1
		local token = bannerToken
		bannerLabel.Text = text
		bannerFrame.Visible = true
		local restY = ui.layout and ui.layout.usableY0 or ui.px(8)
		bannerFrame.Position = UDim2.new(0.5, 0, 0, restY - ui.px(56))
		TweenService:Create(bannerFrame, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Position = UDim2.new(0.5, 0, 0, restY),
		}):Play()
		task.delay(seconds or 3.5, function()
			if token ~= bannerToken then
				return
			end
			local out = TweenService:Create(bannerFrame, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
				Position = UDim2.new(0.5, 0, 0, restY - ui.px(56)),
			})
			out:Play()
			out.Completed:Connect(function()
				if token == bannerToken then
					bannerFrame.Visible = false
				end
			end)
		end)
	end

	function ui.pulseLaunch()
		if not launchBtn then
			return
		end
		local original = launchBtn.Size
		local grow = UDim2.fromOffset(original.X.Offset + ui.px(10), original.Y.Offset + ui.px(6))
		TweenService:Create(launchBtn, TweenInfo.new(0.16), { Size = grow }):Play()
		task.delay(0.18, function()
			TweenService:Create(launchBtn, TweenInfo.new(0.22), { Size = original }):Play()
		end)
	end

	-------------------------------------------------------------------------------------------------
	-- result card
	-------------------------------------------------------------------------------------------------
	local RESULT_TITLES = {
		settled = "RUN COMPLETE",
		timeout = "TIME'S UP",
		bounds = "OUT OF BOUNDS",
		abort = "RUN ENDED",
		lost = "BUSTER LOST",
	}

	function ui.showResult(payload)
		local r = payload.result
		resultTitle.Text = RESULT_TITLES[payload.reason] or "RUN COMPLETE"
		local names = {
			string.format("Distance %.1f", r.distance),
			-- The crate line shows the COUNT and the summed VALUE, because with tiers the two are
			-- no longer proportional: 3 far crates and 3 near crates read the same "x3" but pay
			-- 300 vs 150. Showing only the count would be actively misleading.
			r.crates > 0 and string.format("Crates x%d (mixed tiers)", r.crates) or "Crates x0",
			string.format("Pins x%d", r.pins),
			"Landing " .. (r.landing or "-"),
			r.signBroken and "SIGN BROKEN" or "Sign intact",
		}
		local values = {
			tostring(r.distancePoints),
			tostring(r.cratePoints),
			tostring(r.pinPoints),
			tostring(r.landingBonus),
			commas(r.signBonus),
		}
		resultNames.Text = table.concat(names, "\n")
		resultValues.Text = table.concat(values, "\n")
		resultTotal.Text = string.format("%s pts  |  +%d coins", commas(r.total), r.coins)
		local newBest = payload.newBest and (payload.newBest.distance or payload.newBest.score)
		bestBadge.Visible = newBest == true
		local extras = {}
		if r.contract then
			if r.contract.completed then
				table.insert(extras, string.format("%s: COMPLETE (+%s bonus)", r.contract.name, commas(r.contract.bonusCoins)))
			else
				table.insert(extras, string.format("%s: Missed (%s)", r.contract.name, r.contract.goalText))
			end
		end
		if (r.contractBonus or 0) > 0 then
			table.insert(extras, string.format("Run coins: %s | Challenge bonus: +%s | Total coins: %s", commas(r.runCoins or 0), commas(r.contractBonus), commas(r.coins)))
		elseif r.baseCoins and ((r.petTier or 0) > 0 or (r.rebirths or 0) > 0) then
			local parts = { string.format("Base %s", commas(r.baseCoins)) }
			if (r.petTier or 0) > 0 then
				table.insert(parts, string.format("Pet +%d%%", r.petTier * 25))
			end
			if (r.rebirths or 0) > 0 then
				table.insert(parts, string.format("Rebirth +%d%%", r.rebirths * 50))
			end
			table.insert(parts, string.format("Final +%s coins", commas(r.coins)))
			table.insert(extras, table.concat(parts, " | "))
		end
		if payload.hatUnlocked then
			table.insert(extras, "GOLDEN HARDHAT UNLOCKED")
		elseif payload.phrase and payload.phrase ~= "" then
			table.insert(extras, payload.phrase)
		end
		resultExtra.Text = table.concat(extras, "  ")
		resultExtra.Visible = resultExtra.Text ~= ""
		-- Show "Try the Pins" after a crate-heavy run with zero pins
		tryPins.Visible = (r.crates or 0) >= 4 and (r.pins or 0) == 0
		tryPins.Text = "Try the Pins"
		if ui.layout and ui.layout.result then
			layoutResult(ui.layout, ui.layout.result)
		end
		-- the result stays up until the player presses Try Again (brief §3)
		if payload.manualResult then
			resultHint.Text = "Results stay up until Try Again."
		else
			resultHint.Text = "Press Try Again when ready."
		end
		result.Visible = true
		ui.resetting = false
		tryAgain.Text = "Try Again"
		scoreLabel.Text = commas(r.total)
		distLabel.Text = string.format("%.1f", r.distance)
	end

	function ui.hideResult()
		result.Visible = false
		bestBadge.Visible = false
	end

	function ui.setPhotoMode(on)
		-- During flight the flight HUD stays: coins, live score and distance must remain readable
		-- (brief §4). Only the optional strips are hidden.
		stats.Visible = true
		goal.Visible = (not on) and ui.state == "Ready"
		guide.Visible = (not on) and (guideStep < 3) and (not ui.guideDismissed)
	end

	applyLayoutNow()
	local function hookViewport()
		local camera = workspace.CurrentCamera
		if camera then
			camera:GetPropertyChangedSignal("ViewportSize"):Connect(applyLayoutNow)
			applyLayoutNow()
		end
	end
	hookViewport()
	workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(hookViewport)
	-- the safe area can change when the topbar hides/shows or the device rotates.
	-- NOTE: this must be applyLayoutNow. An earlier version connected the bare name `applyLayout`,
	-- which is not a local in this scope, so it resolved to a nil GLOBAL and the connection threw
	-- "Passed value is not a function" -- a real Studio error, not a warning. It was also wrapped in
	-- a pcall, which is how a dead layout hook can survive a whole release unnoticed.
	do
		local connected = pcall(function()
			GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(applyLayoutNow)
		end)
		if not connected then
			-- Degrade, do not die: the layout is still refreshed on viewport/camera changes below.
			warn("[CrashLab] TopbarInset changed-signal unavailable; safe-area relayout will not fire")
		end
	end

	renderGuide()
	ui.canLaunch = false
	ui.showPanel = setModal
	ui.relayout = applyLayoutNow
	ui.applyLayout = applyLayoutNow
	ui.isCompact = function()
		return compact
	end
	return ui
end

return UI
