--!nonstrict
--[[
	RAGDOLL CRASH LAB — client controller
	Explorer:  StarterPlayer > StarterPlayerScripts > CrashLabClient (LocalScript)

	Owns: aim input (mouse/touch/keyboard), the trajectory preview, the follow camera,
	the HUD, the upgrade shop, personal bests and the run summary.
	It never computes a score: the server sends the single breakdown the HUD renders.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.CrashLabShared.Config)
local Tuning = require(ReplicatedStorage.CrashLabShared.Tuning)
local Preview = require(ReplicatedStorage.CrashLabShared.Preview)

local UiKit = require(script.UiKit)
local CameraRig = require(script.CameraRig)

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local remotes = ReplicatedStorage:WaitForChild("CrashLabRemotes")
local SetAim = remotes:WaitForChild("SetAim")
local RequestLaunch = remotes:WaitForChild("RequestLaunch")
local RequestReset = remotes:WaitForChild("RequestReset")
local RequestBuy = remotes:WaitForChild("RequestBuy")
local RequestState = remotes:WaitForChild("RequestState")
local RunEvent = remotes:WaitForChild("RunEvent")
local StateEvent = remotes:WaitForChild("StateEvent")
local NoticeEvent = remotes:WaitForChild("Notice")

---------------------------------------------------------------------------
-- state
---------------------------------------------------------------------------
local state = {
	coins = 0,
	upgrades = { spring = 0, rubber = 0, bearing = 0 },
	best = { distance = 0, props = 0, score = 0 },
	goldenHardhat = false,
	temporary = false,
	loaded = false,
	laneIndex = nil,
	status = "ready",
	launchSpeed = Config.Launcher.BaseSpeed,
}

local aim = { yaw = Config.Launcher.DefaultYaw, pitch = Config.Launcher.DefaultPitch }
-- The visible Buster in the cradle is the server's replicated dummy; the client only
-- draws the trajectory. That way the operator can never see two Busters.
local laneOrigin: CFrame? = nil
local marker: BasePart? = nil
-- "default" = operator at the controls with the normal Roblox camera and the
-- trajectory preview; "flight" = follow Buster; "result" = hold the impact view;
-- "menu" = free walk around the yard (aim buttons hidden).
local mode = "default"
local lastAimSent = 0
local pendingAimSend = false
local heldKeys = {} -- button.name -> {yaw, pitch}

local cameraRig = CameraRig.new()
cameraRig:Start()

---------------------------------------------------------------------------
-- lane lookup
---------------------------------------------------------------------------
local function findLane(laneIndex: number)
	local yard = workspace:FindFirstChild("CrashLabYard")
	if not yard then
		return nil, nil
	end
	local lane = yard:FindFirstChild("Lane_" .. laneIndex)
	if not lane then
		return nil, nil
	end
	local origin = lane:FindFirstChild("LaneOrigin")
	return lane, origin
end

local function ensureLane()
	local laneIndex = state.laneIndex or (player:GetAttribute("CrashLabLane") :: number?)
	if not laneIndex then
		return false
	end
	local lane, origin = findLane(laneIndex)
	if not lane or not origin then
		return false
	end
	laneOrigin = origin.CFrame
	marker = lane:FindFirstChild("BusterMarker") :: BasePart?
	cameraRig:AttachLane(laneIndex, origin.CFrame, marker)
	return true
end

---------------------------------------------------------------------------
-- camera
---------------------------------------------------------------------------
---------------------------------------------------------------------------
-- trajectory preview
---------------------------------------------------------------------------
local previewFolder = Instance.new("Folder")
previewFolder.Name = "CrashLabTrajectory"
previewFolder.Parent = workspace

local previewDots = {}
local lastPreviewClock = 0
local landingRing = Preview.LandingRing()
landingRing.Parent = previewFolder

local function refreshPreview()
	if not laneOrigin then
		return
	end
	local now = os.clock()
	if now - lastPreviewClock < 0.05 then
		return
	end
	if mode == "flight" or mode == "result" then
		for _, dot in ipairs(previewDots) do
			dot.Visible = false
		end
		landingRing.Visible = false
		return
	end
	lastPreviewClock = now

	local result = Preview.Compute(aim.yaw, aim.pitch, state.upgrades.spring)
	local origin = laneOrigin
	local step = Preview.DotSpacing()
	local points = result.points
	local index = 1
	local dotIndex = 1
	local lastPosition = points[1]
	local distanceAccumulated = 0
	local visible = mode == "default" or mode == "menu"

	while dotIndex <= Preview.DotCount() and index <= #points do
		local point = points[index]
		distanceAccumulated += (point - lastPosition).Magnitude
		lastPosition = point
		if distanceAccumulated >= step then
			distanceAccumulated = 0
			local dot = previewDots[dotIndex]
			if not dot then
				dot = Preview.Visual(true)
				dot.Parent = previewFolder
				previewDots[dotIndex] = dot
			end
			dot.CFrame = origin:PointToWorldSpace(point)
			dot.Transparency = if dotIndex > 30 then 0.55 else 0.2
			dot.Visible = visible
			dotIndex += 1
		end
		index += 1
	end
	for i = dotIndex, #previewDots do
		previewDots[i].Visible = false
	end
	-- Landing ring on the predicted first-contact point.
	local landing = origin:PointToWorldSpace(result.landing)
	landingRing.CFrame = CFrame.new(Vector3.new(landing.X, 1.2, landing.Z)) * CFrame.Angles(0, 0, math.rad(90))
	landingRing.Visible = visible
end

---------------------------------------------------------------------------
-- UI
---------------------------------------------------------------------------
local gui = Instance.new("ScreenGui")
gui.Name = "CrashLabHud"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = playerGui

local hudScales = {}
local function makeScalable(frame: GuiObject)
	local scale = Instance.new("UIScale")
	scale.Parent = frame
	table.insert(hudScales, scale)
	return scale
end

local function gradientBackground(frame: Frame)
	local gradient = Instance.new("UIGradient")
	gradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, UiKit.color("Blue")),
		ColorSequenceKeypoint.new(1, UiKit.color("BlueDark")),
	})
	gradient.Rotation = 90
	gradient.Parent = frame
