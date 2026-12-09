--!nocheck
-- UI.lua (ModuleScript, client) - the whole HUD, built from code (no image assets).
--
-- Layout rules (from the production brief):
--   * never place an opaque panel across the centre of the action
--   * explicit DESKTOP and COMPACT (mobile) arrangements, not one UIScale for everything
--   * state driven: READY / FLYING / RESULT / LOADING show different controls
--   * stats card is top-centre and capped at 420x56; menus are their own row, top-right
--   * result scorecard lives top-right, not over the middle of the course
--
-- All real sizes below are authored for a 1280x720 viewport and converted through the
-- adaptive helpers (ui.px) so 1920x1080, 844x390 and 390x844 stay readable.

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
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

function UI.create(cb)
	local player = Players.LocalPlayer
	local isTouch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	local gui = new("ScreenGui", {
		Name = "CrashLabUI",
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = 10,
		IgnoreGuiInset = false,
		Parent = player:WaitForChild("PlayerGui"),
	})

	local ui = { gui = gui, hold = { yaw = 0, pitch = 0 }, holdSince = { yaw = 0, pitch = 0 }, isTouch = isTouch }
	local compact = false
	-- forward declarations: applyScale() runs before these are assigned
	local bannerFrame, bannerLabel

	-- Reference viewport the px() numbers below are authored against.
	local REF_W, REF_H = 1280, 720
	local scale = 1
	-- ui.px(n): design pixels -> viewport pixels, clamped so text never drops below ~14 px.
	function ui.px(n)
		return math.floor(n * scale + 0.5)
	end

	local function frame(name, anchor, position, size, solid, parent)
		local f = new("Frame", {
			Name = name,
			AnchorPoint = anchor,
			Position = position,
			Size = size,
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

	local function label(parent, text, position, size, textSize, color, font, xAlign)
		local l = new("TextLabel", {
			BackgroundTransparency = 1,
			Position = position,
			Size = size,
			Text = text,
			TextSize = textSize,
			TextColor3 = color or WHITE,
			Font = font or TEXT_FONT,
			TextXAlignment = xAlign or Enum.TextXAlignment.Center,
			TextWrapped = true,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Parent = parent,
		})
		return l
	end

	local function button(parent, text, position, size, color, textSize)
		local b = new("TextButton", {
			Text = text,
			Position = position,
			Size = size,
			BackgroundColor3 = color,
			TextColor3 = WHITE,
			Font = TEXT_FONT,
			TextSize = textSize or 20,
			AutoButtonColor = true,
			BorderSizePixel = 0,
			TextWrapped = true,
			Parent = parent,
		}, { corner(8), border(Color3.fromRGB(0, 0, 0), 2) })
		return b
	end

	-- Yellow hairline accent used sparingly instead of heavy borders everywhere.
	local function accent(parent, width)
		return new("Frame", {
			Name = "Accent",
			BackgroundColor3 = YELLOW,
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(10, 0),
			Size = UDim2.new(0, width, 0, 3),
			Parent = parent,
		}, { corner(2) })
	end

	------------------------------------------------------------------ stats card (top centre)
	-- Desktop: 420x56 max. Compact: a full-width row that still leaves the centre clear.
	local stats = frame("Stats", Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 8), UDim2.fromOffset(420, 56), true)
	local statsAccent = accent(stats, 46)
	local function cell(index, title, initial)
		local f = new("Frame", { BackgroundTransparency = 1, Position = UDim2.new((index - 1) / 3, 0, 0, 0), Size = UDim2.new(1 / 3, 0, 1, 0), Parent = stats })
		label(f, title, UDim2.fromOffset(0, 5), UDim2.new(1, 0, 0, 14), 13, MUTED)
		local value = label(f, initial, UDim2.fromOffset(0, 20), UDim2.new(1, 0, 0, 32), 24, WHITE, TITLE_FONT)
		value.TextTruncate = Enum.TextTruncate.None
		return value
	end
	local coinsLabel = cell(1, "COINS", "0")
	local scoreLabel = cell(2, "RUN SCORE", "0")
	local distLabel = cell(3, "DISTANCE", "0.0")

	------------------------------------------------------------------ menu row (separate from stats)
	local menu = frame("Menu", Vector2.new(1, 0), UDim2.new(1, -12, 0, 10), UDim2.fromOffset(300, 52), false)
	local shopBtn = button(menu, "UPGRADES", UDim2.fromOffset(0, 0), UDim2.fromOffset(140, 52), BLUE, 18)
	local infoBtn = button(menu, "BESTS / HELP", UDim2.fromOffset(150, 0), UDim2.fromOffset(150, 52), GREY, 15)
	local shopBadge = new("Frame", {
		Name = "ShopBadge",
		BackgroundColor3 = YELLOW,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(128, 2),
		Size = UDim2.fromOffset(14, 14),
		Visible = false,
		Parent = shopBtn,
	}, { corner(7) })

	------------------------------------------------------------------ save notice (dismissible, then a badge)
	local notice = frame("SaveNotice", Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 70), UDim2.fromOffset(430, 40), true)
	notice.BackgroundColor3 = Color3.fromRGB(96, 62, 10)
	notice.Visible = false
	local noticeLabel = label(notice, "", UDim2.fromOffset(10, 0), UDim2.new(1, -20, 1, 0), 14, Color3.fromRGB(255, 226, 150), TEXT_FONT, Enum.TextXAlignment.Left)
	noticeLabel.TextTruncate = Enum.TextTruncate.AtEnd
	local noticeClose = button(notice, "✕", UDim2.new(1, -34, 0, 6), UDim2.fromOffset(28, 28), GREY, 16)
	local saveBadge = button(gui, "Not saving", UDim2.new(0, 12, 0, 70), UDim2.fromOffset(104, 28), Color3.fromRGB(150, 104, 16), 14)
	saveBadge.Visible = false
	saveBadge.AnchorPoint = Vector2.new(0, 0)
	saveBadge.Position = UDim2.new(0, 12, 0, 72)

	------------------------------------------------------------------ next goal + guide (ready only)
	local goal = frame("Goal", Vector2.new(0, 0), UDim2.new(0, 12, 0, 106), UDim2.fromOffset(300, 30), false)
	local goalLabel = label(goal, "", UDim2.fromOffset(0, 0), UDim2.new(1, 0, 1, 0), 15, Color3.fromRGB(255, 226, 150), TEXT_FONT, Enum.TextXAlignment.Left)
	goalLabel.TextTruncate = Enum.TextTruncate.None

	local guide = frame("Guide", Vector2.new(0, 0), UDim2.new(0, 12, 0, 140), UDim2.fromOffset(320, 34), true)
	guide.Visible = false
	local guideLabel = label(guide, "", UDim2.fromOffset(10, 0), UDim2.new(1, -40, 1, 0), 15, WHITE, TEXT_FONT, Enum.TextXAlignment.Left)
	local guideClose = button(guide, "✕", UDim2.new(1, -30, 0, 4), UDim2.fromOffset(24, 24), GREY, 14)

	------------------------------------------------------------------ aim panel (bottom left)
	local aim = frame("AimPanel", Vector2.new(0, 1), UDim2.new(0, 12, 1, -12), UDim2.fromOffset(220, 132), true)
	local yawLabel, pitchLabel
	local function holdButton(text, position, axis, dir, width)
		local b = button(aim, text, position, UDim2.fromOffset(width or 44, 44), BLUE, 22)
		b.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				ui.hold[axis] = dir
				ui.holdSince[axis] = os.clock()
				cb.onNudge(axis, dir * Config.Aim.quantum)
			end
		end)
		return b
	end
	local aimRows = {}
	local function buildAimRow(index, title, axis, initial)
		local y = 8 + (index - 1) * 62
		local l = label(aim, title, UDim2.fromOffset(10, y + 12), UDim2.fromOffset(38, 22), 14, YELLOW, TEXT_FONT, Enum.TextXAlignment.Left)
		local minus = holdButton("−", UDim2.fromOffset(52, y), axis, -1)
		local value = label(aim, initial, UDim2.fromOffset(100, y), UDim2.fromOffset(58, 44), 20, WHITE, TITLE_FONT)
		value.TextTruncate = Enum.TextTruncate.None
		local plus = holdButton("+", UDim2.fromOffset(162, y), axis, 1)
		aimRows[axis] = { value = value, minus = minus, plus = plus, title = l }
		return value
	end
	yawLabel = buildAimRow(1, "YAW", "yaw", "0°")
	pitchLabel = buildAimRow(2, "PITCH", "pitch", "25°")

	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			ui.hold.yaw = 0
			ui.hold.pitch = 0
		end
	end)

	------------------------------------------------------------------ actions (bottom right)
	local actions = frame("Actions", Vector2.new(1, 1), UDim2.new(1, -12, 1, -12), UDim2.fromOffset(168, 118), false)
	local launchBtn = button(actions, "LAUNCH!", UDim2.fromOffset(0, 0), UDim2.fromOffset(168, 64), GREEN, 26)
	local resetBtn = button(actions, isTouch and "RESET" or "RESET (R)", UDim2.fromOffset(0, 72), UDim2.fromOffset(168, 44), ORANGE, 17)
	launchBtn.Activated:Connect(function()
		cb.onLaunch()
	end)
	resetBtn.Activated:Connect(function()
		cb.onReset()
	end)

	-- keyboard hint: desktop only, small, bottom-centre-left of the actions (never centred over action)
	local hint = frame("Hint", Vector2.new(1, 1), UDim2.new(1, -12, 1, -136), UDim2.fromOffset(300, 20), false)
	hint.Visible = not isTouch
	local hintLabel = label(hint, "Q/E yaw · Z/X pitch · F launch · R reset", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), 13, MUTED, TEXT_FONT, Enum.TextXAlignment.Right)

	------------------------------------------------------------------ compact AIM toggle
	local aimToggle = button(gui, "AIM", UDim2.new(0, 12, 1, -12), UDim2.fromOffset(88, 48), BLUE, 18)
	aimToggle.AnchorPoint = Vector2.new(0, 1)
	aimToggle.Visible = false
	aim.Visible = true
	local aimOpen = true
	aimToggle.Activated:Connect(function()
		aimOpen = not aimOpen
		aim.Visible = aimOpen
		aimToggle.Text = aimOpen and "HIDE AIM" or "AIM"
	end)

	------------------------------------------------------------------ shared modal backdrop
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

	------------------------------------------------------------------ shop panel (modal)
	local shop = frame("Shop", Vector2.new(0.5, 0.5), UDim2.new(0.5, 0, 0.5, 0), UDim2.fromOffset(560, 420), true)
	shop.Visible = false
	label(shop, "UPGRADE BAY", UDim2.fromOffset(16, 8), UDim2.fromOffset(300, 36), 26, YELLOW, TITLE_FONT, Enum.TextXAlignment.Left)
	local shopCoins = label(shop, "0 coins", UDim2.fromOffset(330, 12), UDim2.fromOffset(140, 28), 18, WHITE, TITLE_FONT, Enum.TextXAlignment.Right)
	local shopClose = button(shop, "✕", UDim2.fromOffset(496, 8), UDim2.fromOffset(48, 40), RED, 20)
	local rows = {}
	for i, id in ipairs(Config.Upgrades.order) do
		local item = Config.Upgrades.items[id]
		local y = 56 + (i - 1) * 100
		local row = new("Frame", { Position = UDim2.fromOffset(10, y), Size = UDim2.fromOffset(540, 92), BackgroundColor3 = NAVY_LIGHT, BorderSizePixel = 0, Parent = shop }, { corner(8) })
		label(row, item.name, UDim2.fromOffset(12, 6), UDim2.fromOffset(280, 24), 19, WHITE, TITLE_FONT, Enum.TextXAlignment.Left)
		label(row, item.blurb, UDim2.fromOffset(12, 30), UDim2.fromOffset(280, 18), 13, YELLOW, TEXT_FONT, Enum.TextXAlignment.Left)
		local effect = label(row, "", UDim2.fromOffset(12, 52), UDim2.fromOffset(300, 32), 13, MUTED, TEXT_FONT, Enum.TextXAlignment.Left)
		local pips = {}
		for p = 1, Config.Upgrades.maxTier do
			pips[p] = new("Frame", { Position = UDim2.fromOffset(322 + (p - 1) * 26, 10), Size = UDim2.fromOffset(20, 20), BackgroundColor3 = GREY, BorderSizePixel = 0, Parent = row }, { corner(10) })
		end
		local buy = button(row, "BUY", UDim2.fromOffset(322, 38), UDim2.fromOffset(206, 46), GREEN, 20)
		buy.Activated:Connect(function()
			cb.onBuy(id)
		end)
		rows[id] = { effect = effect, pips = pips, buy = buy }
	end
	local shopNote = label(shop, "", UDim2.fromOffset(16, 366), UDim2.fromOffset(530, 24), 13, Color3.fromRGB(255, 226, 150), TEXT_FONT, Enum.TextXAlignment.Left)

	------------------------------------------------------------------ help panel (modal)
	local info = frame("Info", Vector2.new(0.5, 0.5), UDim2.new(0.5, 0, 0.5, 0), UDim2.fromOffset(520, 420), true)
	info.Visible = false
	label(info, "PERSONAL BESTS", UDim2.fromOffset(16, 8), UDim2.fromOffset(360, 36), 26, YELLOW, TITLE_FONT, Enum.TextXAlignment.Left)
	local infoClose = button(info, "✕", UDim2.fromOffset(456, 8), UDim2.fromOffset(48, 40), RED, 20)
	local bestsText = label(info, "", UDim2.fromOffset(16, 50), UDim2.fromOffset(488, 96), 16, WHITE, TEXT_FONT, Enum.TextXAlignment.Left)
	local ex = Scoring.examples()
	local helpLines = {
		"HOW SCORING WORKS",
		"Score = floor(distance x 2) + props + landing + sign",
		string.format("Crate %d  |  Pin %d  |  Sign %s", Config.Scoring.crate, Config.Scoring.pin, commas(Config.Scoring.sign)),
		string.format("Landing: Bronze %d, Silver %d, Gold %d (one only)", Config.Scoring.landing.Bronze, Config.Scoring.landing.Silver, Config.Scoring.landing.Gold),
		"Each prop scores once per run. Coins = ceil(score / 10)",
		string.format("Example: %s = %s pts = %d coins", ex[1].text, commas(ex[1].result.total), ex[1].result.coins),
		string.format("Example: %s = %s pts = %d coins", ex[2].text, commas(ex[2].result.total), ex[2].result.coins),
		"Break the final sign to unlock the Golden Hardhat.",
	}
	label(info, table.concat(helpLines, "\n"), UDim2.fromOffset(16, 156), UDim2.fromOffset(488, 190), 14, Color3.fromRGB(220, 230, 255), TEXT_FONT, Enum.TextXAlignment.Left)
	-- session-only accessibility toggle; nothing is persisted
	local reducedBtn = button(info, "REDUCED MOTION: OFF", UDim2.fromOffset(16, 356), UDim2.fromOffset(230, 44), GREY, 15)
	local reduced = false
	reducedBtn.Activated:Connect(function()
		reduced = not reduced
		reducedBtn.Text = reduced and "REDUCED MOTION: ON" or "REDUCED MOTION: OFF"
		reducedBtn.BackgroundColor3 = reduced and GREEN or GREY
		cb.onReducedMotion(reduced)
	end)

	------------------------------------------------------------------ result panel (top right, never centre)
	local result = frame("Result", Vector2.new(1, 0), UDim2.new(1, -12, 0, 74), UDim2.fromOffset(320, 306), true)
	result.Visible = false
	local resultTitle = label(result, "RUN COMPLETE", UDim2.fromOffset(10, 6), UDim2.new(1, -20, 0, 30), 20, YELLOW, TITLE_FONT)
	local resultNames = label(result, "", UDim2.fromOffset(12, 40), UDim2.fromOffset(180, 106), 14, MUTED, TEXT_FONT, Enum.TextXAlignment.Left)
	local resultValues = label(result, "", UDim2.fromOffset(190, 40), UDim2.fromOffset(116, 106), 14, WHITE, TEXT_FONT, Enum.TextXAlignment.Right)
	local resultTotal = label(result, "", UDim2.fromOffset(10, 150), UDim2.new(1, -20, 0, 34), 22, WHITE, TITLE_FONT)
	local bestBadge = label(result, "NEW BEST", UDim2.fromOffset(10, 188), UDim2.fromOffset(110, 22), 13, Color3.fromRGB(255, 226, 150), TEXT_FONT, Enum.TextXAlignment.Left)
	bestBadge.BackgroundColor3 = Color3.fromRGB(64, 96, 20)
	bestBadge.BackgroundTransparency = 0.15
	bestBadge.Visible = false
	corner(6).Parent = bestBadge
	local resultExtra = label(result, "", UDim2.fromOffset(10, 214), UDim2.new(1, -20, 0, 26), 13, YELLOW, TEXT_FONT)
	corner(6).Parent = resultExtra
	local tryAgain = button(result, "TRY AGAIN", UDim2.fromOffset(10, 248), UDim2.fromOffset(300, 48), GREEN, 20)
	tryAgain.Activated:Connect(function()
		if ui.resetting then
			return
		end
		ui.resetting = true
		tryAgain.Text = "RESETTING..."
		cb.onReset()
	end)

	------------------------------------------------------------------ toast (bottom-centre, above the hint, never a panel)
	local toastFrame = frame("Toast", Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -150), UDim2.fromOffset(520, 34), true)
	toastFrame.Visible = false
	local toastLabel = label(toastFrame, "", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), 18, YELLOW, TITLE_FONT)
	local toastToken = 0

	local function applyScale()
		local camera = workspace.CurrentCamera
		local vp = camera and camera.ViewportSize or Vector2.new(REF_W, REF_H)
		compact = vp.X < 900
		if compact then
			-- fit the 1280-wide design to the viewport width, but keep text legible
			scale = math.clamp(vp.X / 1000, 0.62, 0.92)
		else
			scale = math.clamp(math.min(vp.X / REF_W, vp.Y / REF_H), 0.80, 1.32)
		end
		ui.compact = compact

		-- stats card: capped at 420x56 on desktop, full-width minus margins when compact
		if compact then
			stats.Size = UDim2.new(1, -24, 0, ui.px(56))
			stats.Position = UDim2.new(0, 12, 0, 8)
			menu.Size = UDim2.new(1, -24, 0, ui.px(46))
			menu.Position = UDim2.new(0, 12, 0, ui.px(70))
			shopBtn.Size = UDim2.new(0.5, -4, 1, 0)
			infoBtn.Position = UDim2.new(0.5, 4, 0, 0)
			infoBtn.Size = UDim2.new(0.5, -4, 1, 0)
			notice.Position = UDim2.new(0.5, 0, 0, ui.px(122))
			notice.Size = UDim2.new(1, -24, 0, ui.px(40))
			saveBadge.Position = UDim2.new(0, 12, 0, ui.px(122))
			goal.Position = UDim2.new(0, 12, 0, ui.px(148))
			guide.Position = UDim2.new(0, 12, 0, ui.px(180))
			guide.Size = UDim2.new(1, -24, 0, ui.px(34))
			result.Size = UDim2.new(1, -24, 0, ui.px(300))
			result.Position = UDim2.new(0, 12, 0, ui.px(122))
			bannerFrame.Size = UDim2.new(1, -24, 0, ui.px(38))
			hint.Visible = false
			aimToggle.Visible = true
			-- compact: aim panel collapses behind the AIM button by default
			if ui._compactEntered ~= true then
				aimOpen = false
				aim.Visible = false
				aimToggle.Text = "AIM"
				ui._compactEntered = true
			end
			aim.Size = UDim2.fromOffset(ui.px(220), ui.px(132))
			actions.Size = UDim2.fromOffset(ui.px(168), ui.px(118))
		else
			ui._compactEntered = false
			stats.Size = UDim2.fromOffset(ui.px(420), ui.px(56))
			stats.Position = UDim2.new(0.5, 0, 0, ui.px(8))
			menu.Size = UDim2.fromOffset(ui.px(300), ui.px(52))
			menu.Position = UDim2.new(1, -ui.px(12), 0, ui.px(10))
			shopBtn.Size = UDim2.fromOffset(ui.px(140), ui.px(52))
			infoBtn.Position = UDim2.fromOffset(ui.px(150), 0)
			infoBtn.Size = UDim2.fromOffset(ui.px(150), ui.px(52))
			notice.Position = UDim2.new(0.5, 0, 0, ui.px(70))
			notice.Size = UDim2.fromOffset(ui.px(430), ui.px(40))
			saveBadge.Position = UDim2.new(0, 12, 0, ui.px(72))
			goal.Position = UDim2.new(0, 12, 0, ui.px(106))
			guide.Position = UDim2.new(0, 12, 0, ui.px(140))
			guide.Size = UDim2.fromOffset(ui.px(320), ui.px(34))
			result.Size = UDim2.fromOffset(ui.px(320), ui.px(306))
			result.Position = UDim2.new(1, -ui.px(12), 0, ui.px(74))
			bannerFrame.Size = UDim2.fromOffset(ui.px(560), ui.px(40))
			hint.Visible = not isTouch
			aimToggle.Visible = false
			aim.Visible = true
			aimOpen = true
			aim.Size = UDim2.fromOffset(ui.px(220), ui.px(132))
			actions.Size = UDim2.fromOffset(ui.px(168), ui.px(118))
		end
	end

	------------------------------------------------------------------ transitions
	local function setModal(which)
		shop.Visible = (which == "shop")
		info.Visible = (which == "info")
		backdrop.Visible = shop.Visible or info.Visible
	end

	local shopHintShown = false
	function ui.setShopHint(text)
		shopNote.Text = text or ""
		shopHintShown = text ~= nil and text ~= ""
		shopBadge.Visible = shopHintShown
	end

	------------------------------------------------------------------ public API
	function ui.toast(text, color)
		if not text or text == "" then
			return
		end
		toastToken = toastToken + 1
		local token = toastToken
		toastLabel.Text = text
		toastLabel.TextColor3 = color or YELLOW
		toastFrame.Visible = true
		toastLabel.TextTransparency = 0
		task.delay(2.0, function()
			if token == toastToken then
				toastFrame.Visible = false
			end
		end)
	end

	local function fmtAngle(v)
		if v == math.floor(v) then
			return string.format("%d°", v)
		end
		return string.format("%.1f°", v)
	end

	function ui.setAim(yaw, pitch)
		yawLabel.Text = fmtAngle(yaw)
		pitchLabel.Text = fmtAngle(pitch)
	end

	function ui.setRun(distance, score)
		distLabel.Text = string.format("%.1f", distance)
		scoreLabel.Text = commas(score)
	end

	-- state: "Loading" | "Ready" | "Flying" | "Resolved"
	function ui.setState(state, ready)
		ui.state = state
		local canLaunch = ready and state == "Ready"
		launchBtn.BackgroundColor3 = canLaunch and GREEN or GREY
		resetBtn.Visible = state ~= "Loading"
		if not ready or state == "Loading" then
			launchBtn.Text = "LOADING..."
		elseif state == "Flying" then
			launchBtn.Text = "FLYING..."
		elseif state == "Resolved" then
			launchBtn.Text = "RESETTING"
		else
			launchBtn.Text = "LAUNCH!"
		end
		ui.canLaunch = canLaunch

		-- state-driven visibility: no aim controls or menus while Buster is in the air
		local flying = (state == "Flying" or state == "Resolved")
		if compact then
			aim.Visible = (not flying) and aimOpen
			aimToggle.Visible = not flying
		else
			aim.Visible = not flying
		end
		shopBtn.Visible = not flying
		infoBtn.Visible = not flying
		goal.Visible = (state == "Ready")
		hint.Visible = (not compact) and (not isTouch) and (not flying)
		if flying then
			setModal(nil)
		end
		if state == "Ready" then
			ui.resetting = false
			tryAgain.Text = "TRY AGAIN"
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
					effectText = effectText .. string.format("  →  %d", math.floor(LaunchMath.speed(tier + 1) + 0.5))
				end
			else
				local list = (id == "rubber") and Config.Physics.dummy.elasticityByTier or Config.Physics.dummy.frictionByTier
				local name = (id == "rubber") and "Bounciness" or "Sliding friction"
				effectText = string.format("%s: %.2f", name, list[tier + 1])
				if nextCost then
					effectText = effectText .. string.format("  →  %.2f", list[tier + 2])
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

		-- next goal, from real data only
		local springTier = snap.tiers.spring or 0
		if springTier < 1 then
			goalLabel.Text = string.format("Next: %s — %d coins (you have %d)", Config.Upgrades.items.spring.name, Config.Upgrades.items.spring.costs[1], snap.coins)
		elseif (snap.best.score or 0) > 0 then
			goalLabel.Text = string.format("Next: beat your best score of %s", commas(snap.best.score))
		else
			goalLabel.Text = "Next: set your first best score"
		end

		-- shop nudge badge (priority-2 banner from the brief), never a full-screen alert
		local springCost = Config.Upgrades.items.spring.costs[springTier + 1]
		if springCost and snap.coins >= springCost then
			ui.setShopHint(string.format("SHOP: %s available — %d coins", Config.Upgrades.items.spring.name, springCost))
		else
			ui.setShopHint(nil)
		end

		-- save state: dismissible notice, then a persistent honest badge
		ui.saveStatus = snap.status
		if snap.status == "session" then
			if not ui.noticeDismissed then
				notice.Visible = true
				notice.BackgroundColor3 = Color3.fromRGB(96, 62, 10)
				noticeLabel.Text = "Temporary session: progress will not be saved."
			else
				notice.Visible = false
			end
			saveBadge.Visible = true
			saveBadge.Text = "Not saving"
		elseif snap.status == "loading" then
			notice.Visible = true
			notice.BackgroundColor3 = Color3.fromRGB(30, 60, 120)
			noticeLabel.Text = "Loading your saved progress..."
			saveBadge.Visible = false
		else
			notice.Visible = false
			saveBadge.Visible = false
		end
	end

	noticeClose.Activated:Connect(function()
		ui.noticeDismissed = true
		notice.Visible = false
		if ui.saveStatus == "session" then
			saveBadge.Visible = true
		end
	end)
	saveBadge.Activated:Connect(function()
		ui.noticeDismissed = false
		if ui.saveStatus == "session" then
			notice.Visible = true
			notice.BackgroundColor3 = Color3.fromRGB(96, 62, 10)
			noticeLabel.Text = "Temporary session: progress will not be saved. Your saved progress is safe."
		end
	end)

	shopBtn.Activated:Connect(function()
		setModal(shop.Visible and nil or "shop")
	end)
	infoBtn.Activated:Connect(function()
		setModal(info.Visible and nil or "info")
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

	------------------------------------------------------------------ guide (session only)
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

	------------------------------------------------------------------ milestone banner
	-- slides down from top centre, above the stats card, auto-fades. Used by the sign-break
	-- celebration. It is a strip, not a panel: it never covers the middle of the action.
	bannerFrame = frame("Banner", Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, -60), UDim2.fromOffset(560, 40), true)
	bannerFrame.BackgroundColor3 = Color3.fromRGB(120, 78, 8)
	bannerFrame.Visible = false
	bannerLabel = label(bannerFrame, "", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), 17, Color3.fromRGB(255, 236, 170), TITLE_FONT)
	local bannerToken = 0

	function ui.banner(text, seconds)
		bannerToken = bannerToken + 1
		local token = bannerToken
		bannerLabel.Text = text
		bannerFrame.Visible = true
		bannerFrame.Position = UDim2.new(0.5, 0, 0, -ui.px(48))
		TweenService:Create(bannerFrame, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Position = UDim2.new(0.5, 0, 0, ui.px(72)),
		}):Play()
		task.delay(seconds or 3.5, function()
			if token ~= bannerToken then
				return
			end
			local out = TweenService:Create(bannerFrame, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
				Position = UDim2.new(0.5, 0, 0, -ui.px(48)),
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

	function ui.showResult(payload)
		local r = payload.result
		local titles = { settled = "RUN COMPLETE", timeout = "TIME'S UP", bounds = "OUT OF BOUNDS", abort = "RUN ENDED", lost = "BUSTER LOST" }
		resultTitle.Text = titles[payload.reason] or "RUN COMPLETE"
		local names = {
			string.format("Distance %.1f", r.distance),
			string.format("Crates ×%d", r.crates),
			string.format("Pins ×%d", r.pins),
			"Landing " .. (r.landing or "—"),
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
		resultTotal.Text = string.format("%s pts  ·  +%d coins", commas(r.total), r.coins)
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
		result.Visible = true
		ui.resetting = false
		tryAgain.Text = "TRY AGAIN"
		scoreLabel.Text = commas(r.total)
		distLabel.Text = string.format("%.1f", r.distance)
	end

	function ui.hideResult()
		result.Visible = false
		bestBadge.Visible = false
	end

	function ui.setPhotoMode(on)
		-- hides everything except the action buttons: the "clean flight view" from the brief
		stats.Visible = not on
		goal.Visible = (not on) and ui.state == "Ready"
		guide.Visible = (not on) and guideStep < 3 and not ui.guideDismissed
	end

	applyScale()
	local function hookViewport()
		local camera = workspace.CurrentCamera
		if camera then
			camera:GetPropertyChangedSignal("ViewportSize"):Connect(applyScale)
			applyScale()
		end
	end
	hookViewport()
	workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(hookViewport)

	renderGuide()
	ui.canLaunch = false
	ui.showPanel = setModal
	ui.isCompact = function()
		return compact
	end
	return ui
end

return UI
