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

-- Pure layout maths, exposed so the headless tests can assert it without a viewport.
-- Returns a table of concrete pixel rects for one viewport size + safe inset.
--   W,H      : viewport in pixels
--   insetL/T : safe-area insets in pixels (topbar on desktop, notch on phones)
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
	local menuW = compact and math.min(pxOf(300), rect.usableW) or pxOf(300)
	local menuH = compact and pxOf(46) or pxOf(52)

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

	-- ---- save notice under the header stack ----
	local headerBottom = math.max(rect.stats.y + statsH, rect.menu.y + menuH)
	rect.notice = {
		x = rect.usableX0,
		y = headerBottom + 8,
		w = math.min(pxOf(430), rect.usableW),
		h = pxOf(42),
	}
	rect.saveBadge = { x = rect.usableX0, y = headerBottom + 8, w = pxOf(112), h = pxOf(28) }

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
	local aimW = compact and math.floor(rect.usableW * 0.42) or pxOf(232)
	aimW = math.max(math.min(aimW, pxOf(252)), pxOf(150))
	local aimH = pxOf(140)
	rect.aim = { x = rect.usableX0, y = rect.usableY1 - aimH, w = aimW, h = aimH }

	-- On a narrow screen the aim panel and action cluster can meet in the middle. If they would,
	-- the aim panel shrinks so both keep a gap: this is the real fix for overlapping panels.
	local gap = 8
	local overlap = (rect.aim.x + rect.aim.w + gap) - rect.actions.x
	if overlap > 0 then
		rect.aim.w = math.max(pxOf(120), rect.aim.w - overlap)
	end
	-- and the aim toggle sits above the aim panel when compact
	rect.aimToggle = { x = rect.aim.x, y = rect.aim.y - pxOf(48) - 8, w = pxOf(96), h = pxOf(44) }

	-- ---- result card: never over the centre of the action ----
	local resultW = compact and rect.usableW or pxOf(330)
	local resultH = pxOf(330)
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
		rect.result.h = math.max(pxOf(200), math.min(resultH, rect.usableY1 - rect.result.y - pxOf(104)))
	end

	-- ---- goal + guide strips: left edge under the header, hidden when compact ----
	rect.goal = { x = rect.usableX0, y = rect.notice.y + rect.notice.h + 6, w = math.min(pxOf(320), rect.usableW), h = pxOf(28) }
	rect.guide = { x = rect.usableX0, y = rect.goal.y + rect.goal.h + 4, w = math.min(pxOf(330), rect.usableW), h = pxOf(34) }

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
		hold = { yaw = 0, pitch = 0 },
		holdSince = { yaw = 0, pitch = 0 },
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
	local shopBtn = button(menu, "UPGRADES", BLUE, 18)
	local infoBtn = button(menu, "RECORDS & HELP", GREY, 15)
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
	noticeLabel.TextTruncate = Enum.TextTruncate.AtEnd
	local noticeClose = button(notice, CLOSE_GLYPH, GREY, 16)
	local saveBadge = button(gui, "Not saving", Color3.fromRGB(150, 104, 16), 13)
	saveBadge.Visible = false

	-------------------------------------------------------------------------------------------------
	-- goal + guide strips
	-------------------------------------------------------------------------------------------------
	local goal = frame("Goal", false)
	local goalLabel = label(goal, "", 15, AMBER_TEXT, TEXT_FONT, Enum.TextXAlignment.Left)
	goalLabel.Size = UDim2.fromScale(1, 1)
	goalLabel.TextTruncate = Enum.TextTruncate.AtEnd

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
	local aimTitle = label(aim, "AIM", 13, YELLOW, TEXT_FONT, Enum.TextXAlignment.Left)
	local yawLabel, pitchLabel
	local aimRows = {}
	local function holdButton(axis, dir)
		local b = button(aim, dir < 0 and "-" or "+", BLUE, 22)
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
		local minus = holdButton(axis, -1)
		local value = label(row, initial, 20, WHITE, TITLE_FONT)
		value.TextTruncate = Enum.TextTruncate.None
		local plus = holdButton(axis, 1)
		aimRows[axis] = { row = row, title = t, minus = minus, value = value, plus = plus }
		return value
	end
	-- Renamed from YAW / PITCH to DIRECTION / ANGLE (brief §4).
	yawLabel = buildAimRow(1, "DIRECTION", "yaw", "0 deg")
	pitchLabel = buildAimRow(2, "ANGLE", "pitch", "25 deg")

	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			ui.hold.yaw = 0
			ui.hold.pitch = 0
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
	local hintLabel = label(hint, "Q/E aim  |  Z/X angle  |  F launch  |  R reset", 13, MUTED, TEXT_FONT, Enum.TextXAlignment.Right)
	hintLabel.Size = UDim2.fromScale(1, 1)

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

	local info = frame("Info", true)
	info.Visible = false
	local infoTitle = label(info, "RECORDS & HELP", 24, YELLOW, TITLE_FONT, Enum.TextXAlignment.Left)
	local infoClose = button(info, CLOSE_GLYPH, RED, 20)
	local bestsTitle = label(info, "BEST RUNS", 14, MUTED, TEXT_FONT, Enum.TextXAlignment.Left)
	local bestsText = label(info, "", 16, WHITE, TEXT_FONT, Enum.TextXAlignment.Left)
	local helpTitle = label(info, "HOW SCORING WORKS", 14, MUTED, TEXT_FONT, Enum.TextXAlignment.Left)
	local helpLabel = label(info, "", 14, Color3.fromRGB(220, 230, 255), TEXT_FONT, Enum.TextXAlignment.Left)
	local ex = Scoring.examples()
	helpLabel.Text = table.concat({
		"Score = floor(distance x 2) + props + landing + sign",
		string.format("Crate %d  |  Pin %d  |  Sign %s", Config.Scoring.crate, Config.Scoring.pin, commas(Config.Scoring.sign)),
		string.format("Landing: Bronze %d, Silver %d, Gold %d (one only)", Config.Scoring.landing.Bronze, Config.Scoring.landing.Silver, Config.Scoring.landing.Gold),
		"Each prop scores once per run. Coins = ceil(score / 10)",
		string.format("Example: %s = %s pts = %d coins", ex[1].text, commas(ex[1].result.total), ex[1].result.coins),
		string.format("Example: %s = %s pts = %d coins", ex[2].text, commas(ex[2].result.total), ex[2].result.coins),
		"Break the final sign to unlock the Golden Hardhat.",
	}, "\n")
	local reducedBtn = button(info, "REDUCED MOTION: OFF", GREY, 15)
	local reduced = false
	reducedBtn.Activated:Connect(function()
		reduced = not reduced
		reducedBtn.Text = reduced and "REDUCED MOTION: ON" or "REDUCED MOTION: OFF"
		reducedBtn.BackgroundColor3 = reduced and GREEN or GREY
		cb.onReducedMotion(reduced)
	end)

	-- Sound: one honest status line plus a mute toggle. The status line is filled from
	-- Sfx.summary(), so this panel can never claim the game has audio it does not have.
	local audioLabel = label(info, "", 12, MUTED, TEXT_FONT, Enum.TextXAlignment.Left)
	audioLabel.TextWrapped = false
	local audioBtn = button(info, "SOUND: ON", GREY, 15)
	local muted = false
	audioBtn.Activated:Connect(function()
		muted = not muted
		audioBtn.Text = muted and "SOUND: MUTED" or "SOUND: ON"
		audioBtn.BackgroundColor3 = muted and GREY or GREEN
		if cb.onMuteAudio then
			cb.onMuteAudio(muted)
		end
	end)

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
	local resultHint = label(result, "Press Try Again when you are ready.", 12, MUTED, TEXT_FONT)
	local tryAgain = button(result, "Try Again", GREEN, 20)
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
		shopClose.AnchorPoint = Vector2.new(0, 0)
		place(shopClose, m, m.w - px(52), px(8), px(44), px(36))
		shopClose.TextSize = rect.font(20)

		local R = rect.shopRow
		for i, id in ipairs(Config.Upgrades.order) do
			local row = rows[id]
			local y = R.y0 - m.y + (i - 1) * (R.h + R.gap)
			place(row.row, { x = m.x + px(10), y = 0, w = R.w, h = R.h }, 0, y)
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
		shopNote.Position = UDim2.fromOffset(16, m.h - px(34))
		shopNote.Size = UDim2.fromOffset(m.w - 32, px(24))
		shopNote.TextSize = rect.font(13)
	end

	local function layoutInfoModal(rect)
		local m = rect.modal
		place(info, m)
		infoTitle.Position = UDim2.fromOffset(16, 10)
		infoTitle.Size = UDim2.fromOffset(m.w - 100, px(32))
		infoTitle.TextSize = rect.font(24)
		infoClose.AnchorPoint = Vector2.new(0, 0)
		place(infoClose, m, m.w - px(52), px(8), px(44), px(36))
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
		local halfW = math.floor((m.w - 32 - px(8)) / 2)
		reducedBtn.AnchorPoint = Vector2.new(0, 0)
		reducedBtn.Position = UDim2.fromOffset(16, m.h - reducedH - px(10))
		reducedBtn.Size = UDim2.fromOffset(halfW, reducedH)
		reducedBtn.TextSize = rect.font(13)
		audioBtn.AnchorPoint = Vector2.new(0, 0)
		audioBtn.Position = UDim2.fromOffset(16 + halfW + px(8), m.h - reducedH - px(10))
		audioBtn.Size = UDim2.fromOffset(halfW, reducedH)
		audioBtn.TextSize = rect.font(13)
	end

	local function layoutResult(rect, r)
		place(result, r)
		local w, h = r.w, r.h
		resultTitle.Position = UDim2.fromOffset(10, 6)
		resultTitle.Size = UDim2.fromOffset(w - 20, px(28))
		resultTitle.TextSize = rect.font(19)
		resultNames.Position = UDim2.fromOffset(12, px(40))
		resultNames.Size = UDim2.fromOffset(math.floor(w * 0.55), px(110))
		resultNames.TextSize = rect.font(14)
		resultValues.Position = UDim2.fromOffset(math.floor(w * 0.56), px(40))
		resultValues.Size = UDim2.fromOffset(w - math.floor(w * 0.56) - 12, px(110))
		resultValues.TextSize = rect.font(14)
		resultTotal.Position = UDim2.fromOffset(10, px(156))
		resultTotal.Size = UDim2.fromOffset(w - 20, px(32))
		resultTotal.TextSize = rect.font(19)
		bestBadge.Position = UDim2.fromOffset(10, px(194))
		bestBadge.Size = UDim2.fromOffset(px(110), px(22))
		bestBadge.TextSize = rect.font(13)
		resultExtra.Position = UDim2.fromOffset(10, px(222))
		resultExtra.Size = UDim2.fromOffset(w - 20, px(24))
		resultExtra.TextSize = rect.font(13)
		resultHint.Position = UDim2.fromOffset(10, px(250))
		resultHint.Size = UDim2.fromOffset(w - 20, px(20))
		resultHint.TextSize = rect.font(12)
		tryAgain.AnchorPoint = Vector2.new(0, 0)
		tryAgain.Position = UDim2.fromOffset(10, h - px(56))
		tryAgain.Size = UDim2.fromOffset(w - 20, px(46))
		tryAgain.TextSize = rect.font(19)
	end

	local function layoutAim(rect)
		local r = rect.aim
		place(aim, r)
		aimTitle.Position = UDim2.fromOffset(10, 4)
		aimTitle.Size = UDim2.fromOffset(r.w - 20, px(14))
		aimTitle.TextSize = rect.font(12)
		local rowH = math.floor((r.h - px(24)) / 2)
		local btn = math.min(px(40), math.max(26, math.floor(r.w * 0.16)))
		for i, axis in ipairs({ "yaw", "pitch" }) do
			local row = aimRows[axis]
			row.row.Position = UDim2.fromOffset(8, px(20) + (i - 1) * rowH)
			row.row.Size = UDim2.fromOffset(r.w - 16, rowH)
			row.title.Position = UDim2.fromOffset(0, math.floor(rowH * 0.28))
			row.title.Size = UDim2.fromOffset(math.floor(r.w * 0.36), px(16))
			row.title.TextSize = rect.font(12)
			row.minus.AnchorPoint = Vector2.new(0, 0)
			row.minus.Position = UDim2.fromOffset(math.floor(r.w * 0.38), math.floor((rowH - btn) / 2))
			row.minus.Size = UDim2.fromOffset(btn, btn)
			row.minus.TextSize = rect.font(20)
			row.value.Position = UDim2.fromOffset(math.floor(r.w * 0.38) + btn + 2, math.floor(rowH * 0.22))
			row.value.Size = UDim2.fromOffset(math.max(px(44), math.floor(r.w * 0.20)), px(24))
			row.value.TextSize = rect.font(17)
			row.plus.AnchorPoint = Vector2.new(1, 0)
			row.plus.Position = UDim2.fromOffset(r.w - 8, math.floor((rowH - btn) / 2))
			row.plus.Size = UDim2.fromOffset(btn, btn)
			row.plus.TextSize = rect.font(20)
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
		local half = math.floor((r.w - px(6)) / 2)
		shopBtn.AnchorPoint = Vector2.new(0, 0)
		shopBtn.Position = UDim2.fromOffset(0, 0)
		shopBtn.Size = UDim2.fromOffset(half, r.h)
		-- rect.font() carries the legibility floor; the old math.max(12, ...) / math.max(11, ...)
		-- bypassed it, so on a 390-wide phone the two menu buttons dropped to 12 and 11 px.
		shopBtn.TextSize = math.min(rect.font(18), math.max(rect.font(12), math.floor(r.h * 0.38)))
		infoBtn.AnchorPoint = Vector2.new(0, 0)
		infoBtn.Position = UDim2.fromOffset(half + px(6), 0)
		infoBtn.Size = UDim2.fromOffset(r.w - half - px(6), r.h)
		infoBtn.TextSize = math.min(rect.font(16), math.max(rect.font(12), math.floor(r.h * 0.34)))
		shopBadge.Position = UDim2.fromOffset(half - 20, 2)
	end

	local function applyLayout()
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
		layoutActions(rect)
		layoutShopModal(rect)
		layoutInfoModal(rect)
		layoutResult(rect, rect.result)

		-- save notice / badge
		place(notice, rect.notice)
		noticeLabel.TextSize = rect.font(13)
		noticeClose.AnchorPoint = Vector2.new(1, 0)
		noticeClose.Position = UDim2.new(1, -6, 0, (rect.notice.h - pxOf(28)) / 2)
		noticeClose.Size = UDim2.fromOffset(pxOf(26), pxOf(26))
		noticeClose.TextSize = rect.font(15)
		place(saveBadge, rect.saveBadge)
		saveBadge.TextSize = rect.font(13)

		-- goal + guide
		place(goal, rect.goal)
		goalLabel.TextSize = rect.font(15)
		place(guide, rect.guide)
		guideLabel.TextSize = rect.font(14)
		guideClose.AnchorPoint = Vector2.new(1, 0)
		guideClose.Position = UDim2.new(1, -4, 0, (rect.guide.h - pxOf(24)) / 2)
		guideClose.Size = UDim2.fromOffset(pxOf(24), pxOf(24))
		guideClose.TextSize = rect.font(14)

		-- hint (never on touch)
		place(hint, rect.hint)
		hintLabel.TextSize = rect.font(13)
		hint.Visible = (not isTouch) and (not compact) and (ui.state == "Ready")

		-- compact aim toggle
		place(aimToggle, rect.aimToggle)
		aimToggle.TextSize = rect.font(16)
		aimToggle.Visible = compact and ui.state == "Ready"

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

		-- state-driven visibility for the aim panel / toggle
		local flying = (ui.state == "Flying" or ui.state == "Resolved")
		if compact then
			aim.Visible = (not flying) and aimOpen
			aimToggle.Visible = (not flying) and (ui.state == "Ready")
		else
			aim.Visible = not flying
			aimToggle.Visible = false
		end
	end

	-------------------------------------------------------------------------------------------------
	-- transitions
	-------------------------------------------------------------------------------------------------
	local function setModal(which)
		shop.Visible = (which == "shop")
		info.Visible = (which == "info")
		backdrop.Visible = shop.Visible or info.Visible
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

	function ui.setAim(yaw, pitch)
		yawLabel.Text = fmtAngle(yaw)
		pitchLabel.Text = fmtAngle(pitch)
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
	function ui.setState(state, ready)
		ui.state = state
		local canLaunch = ready and state == "Ready"
		launchBtn.BackgroundColor3 = canLaunch and GREEN or GREY
		-- The result card carries its own Try Again button, so the big launch button is hidden
		-- while a result is showing rather than offering a second way to do the same thing.
		launchBtn.Visible = (state == "Ready") or (state == "Loading")
		resetBtn.Visible = (state ~= "Loading") and (state ~= "Resolved")
		if not ready or state == "Loading" then
			launchBtn.Text = "LOADING..."
		elseif state == "Flying" then
			launchBtn.Text = "BUSTER IN FLIGHT"
		else
			launchBtn.Text = "Launch Buster"
		end
		ui.canLaunch = canLaunch

		local flying = (state == "Flying" or state == "Resolved")
		if compact then
			aim.Visible = (not flying) and aimOpen
		else
			aim.Visible = not flying
		end
		aimToggle.Visible = compact and (not flying) and (state == "Ready")
		shopBtn.Visible = not flying
		infoBtn.Visible = not flying
		goal.Visible = (state == "Ready")
		hint.Visible = (not compact) and (not isTouch) and (not flying)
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
		coinsLabel.Text = commas(snap.coins)
		shopCoins.Text = commas(snap.coins) .. " coins"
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

	shopBtn.Activated:Connect(function()
		if shop.Visible then
			setModal(nil)
		else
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
			string.format("Crates x%d", r.crates),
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
		if payload.hatUnlocked then
			extras[1] = "GOLDEN HARDHAT UNLOCKED"
		elseif payload.phrase and payload.phrase ~= "" then
			extras[1] = payload.phrase
		end
		resultExtra.Text = table.concat(extras, "  ")
		resultExtra.Visible = resultExtra.Text ~= ""
		-- the result stays up until the player presses Try Again (brief §3)
		if payload.manualResult then
			resultHint.Text = "Results stay up until you press Try Again."
		else
			resultHint.Text = "Press Try Again when you are ready."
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

	applyLayout()
	local function hookViewport()
		local camera = workspace.CurrentCamera
		if camera then
			camera:GetPropertyChangedSignal("ViewportSize"):Connect(applyLayout)
			applyLayout()
		end
	end
	hookViewport()
	workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(hookViewport)
	-- the safe area can change when the topbar hides/shows or the device rotates
	pcall(function()
		GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(applyLayout)
	end)

	renderGuide()
	ui.canLaunch = false
	ui.showPanel = setModal
	ui.relayout = applyLayout
	ui.isCompact = function()
		return compact
	end
	return ui
end

return UI
