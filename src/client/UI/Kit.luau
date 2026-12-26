-- Theme and small building blocks shared by every screen.
local TweenService = game:GetService("TweenService")
local Players = game:GetService("Players")
local Icons = require(script.Parent.Icons)
local Sounds = require(script.Parent.Parent.Sounds)
local Config = require(game:GetService("ReplicatedStorage").Shared.Config)

local Kit = {}

local rgb = Color3.fromRGB
Kit.color = {
	ink = rgb(11, 13, 18),
	window = rgb(24, 28, 36),
	panel = rgb(36, 42, 53),
	raised = rgb(52, 60, 75),
	line = rgb(74, 85, 105),
	text = rgb(243, 246, 250),
	muted = rgb(168, 180, 199),
	forge = rgb(255, 128, 32),
	gold = rgb(255, 200, 78),
	good = rgb(98, 220, 134),
	bad = rgb(255, 104, 94),
	energy = rgb(84, 212, 255),
}
Kit.heading = Enum.Font.Oswald
Kit.body = Enum.Font.GothamMedium
Kit.bold = Enum.Font.GothamBold

function Kit.rarity(name: string): Color3
	local c = Config.RarityColors[name]
	return rgb(c[1], c[2], c[3])
end

function Kit.tint(c): Color3
	return rgb(c[1], c[2], c[3])
end

function Kit.make(class: string, props, children): any
	local x: any = Instance.new(class :: any)
	if x:IsA("GuiObject") then
		x.BorderSizePixel = 0
	end
	local parent = props.Parent
	for key, value in props do
		if key ~= "Parent" then
			x[key] = value
		end
	end
	for _, child in children or {} do
		child.Parent = x
	end
	if parent then
		x.Parent = parent
	end
	return x
end
local make = Kit.make

function Kit.corner(radius: number)
	return make("UICorner", { CornerRadius = UDim.new(0, radius) })
end
function Kit.stroke(tint: Color3, thickness: number?)
	return make("UIStroke", { Color = tint, Thickness = thickness or 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
end
function Kit.pad(n: number)
	return make("UIPadding", { PaddingTop = UDim.new(0, n), PaddingBottom = UDim.new(0, n), PaddingLeft = UDim.new(0, n), PaddingRight = UDim.new(0, n) })
end
function Kit.list(gap: number, horizontal: boolean?, wraps: boolean?)
	return make("UIListLayout", {
		Padding = UDim.new(0, gap),
		SortOrder = Enum.SortOrder.LayoutOrder,
		FillDirection = if horizontal then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical,
		Wraps = wraps or false,
	})
end
function Kit.grid(width: number, height: number, gap: number)
	return make("UIGridLayout", { CellSize = UDim2.fromOffset(width, height), CellPadding = UDim2.fromOffset(gap, gap), SortOrder = Enum.SortOrder.LayoutOrder })
end

-- opts: size, font, text, color, align ("left"/"center"/"right"), wrap, and any TextLabel property in `props`
function Kit.label(text: string, textSize: number, tint: Color3?, props, outlined: boolean?): TextLabel
	local label = make("TextLabel", {
		BackgroundTransparency = 1,
		Font = Kit.body,
		Text = text,
		TextSize = textSize,
		TextColor3 = tint or Kit.color.text,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextWrapped = true,
		Size = UDim2.new(1, 0, 0, textSize + 8),
	})
	for key, value in props or {} do
		label[key] = value
	end
	if outlined then
		Kit.outline().Parent = label
	end
	return label
end

-- Text outline, for anything that sits on a bright or busy background.
function Kit.outline(thickness: number?)
	return make("UIStroke", { Name = "Outline", Color = Kit.color.ink, Thickness = thickness or 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual })
end

-- Brushed-metal shading: a lit top edge falling into shadow.
local function shading()
	return make("UIGradient", { Rotation = 90, Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, rgb(255, 255, 255)), ColorSequenceKeypoint.new(0.5, rgb(228, 231, 238)), ColorSequenceKeypoint.new(1, rgb(188, 194, 206)),
	}) })