end

-- HUD top bar: coins, live run, personal bests.
local topBar = Instance.new("Frame")
topBar.Name = "TopBar"
topBar.BackgroundColor3 = UiKit.color("BlueDark")
topBar.BackgroundTransparency = 0.15
topBar.BorderSizePixel = 0
topBar.Position = UDim2.fromOffset(12, 12)
topBar.Size = UDim2.new(1, -24, 0, 74)
topBar.Parent = gui
UiKit.corner(topBar, 16)
UiKit.stroke(topBar, "Yellow", 3)
makeScalable(topBar)

local coinLabel = UiKit.label(topBar, {
	name = "Coins",
	text = "COINS 0",
	color = "Yellow",
	position = UDim2.fromOffset(18, 8),
	sizePx = { 240, 34 },
	size = 28,
	align = Enum.TextXAlignment.Left,
})
coinLabel.TextScaled = false

local laneLabel = UiKit.label(topBar, {
	name = "Lane",
	text = "LANE 1",
	color = "White",
	position = UDim2.fromOffset(18, 42),
	sizePx = { 240, 24 },
	size = 18,
	align = Enum.TextXAlignment.Left,
})

local liveLabel = UiKit.label(topBar, {
	name = "Live",
	text = "READY",
	color = "White",
	position = UDim2.fromScale(0.5, 0.5),
	anchorPoint = { 0.5, 0.5 },
	anchorSize = { 0.5, 1 },
	size = 24,
})

local bestLabel = UiKit.label(topBar, {
	name = "Bests",
	text = "BEST: 0 STUDS / 0 PROPS / 0 PTS",
	color = "BlueLight",
	position = UDim2.new(1, -18, 0, 8),
	anchorPoint = { 1, 0 },
	sizePx = { 520, 26 },
	size = 20,
	align = Enum.TextXAlignment.Right,
})

local saveLabel = UiKit.label(topBar, {
	name = "Save",
	text = "",
	color = "Orange",
	position = UDim2.new(1, -18, 0, 38),
	anchorPoint = { 1, 0 },
	sizePx = { 520, 22 },
	size = 18,
	align = Enum.TextXAlignment.Right,
})

-- Notice toast (centre-top, fades).
local toast = UiKit.label(gui, {
	name = "Toast",
	text = "",
	bg = "Yellow",
	color = "Black",
	position = UDim2.fromScale(0.5, 0.21),
	anchorPoint = { 0.5, 0.5 },
	sizePx = { 760, 62 },
	size = 26,
	rounding = 14,
})
toast.Visible = false
toast.ZIndex = 60
toast.Rotation = -1.5

-- Impact popup (score feedback near the centre).
local popup = UiKit.label(gui, {
	name = "Popup",
	text = "",
	color = "Yellow",
	position = UDim2.fromScale(0.5, 0.34),
	anchorPoint = { 0.5, 0.5 },
	sizePx = { 620, 64 },
	size = 40,
})
popup.Visible = false
popup.ZIndex = 61

