--!nonstrict
--[[
	RAGDOLL CRASH LAB — UiKit.luau (client)
	Small ScreenGui helpers: big touch-friendly buttons, panels, labels, and the
	shop/personal-best/summary panels. Everything is built in code (no images).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.CrashLabShared.Config)

local UiKit = {}

local function color(name: string, alpha: number?): Color3
	local rgb = Config.rgb(name)
	local c = Color3.fromRGB(rgb[1], rgb[2], rgb[3])
	if alpha then
		return c:Lerp(Color3.new(0, 0, 0), alpha)
	end
	return c
end
UiKit.color = color

function UiKit.corner(parent: Instance, radius: number): UICorner
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = parent
	return corner
end

function UiKit.stroke(parent: Instance, colorName: string, thickness: number?): UIStroke
	local stroke = Instance.new("UIStroke")
	stroke.Color = color(colorName)
	stroke.Thickness = thickness or 2
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = parent
	return stroke
end

function UiKit.padding(parent: Instance, amount: number): UIPadding
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, amount)
	pad.PaddingBottom = UDim.new(0, amount)
	pad.PaddingLeft = UDim.new(0, amount)
	pad.PaddingRight = UDim.new(0, amount)
	pad.Parent = parent
	return pad
end

function UiKit.label(parent: Instance, props: any): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = props.name or "Label"
	label.BackgroundColor3 = if props.bg then color(props.bg) else Color3.new(0, 0, 0)
	label.BackgroundTransparency = if props.bg then 0 else 1
	label.BorderSizePixel = 0
	label.Text = props.text or ""
	label.TextColor3 = color(props.color or "White")
	label.TextScaled = props.scaled == true
	label.TextSize = props.size or 18
	label.TextWrapped = props.wrapped == true
	label.Font = props.font or Enum.Font.FredokaOne
	label.TextXAlignment = props.align or Enum.TextXAlignment.Center
	label.TextYAlignment = Enum.TextYAlignment.Center
	if props.position then
		label.Position = props.position
	end
	if props.sizePx then
		label.Size = UDim2.fromOffset(props.sizePx[1], props.sizePx[2])
	elseif props.anchorSize then
		label.Size = UDim2.fromScale(props.anchorSize[1], props.anchorSize[2])
	end
	if props.anchorPoint then
		label.AnchorPoint = Vector2.new(props.anchorPoint[1], props.anchorPoint[2])
	end
	if props.bg then
		UiKit.corner(label, props.rounding or 10)
		if props.stroke then
			UiKit.stroke(label, props.stroke, 2)
		end
	end
	label.Parent = parent
	return label
end

-- A chunky, readable, touch-friendly button.
function UiKit.button(parent: Instance, props: any): TextButton
	local button = Instance.new("TextButton")
	button.Name = props.name or "Button"
	button.AutoButtonColor = true
	button.BackgroundColor3 = color(props.color or "Blue")
	button.BorderSizePixel = 0
	button.Text = props.text or ""
	button.TextColor3 = color(props.textColor or "White")
	button.Font = props.font or Enum.Font.FredokaOne
	button.TextScaled = props.scaled == true
	button.TextSize = props.size or 22
	button.Position = props.position or UDim2.fromOffset(0, 0)
	button.Size = props.sizePx and UDim2.fromOffset(props.sizePx[1], props.sizePx[2]) or (props.anchorSize and UDim2.fromScale(props.anchorSize[1], props.anchorSize[2]) or UDim2.fromOffset(120, 48))
	button.AnchorPoint = props.anchorPoint and Vector2.new(props.anchorPoint[1], props.anchorPoint[2]) or Vector2.new(0, 0)
	button.ZIndex = props.zIndex or 5
	UiKit.corner(button, props.rounding or 14)
	UiKit.stroke(button, props.stroke or "BlueDark", 3)
	if props.visible ~= nil then
		button.Visible = props.visible
	end
	button.Parent = parent
	return button
end