end

-- A thin edge that is bright on top and dark below, like a machined plate.
local function edge(tint: Color3, thickness: number)
	local line = Kit.stroke(tint, thickness)
	make("UIGradient", { Rotation = 90, Color = ColorSequence.new(rgb(255, 255, 255), rgb(120, 126, 138)), Parent = line })
	return line
end

-- Black and orange warning stripes.
function Kit.hazard(props): Frame
	local keys, stripes = {}, 9
	for i = 0, stripes - 1 do
		local tint = if i % 2 == 0 then Kit.color.forge else Kit.color.ink
		table.insert(keys, ColorSequenceKeypoint.new(if i == 0 then 0 else i / stripes + 0.002, tint))
		table.insert(keys, ColorSequenceKeypoint.new((i + 1) / stripes, tint))
	end
	local strip = make("Frame", { Name = "Hazard", BackgroundColor3 = rgb(255, 255, 255), Size = UDim2.fromOffset(126, 7) }, { Kit.corner(2), make("UIGradient", { Rotation = 20, Color = ColorSequence.new(keys) }) })
	for key, value in props or {} do
		(strip :: any)[key] = value
	end
	return strip
end

function Kit.panel(props, children): Frame
	local frame = make("Frame", { BackgroundColor3 = Kit.color.panel }, { Kit.corner(8), edge(Kit.color.line, 1), shading() })
	for _, child in children or {} do
		child.Parent = frame
	end
	for key, value in props do
		(frame :: any)[key] = value
	end
	return frame
end

-- The big framed plate that menus live in, held on with four bolts.
function Kit.window(props): Frame
	local frame = make("Frame", { Active = true, BackgroundColor3 = Kit.color.window }, { Kit.corner(12), edge(Kit.color.line, 3), Kit.pad(20), shading() })
	for _, x in { 0, 1 } do
		for _, y in { 0, 1 } do
			local bolt = make("Frame", {
				Name = "Bolt", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(x, x * 20 - 10, y, y * 20 - 10), Size = UDim2.fromOffset(9, 9), BackgroundColor3 = Kit.color.line, Parent = frame,
			}, { Kit.corner(5), Kit.stroke(Kit.color.ink, 1) })
			make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(6, 1), Rotation = 35 + x * 50 + y * 25, BackgroundColor3 = Kit.color.ink, Parent = bolt })
		end
	end
	for key, value in props do
		(frame :: any)[key] = value
	end
	return frame
end

function Kit.scroller(props, layout: Instance): ScrollingFrame
	local frame = make("ScrollingFrame", {
		BackgroundTransparency = 1,
		ScrollBarThickness = 6,
		ScrollBarImageColor3 = Kit.color.forge,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
	}, { layout, make("UIPadding", { PaddingRight = UDim.new(0, 10), PaddingTop = UDim.new(0, 2), PaddingLeft = UDim.new(0, 2), PaddingBottom = UDim.new(0, 8) }) })
	for key, value in props do
		(frame :: any)[key] = value
	end
	return frame
end

local FILLS = { primary = Kit.color.forge, blue = rgb(38, 104, 204), plain = Kit.color.raised, danger = rgb(196, 52, 46), off = rgb(38, 42, 51) }
local INKS = { primary = rgb(28, 14, 4), blue = Kit.color.text, plain = Kit.color.text, danger = Kit.color.text, off = rgb(132, 143, 162) }

-- The text colour that reads best on a button of this style.
function Kit.on(style: string): Color3
	return INKS[style]
end

-- Marks one button of a row as chosen.
function Kit.select(button: TextButton, chosen: boolean)
	local back = if chosen then FILLS.primary else Kit.color.panel
	button.BackgroundColor3 = back
	button.TextColor3 = if chosen then INKS.primary else Kit.color.text
	local icon = button:FindFirstChild("Icon")
	if icon then
		Icons.tint(icon, if chosen then INKS.primary else Kit.color.forge, back)
	end
end