-- Bottom-left aim panel: compact 2×2 grid of large touch buttons (held or tapped).
local controls = Instance.new("Frame")
controls.Name = "AimPanel"
controls.BackgroundColor3 = UiKit.color("BlueDark")
controls.BackgroundTransparency = 0.25
controls.BorderSizePixel = 0
controls.Position = UDim2.new(0, 14, 1, -14)
controls.AnchorPoint = Vector2.new(0, 1)
controls.Size = UDim2.fromOffset(184, 268)
controls.Parent = gui
UiKit.corner(controls, 18)
UiKit.stroke(controls, "Yellow", 3)
makeScalable(controls)

local aimTitle = UiKit.label(controls, {
	name = "AimTitle",
	text = "AIM",
	color = "Yellow",
	position = UDim2.fromOffset(8, 6),
	sizePx = { 168, 22 },
	size = 18,
	align = Enum.TextXAlignment.Center,
})
aimTitle.TextScaled = false
local yawReadout = UiKit.label(controls, {
	name = "YawReadout",
	text = "YAW 0°\nPITCH 22°",
	color = "White",
	position = UDim2.fromOffset(8, 28),
	sizePx = { 168, 44 },
	size = 17,
	align = Enum.TextXAlignment.Center,
})

local aimBtnPitchUp = UiKit.button(controls, {
	name = "PitchUp",
	text = "PITCH\n▲",
	color = "Blue",
	sizePx = { 86, 86 },
	position = UDim2.fromOffset(4, 78),
	size = 20,
	rounding = 12,
})
local aimBtnPitchDown = UiKit.button(controls, {
	name = "PitchDown",
	text = "PITCH\n▼",
	color = "Blue",
	sizePx = { 86, 86 },
	position = UDim2.fromOffset(94, 78),
	size = 20,
	rounding = 12,
})
local aimBtnYawLeft = UiKit.button(controls, {
	name = "YawLeft",
	text = "◀\nYAW",
	color = "Blue",
	sizePx = { 86, 86 },
	position = UDim2.fromOffset(4, 170),
	size = 22,
	rounding = 12,
})
local aimBtnYawRight = UiKit.button(controls, {
	name = "YawRight",
	text = "YAW\n▶",
	color = "Blue",
	sizePx = { 86, 86 },
	position = UDim2.fromOffset(94, 170),
	size = 22,
	rounding = 12,
})

local hintLabel = UiKit.label(gui, {
	name = "Hint",
	text = "DRAG TO AIM  •  MOUSE LOOK  •  A/D YAW  •  W/S PITCH  •  SPACE LAUNCH  •  R RESET  •  E UPGRADES",
	color = "White",
	position = UDim2.new(0.5, 0, 0, 94),
	anchorPoint = { 0.5, 0 },
	sizePx = { 900, 26 },
	size = 18,
})
hintLabel.TextStrokeTransparency = 0.4
hintLabel.TextStrokeColor3 = UiKit.color("Black")
makeScalable(hintLabel)

-- Bottom-right action panel: the big LAUNCH button plus reset and shop.
local actions = Instance.new("Frame")
actions.Name = "Actions"
actions.BackgroundTransparency = 1
actions.Position = UDim2.new(1, -14, 1, -14)
actions.AnchorPoint = Vector2.new(1, 1)
actions.Size = UDim2.fromOffset(392, 300)
actions.Parent = gui
makeScalable(actions)

local launchButton = UiKit.button(actions, {
	name = "Launch",
	text = "LAUNCH",
	color = "Green",
	position = UDim2.fromOffset(0, 0),
	sizePx = { 392, 140 },
	size = 54,
	stroke = "Black",
	rounding = 22,
})
gradientBackground(launchButton)

local resetButton = UiKit.button(actions, {
	name = "Reset",
	text = "RESET",
	color = "Orange",
	position = UDim2.fromOffset(0, 152),
	sizePx = { 186, 92 },
	size = 28,
})

local shopButton = UiKit.button(actions, {
	name = "Shop",
	text = "UPGRADES",
	color = "Blue",
	position = UDim2.fromOffset(206, 152),
	sizePx = { 186, 92 },
	size = 26,
})

local walkButton = UiKit.button(actions, {
	name = "Walk",
	text = "WALK AROUND",
	color = "BlueDark",
	position = UDim2.fromOffset(0, 254),
	sizePx = { 392, 46 },
	size = 18,
})


