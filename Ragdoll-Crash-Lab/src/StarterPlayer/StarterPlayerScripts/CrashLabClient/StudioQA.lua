-- A standalone Studio-only QA panel. The server remains authoritative and owns every mutation.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local Config = require(ReplicatedStorage:WaitForChild("CrashLab"):WaitForChild("Config"))

local StudioQA = {}
local FONT = Enum.Font.Gotham
local BOLD = Enum.Font.GothamBold
local BG = Color3.fromRGB(12, 20, 34)
local PANEL = Color3.fromRGB(24, 36, 55)
local BLUE = Color3.fromRGB(34, 107, 190)
local GREEN = Color3.fromRGB(31, 136, 83)
local GOLD = Color3.fromRGB(174, 111, 20)
local WHITE = Color3.fromRGB(240, 245, 255)
local MUTED = Color3.fromRGB(174, 190, 210)

local function create(className, parent, properties)
	local object = Instance.new(className)
	for key, value in pairs(properties or {}) do object[key] = value end
	object.Parent = parent
	return object
end

local function corner(parent, radius)
	create("UICorner", parent, { CornerRadius = UDim.new(0, radius or 6) })
end

function StudioQA.init()
	if not RunService:IsStudio() or not RunService:IsRunning() then return nil end
	local player = Players.LocalPlayer
	local playerGui = player and player:WaitForChild("PlayerGui")
	local qaFolder = ReplicatedStorage:WaitForChild("CrashLabStudioQA", 10)
	local requestRemote = qaFolder and qaFolder:WaitForChild("Request", 5)
	if not playerGui or not requestRemote then return nil end

	local gui = create("ScreenGui", playerGui, {
		Name = "CrashLabStudioQAPanel",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		DisplayOrder = 100,
	})
	local toggle = create("TextButton", gui, {
		Name = "QAToggle",
		Text = "QA TOOLS",
		Font = BOLD,
		TextSize = 14,
		TextColor3 = WHITE,
		BackgroundColor3 = Color3.fromRGB(90, 52, 20),
		Size = UDim2.fromOffset(96, 32),
		AnchorPoint = Vector2.new(1, 0),
		AutoButtonColor = true,
	})
	corner(toggle, 7)

	local panel = create("Frame", gui, {
		Name = "QAPanel",
		Visible = false,
		BackgroundColor3 = BG,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(1, 0),
	})
	corner(panel, 10)
	create("UIStroke", panel, { Color = Color3.fromRGB(91, 143, 198), Thickness = 1.5 })
	local title = create("TextLabel", panel, {
		Name = "Title",
		BackgroundTransparency = 1,
		Text = "STUDIO QA TOOLS",
		Font = BOLD,
		TextSize = 18,
		TextColor3 = Color3.fromRGB(255, 213, 119),
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	local close = create("TextButton", panel, {
		Name = "Close",
		Text = "X",
		Font = BOLD,
		TextSize = 16,
		TextColor3 = WHITE,
		BackgroundColor3 = Color3.fromRGB(108, 50, 54),
		AutoButtonColor = true,
	})
	corner(close, 6)
	local status = create("TextLabel", panel, {
		Name = "ServerConfirmedStatus",
		BackgroundColor3 = PANEL,
		BorderSizePixel = 0,
		Text = "Connecting to the Studio test profile...",
		Font = FONT,
		TextSize = 11,
		TextColor3 = WHITE,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextWrapped = true,
		TextTruncate = Enum.TextTruncate.None,
	})
	corner(status, 6)
	local scroll = create("ScrollingFrame", panel, {
		Name = "Controls",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 6,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(0, 0, 0, 0),
		ElasticBehavior = Enum.ElasticBehavior.WhenScrollable,
	})
	local list = create("UIListLayout", scroll, {
		Padding = UDim.new(0, 6),
		SortOrder = Enum.SortOrder.LayoutOrder,
	})
	create("UIPadding", scroll, {
		PaddingLeft = UDim.new(0, 4),
		PaddingRight = UDim.new(0, 8),
		PaddingTop = UDim.new(0, 4),
		PaddingBottom = UDim.new(0, 8),
	})

	local function layout()
		local camera = workspace.CurrentCamera
		local viewport = camera and camera.ViewportSize or Vector2.new(1280, 720)
		local topInset, bottomInset = Vector2.new(0, 0), Vector2.new(0, 0)
		pcall(function() topInset, bottomInset = GuiService:GetGuiInset() end)
		local compact = viewport.Y < 500 or viewport.X < 900
		local sideInset = math.max(topInset.X, bottomInset.X)
		local width = math.min(compact and 360 or 430, math.max(268, viewport.X - sideInset - 16))
		local height = math.max(220, math.min(720, viewport.Y - topInset.Y - bottomInset.Y - 16))
		local top = topInset.Y + 8
		panel.Size = UDim2.fromOffset(width, height)
		panel.Position = UDim2.new(1, -sideInset - 8, 0, top)
		toggle.Size = UDim2.fromOffset(compact and 62 or 96, compact and 28 or 32)
		toggle.Text = compact and "QA" or "QA TOOLS"
		toggle.AnchorPoint = Vector2.new(1, 0)
		toggle.Position = UDim2.new(1, -sideInset - 8, 0, top)
		title.Position = UDim2.fromOffset(12, 6)
		title.Size = UDim2.new(1, -100, 0, 28)
		title.TextSize = compact and 15 or 18
		close.Position = UDim2.new(1, -42, 0, 6)
		close.Size = UDim2.fromOffset(30, 28)
		local statusY = 38
		local statusH = math.clamp(math.floor(height * (compact and 0.30 or 0.28)), compact and 64 or 90, compact and 112 or 170)
		status.Position = UDim2.fromOffset(10, statusY)
		status.Size = UDim2.new(1, -20, 0, statusH)
		status.TextSize = compact and 10 or 11
		status.TextTruncate = Enum.TextTruncate.AtEnd
		local scrollY = statusY + statusH + 8
		scroll.Position = UDim2.fromOffset(8, scrollY)
		scroll.Size = UDim2.new(1, -16, 1, -scrollY - 8)
	end

	local requestBusy = false
	local function renderStatus(serverStatus, message)
		if not serverStatus then
			status.Text = tostring(message or "No server status returned.")
			return
		end
		local u = serverStatus.upgrades or {}
		local carried = #(serverStatus.carriedEggs or {}) > 0 and table.concat(serverStatus.carriedEggs, ", ") or "none"
		local banked = #(serverStatus.bankedEggs or {}) > 0 and table.concat(serverStatus.bankedEggs, ", ") or "none"
		local testGrants = #(serverStatus.qaEggGrants or {}) > 0 and table.concat(serverStatus.qaEggGrants, ", ") or "none"
		local hatchery = #(serverStatus.hatchery or {}) > 0 and table.concat(serverStatus.hatchery, ", ") or "empty"
		status.Text = string.format(
			"%s\nCoins: %s | State: %s / %s\nPower %d | Run training +%.1f (effective %.1f) | Luck %d | Carry %d | Hatch %d\nWind: %s %.1f | Spread seed: %s\nCarried: %s\nBanked: %s\nQA test egg grants remaining: %s\nIncubator: %s\nHatchery creatures: %s\nLast collector payout: %d coins\nPets: %d/%d (QA grants %d) | Equipped: %s\nEffective pet perk: %s%s",
			tostring(serverStatus.profile or "Studio test profile"), tostring(serverStatus.coins or 0),
			tostring(serverStatus.laneState or "?"), tostring(serverStatus.expeditionState or "?"),
			u.power or 0, u.runSpeed or 0, u.effectiveRunSpeed or 16, u.luck or 0, u.carry or 0, u.hatch or 0,
			tostring(serverStatus.windMode or "?"), serverStatus.windX or 0,
			serverStatus.spreadSeed == nil and "normal" or tostring(serverStatus.spreadSeed),
			carried, banked, testGrants, tostring(serverStatus.incubation or "EMPTY"), hatchery, serverStatus.lastPayout or 0,
			serverStatus.petCount or 0, serverStatus.petCapacity or 0, serverStatus.qaPetGrants or 0,
			tostring(serverStatus.equippedPet or "None"), tostring(serverStatus.effectivePerk or "None"),
			message and ("\n\n" .. tostring(message)) or ""
		)
	end

	local function invoke(action, fields)
		if requestBusy then return end
		requestBusy = true
		task.spawn(function()
			local request = fields or {}
			request.action = action
			local callOk, result = pcall(function()
				return requestRemote:InvokeServer(request)
			end)
			if callOk and type(result) == "table" then
				renderStatus(result.status, result.message)
			else
				renderStatus(nil, callOk and "Invalid QA response." or tostring(result))
			end
			requestBusy = false
		end)
	end

	local order = 0
	local function section(text)
		order += 1
		local label = create("TextLabel", scroll, {
			Name = "Section_" .. tostring(order),
			LayoutOrder = order,
			BackgroundColor3 = Color3.fromRGB(36, 55, 79),
			BorderSizePixel = 0,
			Text = text,
			Font = BOLD,
			TextSize = 13,
			TextColor3 = Color3.fromRGB(255, 218, 142),
			TextXAlignment = Enum.TextXAlignment.Left,
			Size = UDim2.new(1, -2, 0, 25),
		})
		corner(label, 5)
	end

	local function rowFrame(height)
		order += 1
		return create("Frame", scroll, {
			LayoutOrder = order,
			BackgroundTransparency = 1,
			Size = UDim2.new(1, -2, 0, height or 42),
		})
	end

	local function actionButton(parent, text, callback, color)
		local button = create("TextButton", parent, {
			Text = text,
			Font = BOLD,
			TextSize = 12,
			TextColor3 = WHITE,
			BackgroundColor3 = color or BLUE,
			BorderSizePixel = 0,
			AutoButtonColor = true,
		})
		corner(button, 5)
		button.Activated:Connect(callback)
		return button
	end

	local function buttonRow(buttons, height)
		local row = rowFrame(height)
		local gap = 5
		local itemWidth = 1 / #buttons
		for index, item in ipairs(buttons) do
			local button = actionButton(row, item.text, item.callback, item.color)
			button.Position = UDim2.new(itemWidth * (index - 1), 0, 0, 0)
			button.Size = UDim2.new(itemWidth, -gap, 1, 0)
		end
	end

	local function inputRow(labelText, initial, width, callback)
		local row = rowFrame(42)
		local label = create("TextLabel", row, {
			Text = labelText,
			Font = BOLD,
			TextSize = 11,
			TextColor3 = MUTED,
			BackgroundTransparency = 1,
			TextXAlignment = Enum.TextXAlignment.Left,
			Position = UDim2.fromOffset(2, 0),
			Size = UDim2.new(1, -(width or 72) - 8, 1, 0),
		})
		local box = create("TextBox", row, {
			Text = tostring(initial),
			PlaceholderText = "value",
			ClearTextOnFocus = false,
			Font = FONT,
			TextSize = 12,
			TextColor3 = WHITE,
			BackgroundColor3 = PANEL,
			BorderSizePixel = 0,
			Position = UDim2.new(1, -(width or 72), 0, 0),
			Size = UDim2.new(0, (width or 72) - 42, 1, 0),
		})
		corner(box, 4)
		local set = actionButton(row, "SET", function() callback(box.Text) end, GREEN)
		set.Position = UDim2.new(1, -42, 0, 0)
		set.Size = UDim2.fromOffset(42, 42)
		return box, label
	end

	section("PROFILE AND UPGRADES - ALL VALUES ARE DISPOSABLE")
	buttonRow({
		{ text = "RESET TEST PROFILE", color = GOLD, callback = function() invoke("resetProfile") end },
	})
	buttonRow({
		{ text = "+150 coins", callback = function() invoke("addCoins", { amount = 150 }) end },
		{ text = "+450 coins", callback = function() invoke("addCoins", { amount = 450 }) end },
		{ text = "+1,000 coins", callback = function() invoke("addCoins", { amount = 1000 }) end },
	})
	local statRows = {
		{ key = "power", label = "Cannon Power level (0-5)", initial = 0 },
		{ key = "runSpeed", label = "Run speed training (0-20 by 0.5)", initial = 0 },
		{ key = "luck", label = "Luck level (0-5)", initial = 0 },
		{ key = "carry", label = "Carry capacity level (0-5)", initial = 0 },
		{ key = "hatch", label = "Hatch speed level (0-5)", initial = 0 },
	}
	for _, item in ipairs(statRows) do
		local key = item.key
		inputRow(item.label, item.initial, 78, function(text)
			local value = tonumber(text)
			if value then invoke("setStat", { key = key, value = value }) else renderStatus(nil, "Enter a number.") end
		end)
	end

	section("CANNON AND MAP - TELEPORTS SKIP THE TRIP")
	inputRow("Crosswind strength (0-12)", 6, 78, function(text)
		local strength = tonumber(text)
		if not strength then renderStatus(nil, "Enter a number."); return end
		StudioQA.windStrength = strength
		invoke("setWind", { mode = StudioQA.windMode or "Calm", strength = strength })
	end)
	buttonRow({
		{ text = "Calm", callback = function() StudioQA.windMode = "Calm"; invoke("setWind", { mode = "Calm", strength = StudioQA.windStrength or 0 }) end },
		{ text = "Crosswind Left", callback = function() StudioQA.windMode = "CrosswindLeft"; invoke("setWind", { mode = "CrosswindLeft", strength = StudioQA.windStrength or 6 }) end },
		{ text = "Crosswind Right", callback = function() StudioQA.windMode = "CrosswindRight"; invoke("setWind", { mode = "CrosswindRight", strength = StudioQA.windStrength or 6 }) end },
	})
	inputRow("Repeatable spread seed (0-2147483647)", 12345, 102, function(text)
		local seed = tonumber(text)
		if seed then invoke("setSpreadSeed", { seed = seed }) else renderStatus(nil, "Enter an integer seed.") end
	end)
	buttonRow({ { text = "USE NORMAL RANDOMNESS", callback = function() invoke("normalRandomness") end } })
	buttonRow({
		{ text = "Launcher", callback = function() invoke("teleport", { destination = "launcher" }) end },
		{ text = "Mossy Nest", callback = function() invoke("teleport", { destination = "starter" }) end },
		{ text = "Farther Nest", callback = function() invoke("teleport", { destination = "farther" }) end },
	})
	buttonRow({
		{ text = "Return Gate", callback = function() invoke("teleport", { destination = "gate" }) end },
		{ text = "Treadmill", callback = function() invoke("teleport", { destination = "treadmill" }) end },
		{ text = "Hatchery", callback = function() invoke("teleport", { destination = "hatchery" }) end },
		{ text = "Pet Dispenser", callback = function() invoke("teleport", { destination = "dispenser" }) end },
	})

	section("EXPEDITION AND HATCHERY - TEST GRANTS ARE LABELED")
	buttonRow({ { text = "RESET THIS EXPEDITION", color = GOLD, callback = function() invoke("resetExpedition") end } })
	buttonRow({
		{ text = "TEST GRANT: Mossy Egg", callback = function() invoke("grantEgg", { eggId = "starter" }) end },
		{ text = "TEST GRANT: Farther Egg", callback = function() invoke("grantEgg", { eggId = "farther" }) end },
	})
	buttonRow({ { text = "ADVANCE INCUBATION TO READY", color = GREEN, callback = function() invoke("completeIncubation") end } })
	buttonRow({ { text = "REFRESH SERVER STATUS", callback = function() invoke("getStatus") end } })

	section("PETS - USE THE NORMAL DISPENSER / EQUIP UI AFTER GRANTS")
	for _, id in ipairs(Config.PetDispenser.order) do
		local petId = id
		buttonRow({ { text = "Grant " .. petId, callback = function() invoke("grantPet", { petId = petId }) end } })
	end
	buttonRow({ { text = "FILL TO ONE SLOT BELOW CAPACITY", color = GOLD, callback = function() invoke("fillPets") end } })

	local function setOpen(open)
		panel.Visible = open
		if open then invoke("getStatus") end
	end
	toggle.Activated:Connect(function() setOpen(not panel.Visible) end)
	close.Activated:Connect(function() setOpen(false) end)
	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and input.KeyCode == Enum.KeyCode.F8 then setOpen(not panel.Visible) end
	end)
	local camera = workspace.CurrentCamera
	if camera then camera:GetPropertyChangedSignal("ViewportSize"):Connect(layout) end
	workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
		local newCamera = workspace.CurrentCamera
		if newCamera then newCamera:GetPropertyChangedSignal("ViewportSize"):Connect(layout) end
		layout()
	end)
	layout()
	task.spawn(function()
		while gui.Parent do
			task.wait(2)
			if panel.Visible and not requestBusy then invoke("getStatus") end
		end
	end)
	invoke("getStatus")
	return gui
end

return StudioQA
