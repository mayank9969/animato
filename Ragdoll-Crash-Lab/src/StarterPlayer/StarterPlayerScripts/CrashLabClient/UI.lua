--!nocheck
-- UI.lua (ModuleScript, client) - the whole HUD, built from code (no image assets).
-- Large touch-friendly buttons, UIScale per panel (re-fits on resize), no overlap with the mobile jump button.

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
local NAVY = Color3.fromRGB(14, 36, 92)
local BLUE = Color3.fromRGB(0, 110, 255)
local YELLOW = Color3.fromRGB(255, 205, 0)
local GREEN = Color3.fromRGB(40, 190, 90)
local ORANGE = Color3.fromRGB(255, 130, 20)
local RED = Color3.fromRGB(220, 60, 50)
local GREY = Color3.fromRGB(95, 100, 112)
local WHITE = Color3.new(1, 1, 1)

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
	return new("UIStroke", { Color = color, Thickness = thickness or 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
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
	local isTouch = UserInputService.TouchEnabled
	local gui = new("ScreenGui", {
		Name = "CrashLabUI",
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = 10,
		Parent = player:WaitForChild("PlayerGui"),
	})

	local ui = { gui = gui, hold = { yaw = 0, pitch = 0 }, holdSince = { yaw = 0, pitch = 0 }, isTouch = isTouch }
	local scales = {}

	local function frame(name, anchor, position, size, solid)
		local f = new("Frame", {
			Name = name,
			AnchorPoint = anchor,
			Position = position,
			Size = size,
			BackgroundColor3 = NAVY,
			BackgroundTransparency = solid and 0.04 or 1,
			BorderSizePixel = 0,
			Parent = gui,
		})
		if solid then
			corner(14).Parent = f
			border(YELLOW, 3).Parent = f
		end
		local sc = new("UIScale", { Parent = f })
		scales[#scales + 1] = sc
		return f
	end

	local function label(parent, text, position, size, textSize, color, font, xAlign)
		return new("TextLabel", {
			BackgroundTransparency = 1,
			Position = position,
			Size = size,
			Text = text,
			TextSize = textSize,
			TextColor3 = color or WHITE,
			Font = font or TEXT_FONT,
			TextXAlignment = xAlign or Enum.TextXAlignment.Center,
			TextWrapped = true,
			Parent = parent,
		})
	end

	local function button(parent, text, position, size, color, textSize)
		return new("TextButton", {
			Text = text,
			Position = position,
			Size = size,
			BackgroundColor3 = color,
			TextColor3 = WHITE,
			Font = TITLE_FONT,
			TextSize = textSize or 30,
			AutoButtonColor = true,
			BorderSizePixel = 0,
			Parent = parent,
		}, { corner(12), border(Color3.fromRGB(0, 0, 0), 3) })
	end

	local function updateScales()
		local camera = workspace.CurrentCamera
		local vp = camera and camera.ViewportSize or Vector2.new(1280, 720)
		local s = math.clamp(math.min(vp.Y / 650, vp.X / 1000), 0.62, 1.3)
		for _, sc in ipairs(scales) do
			sc.Scale = s
		end
	end

	---------------------------------------------------------------- top bar
	local top = frame("TopBar", Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 6), UDim2.fromOffset(480, 66), true)
	local function cell(index, title, initial)
		local f = new("Frame", { BackgroundTransparency = 1, Position = UDim2.new((index - 1) / 3, 0, 0, 0), Size = UDim2.new(1 / 3, 0, 1, 0), Parent = top })
		label(f, title, UDim2.fromOffset(0, 4), UDim2.new(1, 0, 0, 20), 15, YELLOW)
		return label(f, initial, UDim2.fromOffset(0, 24), UDim2.new(1, 0, 0, 38), 30, WHITE, TITLE_FONT)
	end
	local coinsLabel = cell(1, "COINS", "0")
	local scoreLabel = cell(2, "RUN SCORE", "0")
	local distLabel = cell(3, "DISTANCE", "0.0")

	---------------------------------------------------------------- save banner
	local banner = frame("SaveBanner", Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 80), UDim2.fromOffset(640, 52), true)
	banner.BackgroundColor3 = Color3.fromRGB(150, 30, 30)
	banner.Visible = false
	local bannerText = label(banner, "", UDim2.fromOffset(8, 2), UDim2.new(1, -16, 1, -4), 17, WHITE)

	---------------------------------------------------------------- aim panel
	local aim = frame("AimPanel", Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -8), UDim2.fromOffset(340, 156), true)
	local yawLabel, pitchLabel
	local function holdButton(text, position, axis, dir)
		local b = button(aim, text, position, UDim2.fromOffset(72, 64), BLUE, 34)
		b.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				ui.hold[axis] = dir
				ui.holdSince[axis] = os.clock()
				cb.onNudge(axis, dir * Config.Aim.quantum)
			end
		end)
		return b
	end
	label(aim, "YAW", UDim2.fromOffset(6, 14), UDim2.fromOffset(64, 56), 18, YELLOW)
	holdButton("◀", UDim2.fromOffset(72, 10), "yaw", -1)
	yawLabel = label(aim, "0°", UDim2.fromOffset(148, 10), UDim2.fromOffset(112, 64), 30, WHITE, TITLE_FONT)
	holdButton("▶", UDim2.fromOffset(262, 10), "yaw", 1)
	label(aim, "PITCH", UDim2.fromOffset(6, 88), UDim2.fromOffset(64, 56), 18, YELLOW)
	holdButton("▼", UDim2.fromOffset(72, 82), "pitch", -1)
	pitchLabel = label(aim, "25°", UDim2.fromOffset(148, 82), UDim2.fromOffset(112, 64), 30, WHITE, TITLE_FONT)
	holdButton("▲", UDim2.fromOffset(262, 82), "pitch", 1)

	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			ui.hold.yaw = 0
			ui.hold.pitch = 0
		end
	end)

	---------------------------------------------------------------- launch / reset
	local actions = frame("Actions", Vector2.new(1, 0.5), UDim2.new(1, -10, 0.42, 0), UDim2.fromOffset(210, 214), false)
	local launchBtn = button(actions, "LAUNCH!", UDim2.fromOffset(0, 0), UDim2.fromOffset(210, 124), GREEN, 38)
	local resetBtn = button(actions, isTouch and "RESET" or "RESET (R)", UDim2.fromOffset(0, 136), UDim2.fromOffset(210, 78), ORANGE, 28)
	launchBtn.Activated:Connect(function()
		cb.onLaunch()
	end)
	resetBtn.Activated:Connect(function()
		cb.onReset()
	end)

	if not isTouch then
		local hint = frame("Hint", Vector2.new(0, 1), UDim2.new(0, 8, 1, -8), UDim2.fromOffset(300, 56), true)
		label(hint, "Q/E yaw   Z/X pitch\nF launch   R reset", UDim2.fromOffset(6, 2), UDim2.new(1, -12, 1, -4), 16, WHITE)
	end

	---------------------------------------------------------------- menu buttons
	local menu = frame("Menu", Vector2.new(1, 0), UDim2.new(1, -8, 0, 6), UDim2.fromOffset(330, 64), false)
	local shopBtn = button(menu, "UPGRADES", UDim2.fromOffset(0, 0), UDim2.fromOffset(160, 62), BLUE, 24)
	local infoBtn = button(menu, "BESTS / HELP", UDim2.fromOffset(170, 0), UDim2.fromOffset(160, 62), GREY, 22)

	---------------------------------------------------------------- shop panel
	local shop = frame("Shop", Vector2.new(0.5, 0.5), UDim2.new(0.5, 0, 0.5, 0), UDim2.fromOffset(560, 430), true)
	shop.Visible = false
	label(shop, "UPGRADE BAY", UDim2.fromOffset(16, 8), UDim2.fromOffset(300, 46), 34, YELLOW, TITLE_FONT, Enum.TextXAlignment.Left)
	local shopCoins = label(shop, "0 coins", UDim2.fromOffset(300, 8), UDim2.fromOffset(170, 46), 26, WHITE, TITLE_FONT, Enum.TextXAlignment.Right)
	local shopClose = button(shop, "X", UDim2.fromOffset(484, 8), UDim2.fromOffset(60, 48), RED, 28)
	local rows = {}
	for i, id in ipairs(Config.Upgrades.order) do
		local item = Config.Upgrades.items[id]
		local y = 64 + (i - 1) * 118
		local row = new("Frame", { Position = UDim2.fromOffset(10, y), Size = UDim2.fromOffset(540, 108), BackgroundColor3 = Color3.fromRGB(26, 60, 140), BorderSizePixel = 0, Parent = shop }, { corner(10) })
		label(row, item.name, UDim2.fromOffset(12, 4), UDim2.fromOffset(300, 30), 24, WHITE, TITLE_FONT, Enum.TextXAlignment.Left)
		label(row, item.blurb, UDim2.fromOffset(12, 34), UDim2.fromOffset(300, 22), 15, YELLOW, TEXT_FONT, Enum.TextXAlignment.Left)
		local effect = label(row, "", UDim2.fromOffset(12, 58), UDim2.fromOffset(330, 40), 15, WHITE, TEXT_FONT, Enum.TextXAlignment.Left)
		local pips = {}
		for p = 1, Config.Upgrades.maxTier do
			pips[p] = new("Frame", { Position = UDim2.fromOffset(352 + (p - 1) * 30, 8), Size = UDim2.fromOffset(24, 24), BackgroundColor3 = GREY, BorderSizePixel = 0, Parent = row }, { corner(12) })
		end
		local buy = button(row, "BUY", UDim2.fromOffset(352, 38), UDim2.fromOffset(176, 60), GREEN, 26)
		buy.Activated:Connect(function()
			cb.onBuy(id)
		end)
		rows[id] = { effect = effect, pips = pips, buy = buy }
	end

	---------------------------------------------------------------- bests / help panel
	local info = frame("Info", Vector2.new(0.5, 0.5), UDim2.new(0.5, 0, 0.5, 0), UDim2.fromOffset(520, 430), true)
	info.Visible = false
	label(info, "PERSONAL BESTS", UDim2.fromOffset(16, 8), UDim2.fromOffset(400, 46), 34, YELLOW, TITLE_FONT, Enum.TextXAlignment.Left)
	local infoClose = button(info, "X", UDim2.fromOffset(444, 8), UDim2.fromOffset(60, 48), RED, 28)
	local bestsText = label(info, "", UDim2.fromOffset(16, 58), UDim2.fromOffset(488, 110), 22, WHITE, TEXT_FONT, Enum.TextXAlignment.Left)
	local ex = Scoring.examples()
	local helpLines = {
		"HOW SCORING WORKS",
		"Score = floor(distance x 2) + props + landing + sign",
		string.format("Crate %d  |  Pin %d  |  Sign %s", Config.Scoring.crate, Config.Scoring.pin, commas(Config.Scoring.sign)),
		string.format("Landing: Bronze %d, Silver %d, Gold %d (one only)", Config.Scoring.landing.Bronze, Config.Scoring.landing.Silver, Config.Scoring.landing.Gold),
		"Each prop scores once per run. Coins = ceil(score / 10)",
		string.format("Example: %s = %s pts = %d coins", ex[1].text, commas(ex[1].result.total), ex[1].result.coins),
		string.format("Example: %s = %s pts = %d coins", ex[2].text, commas(ex[2].result.total), ex[2].result.coins),
	}
	label(info, table.concat(helpLines, "\n"), UDim2.fromOffset(16, 176), UDim2.fromOffset(488, 240), 17, Color3.fromRGB(220, 230, 255), TEXT_FONT, Enum.TextXAlignment.Left)

	local function showPanel(which)
		shop.Visible = (which == "shop") and not shop.Visible
		info.Visible = (which == "info") and not info.Visible
	end
	shopBtn.Activated:Connect(function()
		info.Visible = false
		shop.Visible = not shop.Visible
	end)
	infoBtn.Activated:Connect(function()
		shop.Visible = false
		info.Visible = not info.Visible
	end)
	shopClose.Activated:Connect(function()
		shop.Visible = false
	end)
	infoClose.Activated:Connect(function()
		info.Visible = false
	end)

	---------------------------------------------------------------- result panel
	local result = frame("Result", Vector2.new(0, 0.5), UDim2.new(0, 8, 0.5, -10), UDim2.fromOffset(320, 372), true)
	result.Visible = false
	local resultTitle = label(result, "RUN COMPLETE", UDim2.fromOffset(8, 6), UDim2.new(1, -16, 0, 40), 30, YELLOW, TITLE_FONT)
	local resultNames = label(result, "", UDim2.fromOffset(14, 50), UDim2.fromOffset(200, 126), 18, WHITE, TEXT_FONT, Enum.TextXAlignment.Left)
	local resultValues = label(result, "", UDim2.fromOffset(200, 50), UDim2.fromOffset(106, 126), 18, WHITE, TEXT_FONT, Enum.TextXAlignment.Right)
	local resultTotal = label(result, "", UDim2.fromOffset(8, 178), UDim2.new(1, -16, 0, 44), 32, WHITE, TITLE_FONT)
	local resultExtra = label(result, "", UDim2.fromOffset(10, 224), UDim2.new(1, -20, 0, 52), 16, Color3.fromRGB(255, 235, 140), TEXT_FONT)
	local tryAgain = button(result, "TRY AGAIN", UDim2.fromOffset(16, 284), UDim2.fromOffset(288, 70), GREEN, 30)
	tryAgain.Activated:Connect(function()
		cb.onReset()
	end)

	---------------------------------------------------------------- toast
	local toastFrame = frame("Toast", Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0.2, 0), UDim2.fromOffset(760, 70), false)
	local toastLabel = label(toastFrame, "", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), 44, YELLOW, TITLE_FONT)
	toastLabel.TextStrokeTransparency = 0
	toastLabel.TextTransparency = 1
	toastLabel.TextStrokeTransparency = 1
	local toastToken = 0

	---------------------------------------------------------------- public API
	function ui.toast(text, color)
		toastToken = toastToken + 1
		local token = toastToken
		toastLabel.Text = text
		toastLabel.TextColor3 = color or YELLOW
		toastLabel.TextTransparency = 0
		toastLabel.TextStrokeTransparency = 0
		toastLabel.Rotation = (math.random() - 0.5) * 6
		task.delay(1.6, function()
			if token == toastToken then
				TweenService:Create(toastLabel, TweenInfo.new(0.5), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
			end
		end)
	end

	function ui.setAim(yaw, pitch)
		local function fmt(v)
			if v == math.floor(v) then
				return string.format("%d°", v)
			end
			return string.format("%.1f°", v)
		end
		yawLabel.Text = fmt(yaw)
		pitchLabel.Text = fmt(pitch)
	end

	function ui.setRun(distance, score)
		distLabel.Text = string.format("%.1f", distance)
		scoreLabel.Text = commas(score)
	end

	function ui.setState(state, ready)
		local canLaunch = ready and state == "Ready"
		launchBtn.BackgroundColor3 = canLaunch and GREEN or GREY
		if not ready then
			launchBtn.Text = "LOADING..."
		elseif state == "Flying" then
			launchBtn.Text = "FLYING..."
		elseif state == "Resolved" then
			launchBtn.Text = "RESETTING"
		else
			launchBtn.Text = "LAUNCH!"
		end
		ui.canLaunch = canLaunch
		if state == "Ready" then
			result.Visible = false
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
			snap.hat and "UNLOCKED" or "break the sign to unlock"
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
				local can = snap.coins >= nextCost
				row.buy.Text = "BUY  " .. nextCost
				row.buy.BackgroundColor3 = can and GREEN or GREY
			else
				row.buy.Text = "MAXED"
				row.buy.BackgroundColor3 = GREY
			end
		end
		if snap.status == "session" then
			banner.Visible = true
			bannerText.Text = "TEMPORARY SESSION: your saved data could not be loaded. Progress this session will NOT be saved (and your saved progress is safe)."
		elseif snap.status == "loading" then
			banner.Visible = true
			bannerText.Text = "Loading your saved progress..."
			banner.BackgroundColor3 = Color3.fromRGB(40, 80, 160)
		else
			banner.Visible = false
		end
		if snap.status == "session" then
			banner.BackgroundColor3 = Color3.fromRGB(150, 30, 30)
		end
	end

	function ui.showResult(payload)
		local r = payload.result
		local titles = { settled = "RUN COMPLETE", timeout = "TIME'S UP", bounds = "OUT OF BOUNDS", abort = "RUN ENDED", lost = "BUSTER LOST" }
		resultTitle.Text = titles[payload.reason] or "RUN COMPLETE"
		local names = {
			string.format("Distance %.1f studs", r.distance),
			string.format("Crates x%d", r.crates),
			string.format("Pins x%d", r.pins),
			"Landing: " .. (r.landing or "none"),
			r.signBroken and "SIGN BROKEN!" or "Sign: intact",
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
		resultTotal.Text = string.format("%s pts  =  +%d coins", commas(r.total), r.coins)
		local extras = {}
		if payload.newBest.distance then
			extras[#extras + 1] = "NEW BEST DISTANCE!"
		end
		if payload.newBest.score then
			extras[#extras + 1] = "NEW BEST SCORE!"
		end
		if payload.hatUnlocked then
			extras[#extras + 1] = "GOLDEN HARDHAT UNLOCKED!"
		end
		if #extras == 0 then
			extras[1] = payload.phrase or ""
		end
		resultExtra.Text = table.concat(extras, "  ")
		result.Visible = true
		scoreLabel.Text = commas(r.total)
		distLabel.Text = string.format("%.1f", r.distance)
	end

	function ui.hideResult()
		result.Visible = false
	end

	updateScales()
	local camera = workspace.CurrentCamera
	if camera then
		camera:GetPropertyChangedSignal("ViewportSize"):Connect(updateScales)
	end
	workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
		local c = workspace.CurrentCamera
		if c then
			c:GetPropertyChangedSignal("ViewportSize"):Connect(updateScales)
			updateScales()
		end
	end)

	ui.canLaunch = false
	ui.showPanel = showPanel
	return ui
end

return UI