-- ----------------------------------------------------------------- shop ----
local shopPanel = UiKit.panel(gui, {
	name = "Shop",
	title = "UPGRADE LAB",
	position = UDim2.fromScale(0.5, 0.5),
	sizePx = { 900, 520 },
	visible = false,
	zIndex = 40,
})
local shopBody = UiKit.scrollBody(shopPanel, 74)
local shopRows = {}
local upgradeKeys = { "spring", "rubber", "bearing" }
for order, key in ipairs(upgradeKeys) do
	local def = (Config.Upgrades :: any)[key]
	shopRows[key] = UiKit.shopRow(shopBody, key, def, order)
	shopRows[key].buy.MouseButton1Click:Connect(function()
		RequestBuy:FireServer(key)
	end)
end
local shopBestsButton = UiKit.button(shopPanel, {
	name = "OpenBests",
	text = "PERSONAL BESTS",
	color = "BlueLight",
	position = UDim2.new(1, -70, 0, 4),
	anchorPoint = { 1, 0 },
	sizePx = { 200, 48 },
	size = 18,
	zIndex = 26,
})
shopBestsButton.MouseButton1Click:Connect(function()
	local panel = gui:FindFirstChild("Bests")
	if panel then
		panel.Visible = true
	end
end)
if shopPanel:FindFirstChild("Close") then
	shopPanel.Close.MouseButton1Click:Connect(function()
		shopPanel.Visible = false
	end)
end

-- ----------------------------------------------------------------- bests ---
local bestPanel = UiKit.panel(gui, {
	name = "Bests",
	title = "PERSONAL BESTS",
	position = UDim2.fromScale(0.5, 0.5),
	sizePx = { 620, 360 },
	visible = false,
	zIndex = 40,
})
local bestBody = UiKit.scrollBody(bestPanel, 74)
local bestText = UiKit.label(bestBody, {
	name = "BestsText",
	text = "",
	color = "White",
	position = UDim2.fromOffset(0, 0),
	sizePx = { 560, 220 },
	size = 24,
	align = Enum.TextXAlignment.Left,
	wrapped = true,
})
bestText.Size = UDim2.new(1, -10, 0, 220)
if bestPanel:FindFirstChild("Close") then
	bestPanel.Close.MouseButton1Click:Connect(function()
		bestPanel.Visible = false
	end)
end

-- --------------------------------------------------------------- summary ---
local summaryPanel = UiKit.panel(gui, {
	name = "Summary",
	title = "RUN RESULT",
	position = UDim2.fromScale(0.5, 0.42),
	sizePx = { 720, 430 },
	visible = false,
	zIndex = 45,
})
local summaryBody = Instance.new("Frame")
summaryBody.Name = "Body"
summaryBody.BackgroundTransparency = 1
summaryBody.Position = UDim2.fromOffset(14, 72)
summaryBody.Size = UDim2.new(1, -28, 1, -150)
summaryBody.Parent = summaryPanel
local summaryLayout = Instance.new("UIListLayout")
summaryLayout.Padding = UDim.new(0, 6)
summaryLayout.Parent = summaryBody
local summaryRows = {}
for i = 1, 6 do
	local row = Instance.new("Frame")
	row.BackgroundColor3 = UiKit.color("Blue", 0.35)
	row.BackgroundTransparency = 0.25
	row.BorderSizePixel = 0
	row.Size = UDim2.new(1, 0, 0, 40)
	row.LayoutOrder = i
	row.Visible = false
	UiKit.corner(row, 8)
	row.Parent = summaryBody
	local label = UiKit.label(row, {
		name = "Line",
		text = "",
		color = "White",
		position = UDim2.fromOffset(10, 0),
		sizePx = { 640, 40 },
		size = 20,
		align = Enum.TextXAlignment.Left,
	})
	summaryRows[i] = { frame = row, label = label }
end
local summaryHighlight = UiKit.label(summaryPanel, {
	name = "Highlight",
	text = "",
	color = "Gold",
	position = UDim2.new(0.5, 0, 1, -104),
	anchorPoint = { 0.5, 0 },
	sizePx = { 660, 38 },
	size = 26,
})
local summaryLaunch = UiKit.button(summaryPanel, {
	name = "Again",
	text = "LAUNCH AGAIN",
	color = "Green",
	position = UDim2.new(0.5, 0, 1, -18),
	anchorPoint = { 0.5, 1 },
	sizePx = { 360, 62 },
	size = 26,
})

---------------------------------------------------------------------------
-- responsive HUD scale (touch phones included)
---------------------------------------------------------------------------
local function updateHudScale()
	local camera = workspace.CurrentCamera
	local viewport = if camera then camera.ViewportSize else Vector2.new(1280, 720)
	-- The aim panel (184) and the action panel (392) must both fit side by side with
	-- margins, and the LAUNCH button should stay at least ~80 px tall on a phone.
	local scale = math.clamp(math.min(viewport.X / 1024, viewport.Y / 820), 0.6, 1.1)
	for _, uiScale in ipairs(hudScales) do
		uiScale.Scale = scale
	end
	bestLabel.Visible = viewport.X > 980
	laneLabel.Visible = viewport.X > 640
	hintLabel.Visible = viewport.X > 1100
