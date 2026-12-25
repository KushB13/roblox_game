-- Theme and small building blocks shared by every screen.
local TweenService = game:GetService("TweenService")
local Players = game:GetService("Players")
local Sounds = require(script.Parent.Parent.Sounds)
local Config = require(game:GetService("ReplicatedStorage").Shared.Config)

local Kit = {}

local rgb = Color3.fromRGB
Kit.color = {
	ink = rgb(14, 16, 21),
	panel = rgb(24, 27, 35),
	raised = rgb(35, 39, 50),
	line = rgb(62, 68, 84),
	text = rgb(236, 239, 244),
	muted = rgb(156, 164, 180),
	forge = rgb(255, 128, 44),
	good = rgb(112, 222, 136),
	bad = rgb(255, 92, 92),
	energy = rgb(84, 214, 255),
}
Kit.heading = Enum.Font.Michroma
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
function Kit.label(text: string, textSize: number, tint: Color3?, props): TextLabel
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
	return label
end

function Kit.panel(props, children): Frame
	local frame = make("Frame", { BackgroundColor3 = Kit.color.panel }, { Kit.corner(8) })
	for _, child in children or {} do
		child.Parent = frame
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
		ScrollBarImageColor3 = Kit.color.line,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
	}, { layout, make("UIPadding", { PaddingRight = UDim.new(0, 10), PaddingTop = UDim.new(0, 2), PaddingLeft = UDim.new(0, 2), PaddingBottom = UDim.new(0, 8) }) })
	for key, value in props do
		(frame :: any)[key] = value
	end
	return frame
end

-- style: "primary", "plain", "danger" or "off"
function Kit.button(text: string, style: string, props, onClick): TextButton
	local c = Kit.color
	local fill = if style == "primary" then c.forge elseif style == "danger" then rgb(120, 42, 46) else c.raised
	local button = make("TextButton", {
		AutoButtonColor = style ~= "off",
		BackgroundColor3 = fill,
		Font = Kit.bold,
		Text = text,
		TextSize = 16,
		TextWrapped = true,
		TextColor3 = if style == "primary" then c.ink elseif style == "off" then c.muted else c.text,
		Size = UDim2.fromOffset(150, 44),
	}, { Kit.corner(6) })
	if style == "plain" then
		Kit.stroke(c.line).Parent = button
	end
	for key, value in props or {} do
		(button :: any)[key] = value
	end
	button.Activated:Connect(function()
		Sounds.play(if style == "off" then "bad" else "click")
		if onClick then
			onClick()
		end
	end)
	return button
end

-- Progress bar. Returns the frame and a setter: set(fraction, text?)
function Kit.bar(tint: Color3, props)
	local fill = make("Frame", { BackgroundColor3 = tint, Size = UDim2.fromScale(0, 1) }, { Kit.corner(4) })
	local text = Kit.label("", 14, Kit.color.text, { Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, Font = Kit.bold, ZIndex = 3, TextStrokeTransparency = 0.5 })
	local frame = make("Frame", { BackgroundColor3 = Kit.color.ink, Size = UDim2.new(1, 0, 0, 18) }, { Kit.corner(4), fill, text })
	for key, value in props or {} do
		(frame :: any)[key] = value
	end
	return frame, function(fraction: number, caption: string?)
		fill.Size = UDim2.fromScale(math.clamp(fraction, 0, 1), 1)
		text.Text = caption or ""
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
	return gui, function(f)
		table.insert(onResize, f)
		resize()
	end
end

return Kit