-- Blueprint-style panel: dark rounded card with a title bar.
function UiKit.panel(parent: Instance, props: any): (Frame, TextLabel)
	local frame = Instance.new("Frame")
	frame.Name = props.name or "Panel"
	frame.BackgroundColor3 = color("BlueDark", 0.25)
	frame.BackgroundTransparency = 0.06
	frame.BorderSizePixel = 0
	frame.Position = props.position or UDim2.fromScale(0.5, 0.5)
	frame.AnchorPoint = props.anchorPoint and Vector2.new(props.anchorPoint[1], props.anchorPoint[2]) or Vector2.new(0.5, 0.5)
	frame.Size = props.sizePx and UDim2.fromOffset(props.sizePx[1], props.sizePx[2]) or UDim2.fromScale(0.4, 0.6)
	frame.Visible = props.visible == true
	frame.ZIndex = props.zIndex or 20
	UiKit.corner(frame, 18)
	UiKit.stroke(frame, "Yellow", 3)
	frame.Parent = parent

	local title = UiKit.label(frame, {
		name = "Title",
		text = props.title or "",
		bg = "Yellow",
		color = "Black",
		position = UDim2.fromOffset(0, 0),
		sizePx = nil,
		anchorSize = { 1, 0 },
		scaled = false,
		size = 26,
		rounding = 14,
	})
	title.Size = UDim2.new(1, 0, 0, 56)
	title.ZIndex = 21

	local close = UiKit.button(frame, {
		name = "Close",
		text = "X",
		color = "Red",
		sizePx = { 48, 48 },
		position = UDim2.new(1, -10, 0, 4),
		anchorPoint = { 1, 0 },
		zIndex = 25,
		rounding = 12,
	})
	close.TextSize = 26

	return frame, title
end

-- Scrollable list body inside a panel.
function UiKit.scrollBody(parent: Instance, topOffset: number): (ScrollingFrame, UIListLayout)
	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "Body"
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.Position = UDim2.fromOffset(12, topOffset)
	scroll.Size = UDim2.new(1, -24, 1, -topOffset - 12)
	scroll.CanvasSize = UDim2.fromOffset(0, 0)
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.ScrollBarThickness = 8
	scroll.ScrollBarImageColor3 = color("Yellow")
	scroll.ZIndex = 22
	scroll.Parent = parent

	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 10)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = scroll
	return scroll, layout
end

-- Rows for the shop. Returns per-upgrade row controls so text can be refreshed.
function UiKit.shopRow(parent: Instance, key: string, def: any, order: number)
	local row = Instance.new("Frame")
	row.Name = "Row_" .. key
	row.BackgroundColor3 = color("Blue", 0.2)
	row.BackgroundTransparency = 0.15
	row.BorderSizePixel = 0
	row.Size = UDim2.new(1, -10, 0, 116)
	row.LayoutOrder = order
	row.ZIndex = 23
	UiKit.corner(row, 12)
	UiKit.stroke(row, "BlueLight", 2)
	row.Parent = parent

	local title = UiKit.label(row, {
		name = "Name",
		text = def.Name,
		color = "Yellow",
		position = UDim2.fromOffset(14, 6),
		sizePx = { 300, 30 },
		size = 26,
		align = Enum.TextXAlignment.Left,
	})
	title.ZIndex = 24

	local blurb = UiKit.label(row, {
		name = "Blurb",
		text = def.Blurb,
		color = "White",
		position = UDim2.fromOffset(14, 34),
		sizePx = { 380, 22 },
		size = 18,
		align = Enum.TextXAlignment.Left,
	})
	blurb.ZIndex = 24

	local tier = UiKit.label(row, {
		name = "Tier",
		text = "TIER 0 / " .. tostring(def.MaxTier),
		color = "BlueLight",
		position = UDim2.fromOffset(14, 60),
		sizePx = { 300, 24 },
		size = 20,
		align = Enum.TextXAlignment.Left,
	})
	tier.ZIndex = 24

	local visual = UiKit.label(row, {
		name = "Visual",
		text = def.Visual,
		color = "White",
		position = UDim2.fromOffset(14, 84),
		sizePx = { 430, 22 },
		size = 15,
		align = Enum.TextXAlignment.Left,
	})
	visual.TextTransparency = 0.25
	visual.ZIndex = 24

	local buy = UiKit.button(row, {
		name = "Buy",
		text = "BUY",
		color = "Green",
		position = UDim2.new(1, -16, 0.5, 0),
		anchorPoint = { 1, 0.5 },
		sizePx = { 168, 68 },
		size = 24,
		zIndex = 25,
	})

	return { row = row, title = title, blurb = blurb, tier = tier, buy = buy }
end

return UiKit