end
updateHudScale()
task.spawn(function()
	local camera = workspace.CurrentCamera
	if camera then
		camera:GetPropertyChangedSignal("ViewportSize"):Connect(updateHudScale)
	end
	workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
		updateHudScale()
		local current = workspace.CurrentCamera
		if current then
			current:GetPropertyChangedSignal("ViewportSize"):Connect(updateHudScale)
		end
	end)
end)

---------------------------------------------------------------------------
-- UI refresh helpers
---------------------------------------------------------------------------
local function fmt(n: number): string
	return string.format("%d", math.floor(n + 0.5))
end

local function refreshHud()
	coinLabel.Text = "COINS " .. fmt(state.coins)
	laneLabel.Text = "LANE " .. tostring(state.laneIndex or "?") .. " OF " .. tostring(Config.Lane.MaxPlayers)
	bestLabel.Text = string.format("BEST: %s STUDS / %s PROPS / %s PTS", fmt(state.best.distance), fmt(state.best.props), fmt(state.best.score))
	saveLabel.Text = if state.temporary then "TEMPORARY SESSION — SAVES DISABLED" else (if state.goldenHardhat then "GOLDEN HARDHAT: UNLOCKED" else "")
	saveLabel.TextColor3 = if state.temporary then UiKit.color("Orange") else UiKit.color("Gold")
	yawReadout.Text = string.format("YAW %d°\nPITCH %d°", math.floor(aim.yaw + 0.5), math.floor(aim.pitch + 0.5))
	bestText.Text = string.format(
		"MAX FORWARD DISTANCE\n%d STUDS\n\nUNIQUE PROPS HIT IN A RUN\n%d\n\nBEST RUN SCORE\n%d POINTS\n\nGOLDEN HARDHAT\n%s",
		fmt(state.best.distance),
		fmt(state.best.props),
		fmt(state.best.score),
		if state.goldenHardhat then "UNLOCKED" else "BREAK THE FINAL SIGN TO UNLOCK"
	)
	-- Shop rows
	for _, key in ipairs(upgradeKeys) do
		local def = (Config.Upgrades :: any)[key]
		local row = shopRows[key]
		local tier = (state.upgrades :: any)[key] or 0
		row.tier.Text = string.format("TIER %d / %d", tier, def.MaxTier)
		if tier >= def.MaxTier then
			row.buy.Text = "MAXED"
			row.buy.BackgroundColor3 = UiKit.color("BlueDark")
			row.buy.Active = false
		else
			local cost = def.Costs[tier + 1]
			row.buy.Text = string.format("BUY\n%d COINS", cost)
			local affordable = state.coins >= cost
			row.buy.BackgroundColor3 = if affordable then UiKit.color("Green") else UiKit.color("BlueDark")
			row.buy.Active = affordable
		end
	end
end

local function showToast(text: string)
	toast.Text = text
	toast.Visible = true
	task.spawn(function()
		local shown = os.clock()
		while toast.Visible and os.clock() - shown < 2.6 do
			task.wait(0.1)
		end
		if os.clock() - shown >= 2.6 then
			toast.Visible = false
		end
	end)
end

local function showPopup(text: string, colorName: string)
	popup.Text = text
	popup.TextColor3 = UiKit.color(colorName)
	popup.Visible = true
	popup.Position = UDim2.fromScale(0.5, 0.34)
	task.spawn(function()
		local start = os.clock()
		while popup.Visible and os.clock() - start < 1.1 do
			local t = (os.clock() - start) / 1.1
			popup.Position = UDim2.fromScale(0.5, 0.34 - 0.06 * t)
			popup.TextTransparency = math.max(0, t * 1.4 - 0.35)
			task.wait(0.03)
		end
		popup.Visible = false
		popup.TextTransparency = 0
	end)
end