-- style: "primary", "blue", "plain", "danger" or "off"
function Kit.button(text: string, style: string, props, onClick): TextButton
	local squash = make("UIScale", {})
	local button = make("TextButton", {
		AutoButtonColor = style ~= "off",
		BackgroundColor3 = FILLS[style],
		Font = Kit.bold,
		Text = text,
		TextSize = 16,
		TextWrapped = true,
		TextColor3 = INKS[style],
		Size = UDim2.fromOffset(150, 44),
	}, { edge(if style == "primary" then rgb(255, 196, 128) else Kit.color.line, 1.5), Kit.corner(7), shading(), squash })
	for key, value in props or {} do
		(button :: any)[key] = value
	end
	local function size(scale: number, seconds: number)
		return function()
			Kit.tween(squash, seconds, { Scale = scale })
		end
	end
	if style ~= "off" then
		button.MouseEnter:Connect(size(1.03, 0.1))
		button.MouseButton1Down:Connect(size(0.95, 0.05))
		button.MouseButton1Up:Connect(size(1, 0.12))
		button.MouseLeave:Connect(size(1, 0.12))
	end
	button.Activated:Connect(function()
		Sounds.play(if style == "off" then "bad" else "click")
		if onClick then
			onClick()
		end
	end)
	return button
end

-- A square button that shows only an icon.
function Kit.iconButton(icon: string, style: string, props, onClick): TextButton
	local button = Kit.button("", style, props, onClick)
	local size = math.floor(math.min(button.Size.X.Offset, button.Size.Y.Offset) * 0.46)
	Icons.new(icon, size, INKS[style], FILLS[style], { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Parent = button })
	return button
end

-- Progress bar. Returns the frame and a setter: set(fraction, text?). Losses leave a pale trail that drains away.
function Kit.bar(tint: Color3, props)
	local trail = make("Frame", { Name = "Trail", BackgroundColor3 = rgb(255, 236, 214), BackgroundTransparency = 0.25, Size = UDim2.fromScale(0, 1) }, { Kit.corner(4) })
	local fill = make("Frame", { Name = "Fill", BackgroundColor3 = tint, Size = UDim2.fromScale(0, 1), ZIndex = 2 }, { Kit.corner(4), shading() })
	local text = Kit.label("", 14, Kit.color.text, { Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, Font = Kit.bold, ZIndex = 3 })
	Kit.outline(1.5).Parent = text
	local frame = make("Frame", { BackgroundColor3 = Kit.color.ink, Size = UDim2.new(1, 0, 0, 18) }, { Kit.corner(4), Kit.stroke(Kit.color.line, 1), trail, fill, text })
	for key, value in props or {} do
		(frame :: any)[key] = value
	end
	local shown = 0
	return frame, function(fraction: number, caption: string?)
		fraction = math.clamp(fraction, 0, 1)
		text.Text = caption or ""
		if fraction ~= shown then
			local size = UDim2.fromScale(fraction, 1)
			Kit.tween(fill, 0.12, { Size = size })
			Kit.tween(trail, if fraction < shown then 0.7 else 0.05, { Size = size })
			shown = fraction
		end
	end
end

function Kit.clear(parent: Instance)
	for _, child in parent:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
end

function Kit.tween(x: Instance, seconds: number, goal)
	TweenService:Create(x, TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), goal):Play()
end

-- ScreenGui with one UIScale, so layouts are written once for a 1180x680 canvas.
function Kit.screen(name: string, order: number)
	local gui = make("ScreenGui", {
		Name = name,
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		DisplayOrder = order,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = Players.LocalPlayer:WaitForChild("PlayerGui"),
	})
	local scale = make("UIScale", { Parent = gui })
	local onResize = {}
	local function resize()
		local view = workspace.CurrentCamera.ViewportSize
		-- Never below 0.7: small phones get tighter layouts instead of unreadable text.
		scale.Scale = math.clamp(math.min(view.X / 1180, view.Y / 680), 0.7, 1.5)
		for _, f in onResize do
			f(view / scale.Scale)
		end
	end
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(resize)
	resize()
	return gui, function(f)
		table.insert(onResize, f)
		resize()
	end
end

return Kit