local function showSummary(payload)
	summaryPanel.Visible = true
	local breakdown = payload.breakdown
	local rows = {
		string.format("DISTANCE      %d STUDS  →  %d POINTS", math.floor(breakdown.distance), breakdown.baseScore),
		string.format("TARGETS       %d CRATES × %d + %d PINS × %d  =  %d",
			payload.stats.crates, Config.Scoring.CratePoints, payload.stats.pins, Config.Scoring.PinPoints, breakdown.propPoints),
		string.format("LANDING PAD   %s", if breakdown.landingBonus > 0 then string.format("%s  +%d", breakdown.landingPad or "", breakdown.landingBonus) else "NONE"),
		string.format("RUN SCORE     %d", breakdown.total),
		string.format("COINS         +%d   (ceil(%d / %d))", breakdown.coins, breakdown.total, Config.Scoring.CoinsDivisor),
	}
	if breakdown.signPoints > 0 then
		rows[4] = string.format("SIGN BROKEN   +%d      TOTAL %d", breakdown.signPoints, breakdown.total)
	end
	for i, row in ipairs(summaryRows) do
		if rows[i] then
			row.label.Text = rows[i]
			row.frame.Visible = true
		else
			row.frame.Visible = false
		end
	end
	local flags = {}
	if payload.newBest and payload.newBest.distance then
		table.insert(flags, "NEW DISTANCE BEST")
	end
	if payload.newBest and payload.newBest.props then
		table.insert(flags, "NEW PROP BEST")
	end
	if payload.newBest and payload.newBest.score then
		table.insert(flags, "NEW SCORE BEST")
	end
	if payload.hardhatGranted then
		table.insert(flags, "GOLDEN HARDHAT UNLOCKED")
	end
	summaryHighlight.Text = table.concat(flags, "  •  ")
	summaryLaunch.Text = "LAUNCH AGAIN"
end

---------------------------------------------------------------------------
-- aim
---------------------------------------------------------------------------
local function setAim(yaw: number, pitch: number, sendNow: boolean?)
	if mode == "flight" or mode == "result" then
		return -- the shot is in the air; aim is locked until the lane resets
	end
	aim.yaw = Tuning.ClampYaw(yaw)
	aim.pitch = Tuning.ClampPitch(pitch)
	cameraRig:SetAim(aim.yaw, aim.pitch)
	refreshHud()
	refreshPreview()
	local now = os.clock()
	if sendNow or (now - lastAimSent) > Config.Launcher.AimSendInterval then
		if now - lastAimSent > Config.Launcher.AimSendInterval then
			SetAim:FireServer(aim.yaw, aim.pitch)
			lastAimSent = now
		else
			pendingAimSend = true
		end
	end
end

local function setMode(newMode: string, holdHumanoid: boolean?)
	mode = newMode
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if newMode == "menu" then
		cameraRig:SetMode("menu")
		if humanoid then
			humanoid.WalkSpeed = 16
			humanoid.JumpHeight = 7.2
			humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, true)
		end
		walkButton.Text = "BACK TO CONTROLS"
		controls.Visible = false
	else
		cameraRig:SetMode(if newMode == "flight" then "flight" elseif newMode == "result" then "result" else "default")
		if humanoid then
			humanoid.WalkSpeed = 0
			humanoid.JumpHeight = 0
			humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)
		end
		walkButton.Text = "WALK AROUND"
		controls.Visible = true
	end
	refreshPreview()
end

summaryLaunch.MouseButton1Click:Connect(function()
	summaryPanel.Visible = false
	RequestReset:FireServer()
	setMode("default")
end)

---------------------------------------------------------------------------
-- server events
---------------------------------------------------------------------------
StateEvent.OnClientEvent:Connect(function(payload)
	if type(payload) ~= "table" then
		return
	end
	state.coins = payload.coins or state.coins
	state.upgrades = payload.upgrades or state.upgrades
	state.best = payload.best or state.best
	state.goldenHardhat = payload.goldenHardhat == true
	state.temporary = payload.temporary == true
	state.loaded = payload.loaded == true
	state.laneIndex = payload.laneIndex or state.laneIndex
	state.status = payload.status or state.status
	state.launchSpeed = payload.launchSpeed or state.launchSpeed
	if type(payload.aim) == "table" and type(payload.aim.yaw) == "number" and type(payload.aim.pitch) == "number" then
		-- The server clamps and owns the aim; adopt it so the local dots and the real
		-- shot can never drift apart (e.g. after a rejected aim request).
		aim.yaw = payload.aim.yaw
		aim.pitch = payload.aim.pitch
		cameraRig:SetAim(aim.yaw, aim.pitch)
	end
	player:SetAttribute("CrashLabLane", state.laneIndex)
	ensureLane()
	refreshHud()
	refreshPreview()
end)

RunEvent.OnClientEvent:Connect(function(payload)
	if type(payload) ~= "table" then
		return
	end
	local kind = payload.kind
	if kind == "Launched" then
		summaryPanel.Visible = false
		setMode("flight")
		liveLabel.Text = string.format("IN FLIGHT — %.0f STUDS/S", payload.speed or state.launchSpeed)
		liveLabel.TextColor3 = UiKit.color("Orange")
		for _, dot in ipairs(previewDots) do
			dot.Visible = false
		end
		landingRing.Visible = false
	elseif kind == "Impact" then
		local labels = {
			crate = "CRATE +" .. tostring(payload.points),
			pin = "PIN +" .. tostring(payload.points),
			sign = "CERTIFIED UNBREAKABLE* BROKEN +" .. tostring(payload.points),
		}
		showPopup(labels[payload.propKind] or ("+" .. tostring(payload.points)), if payload.propKind == "pin" then "White" else "Yellow")
	elseif kind == "Result" then
		setMode("result")
		liveLabel.Text = string.format("RUN SCORE %d  •  +%d COINS", payload.breakdown.total, payload.breakdown.coins)
		liveLabel.TextColor3 = UiKit.color("Yellow")
		showSummary(payload)
		refreshHud()
	elseif kind == "Reset" then
		summaryPanel.Visible = false
		setMode("default")
		liveLabel.Text = "READY — DRAG TO AIM"
		liveLabel.TextColor3 = UiKit.color("White")
		ensureLane()
		refreshHud()
		refreshPreview()
	end
end)

NoticeEvent.OnClientEvent:Connect(function(payload)
	if type(payload) == "table" and type(payload.text) == "string" then
		showToast(payload.text)
	end
end)

---------------------------------------------------------------------------
-- input
---------------------------------------------------------------------------
local function isMenuMode(): boolean
	return mode == "menu"
end

-- Drag to aim anywhere that is not a button.
local dragging = false
local dragStart = nil
local dragMoved = false

UserInputService.InputBegan:Connect(function(input, processed)
	if processed or isMenuMode() or mode ~= "default" then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		dragging = true
		dragStart = input.Position
		dragMoved = false
	end
end)

UserInputService.InputChanged:Connect(function(input)
	if not dragging or isMenuMode() then
		return
	end
	if input.UserInputType ~= Enum.UserInputType.MouseMovement and input.UserInputType ~= Enum.UserInputType.Touch then
		return
	end
	local delta = input.Position - dragStart
	dragStart = input.Position
	dragMoved = dragMoved or (delta.Magnitude > 3)
	-- Drag right = aim right, drag up = raise pitch.
	setAim(aim.yaw + delta.X * 0.06, aim.pitch - delta.Y * 0.08, false)
end)

UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		if dragging then
			dragging = false
			if dragMoved then
				SetAim:FireServer(aim.yaw, aim.pitch)
			end
		end
	end
end)

-- Hold-to-adjust buttons.
local function bindHold(button: TextButton, yawDelta: number, pitchDelta: number)
	button.InputBegan:Connect(function(input)
		if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then
			return
		end
		heldKeys[button] = { yaw = yawDelta, pitch = pitchDelta }
	end)
	button.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			heldKeys[button] = nil
			SetAim:FireServer(aim.yaw, aim.pitch)
		end
	end)
end

bindHold(aimBtnYawLeft, -Config.Launcher.YawStep, 0)
bindHold(aimBtnYawRight, Config.Launcher.YawStep, 0)
bindHold(aimBtnPitchUp, 0, Config.Launcher.PitchStep)
bindHold(aimBtnPitchDown, 0, -Config.Launcher.PitchStep)

-- Simple click nudge as well, so a quick tap always registers one step.
aimBtnYawLeft.MouseButton1Click:Connect(function()
	if not heldKeys[aimBtnYawLeft] then
		setAim(aim.yaw - Config.Launcher.YawStep, aim.pitch, true)
	end
end)
aimBtnYawRight.MouseButton1Click:Connect(function()
	if not heldKeys[aimBtnYawRight] then
		setAim(aim.yaw + Config.Launcher.YawStep, aim.pitch, true)
	end
end)
aimBtnPitchUp.MouseButton1Click:Connect(function()
	if not heldKeys[aimBtnPitchUp] then
		setAim(aim.yaw, aim.pitch + Config.Launcher.PitchStep, true)
	end
end)
aimBtnPitchDown.MouseButton1Click:Connect(function()
	if not heldKeys[aimBtnPitchDown] then
		setAim(aim.yaw, aim.pitch - Config.Launcher.PitchStep, true)
	end
end)

launchButton.MouseButton1Click:Connect(function()
	RequestLaunch:FireServer()
	task.delay(0.4, function()
		-- Optimistic flight framing; the server's "Launched" event confirms it and
		-- a "Reset" event always brings the camera back.
		if mode ~= "menu" then
			setMode("flight")
		end
	end)
end)

resetButton.MouseButton1Click:Connect(function()
	-- Always returns to the operator camera, even if the server request is refused.
	summaryPanel.Visible = false
	RequestReset:FireServer()
	setMode("default")
end)

shopButton.MouseButton1Click:Connect(function()
	shopPanel.Visible = not shopPanel.Visible
	bestPanel.Visible = false
end)

walkButton.MouseButton1Click:Connect(function()
	if isMenuMode() then
		setMode(if state.status == "result" then "result" else "default")
	else
		shopPanel.Visible = false
		bestPanel.Visible = false
		setMode("menu")
	end
end)

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	if input.KeyCode == Enum.KeyCode.E then
		shopPanel.Visible = not shopPanel.Visible
	elseif input.KeyCode == Enum.KeyCode.Space then
		if not isMenuMode() then
			RequestLaunch:FireServer()
		end
	elseif input.KeyCode == Enum.KeyCode.R then
		summaryPanel.Visible = false
		RequestReset:FireServer()
		setMode("default")
	elseif input.KeyCode == Enum.KeyCode.B then
		bestPanel.Visible = not bestPanel.Visible
		shopPanel.Visible = false
	elseif input.KeyCode == Enum.KeyCode.Q then
		if isMenuMode() then
			setMode("default")
		else
			setMode("menu")
		end
	end
end)

-- Arrow keys / WASD-style aim while at the controls.
RunService.RenderStepped:Connect(function(dt)
	if isMenuMode() or mode ~= "default" then
		return
	end
	local yawDelta, pitchDelta = 0, 0
	for button, delta in pairs(heldKeys) do
		if button and button.Parent then
			yawDelta += delta.yaw * dt * 14
			pitchDelta += delta.pitch * dt * 14
		end
	end
	if UserInputService:IsKeyDown(Enum.KeyCode.Left) or UserInputService:IsKeyDown(Enum.KeyCode.A) then
		yawDelta -= dt * 14
	end
	if UserInputService:IsKeyDown(Enum.KeyCode.Right) or UserInputService:IsKeyDown(Enum.KeyCode.D) then
		yawDelta += dt * 14
	end
	if UserInputService:IsKeyDown(Enum.KeyCode.Up) or UserInputService:IsKeyDown(Enum.KeyCode.W) then
		pitchDelta += dt * 14
	end
	if UserInputService:IsKeyDown(Enum.KeyCode.Down) or UserInputService:IsKeyDown(Enum.KeyCode.S) then
		pitchDelta -= dt * 14
	end
	if math.abs(yawDelta) > 0.001 or math.abs(pitchDelta) > 0.001 then
		setAim(aim.yaw + yawDelta, aim.pitch + pitchDelta, false)
	end
	if pendingAimSend and os.clock() - lastAimSent > Config.Launcher.AimSendInterval then
		pendingAimSend = false
		lastAimSent = os.clock()
		SetAim:FireServer(aim.yaw, aim.pitch)
	end

	-- Live distance readout from the server marker.
	if marker and marker.Parent then
		local distance = marker:GetAttribute("Distance")
		local runState = marker:GetAttribute("RunState")
		if runState == "flying" and type(distance) == "number" then
			liveLabel.Text = string.format("IN FLIGHT — %d STUDS", distance)
			cameraRig:SetFocusPosition(marker.Position)
		elseif runState == "result" then
			cameraRig:SetFocusPosition(marker.Position)
		end
	end
end)

---------------------------------------------------------------------------
-- lifecycle
---------------------------------------------------------------------------
local function onCharacter(character)
	local humanoid = character:WaitForChild("Humanoid", 5)
	if not humanoid then
		return
	end
	if isMenuMode() then
		return
	end
	humanoid.WalkSpeed = 0
	humanoid.JumpHeight = 0
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)
end

player.CharacterAdded:Connect(onCharacter)
if player.Character then
	task.spawn(onCharacter, player.Character)
end

-- Lane attribute can arrive slightly after the script starts.
player:GetAttributeChangedSignal("CrashLabLane"):Connect(function()
	ensureLane()
	refreshHud()
	refreshPreview()
end)

cameraRig:SetAim(aim.yaw, aim.pitch)
refreshHud()
setMode("default")
RequestState:FireServer()

-- Keep the preview and lane handles fresh (the server builds lanes asynchronously).
task.spawn(function()
	while true do
		task.wait(1)
		if not laneOrigin then
			ensureLane()
			if laneOrigin then
				refreshHud()
				refreshPreview()
			end
		end
	end
end)

task.spawn(function()
	while true do
		task.wait(0.5)
		if state.temporary then
			saveLabel.Text = "TEMPORARY SESSION — SAVES DISABLED"
		end
	end
end)
