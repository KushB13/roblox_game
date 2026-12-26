-- Theme and small building blocks shared by every screen.
local TweenService = game:GetService("TweenService")
local Players = game:GetService("Players")
local Sounds = require(script.Parent.Parent.Sounds)
local Config = require(game:GetService("ReplicatedStorage").Shared.Config)

local Kit = {}

local rgb = Color3.fromRGB
Kit.color = {
	ink = rgb(24, 32, 64),
	window = rgb(58, 104, 214),
	panel = rgb(38, 72, 162),
	raised = rgb(74, 126, 240),
	line = rgb(104, 152, 250),
	text = rgb(255, 255, 255),
	muted = rgb(198, 216, 255),
	forge = rgb(255, 162, 38),
	gold = rgb(255, 214, 74),
	good = rgb(126, 240, 116),
	bad = rgb(255, 128, 120),
	energy = rgb(116, 232, 255),
}
Kit.heading = Enum.Font.FredokaOne
Kit.body = Enum.Font.GothamMedium
Kit.bold = Enum.Font.FredokaOne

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

-- Soft top-to-bottom shading that makes flat colours look moulded.
local function shading()
	return make("UIGradient", { Rotation = 90, Color = ColorSequence.new(rgb(255, 255, 255), rgb(206, 212, 232)) })
end

function Kit.panel(props, children): Frame
	local frame = make("Frame", { BackgroundColor3 = Kit.color.panel }, { Kit.corner(14) })
	for _, child in children or {} do
		child.Parent = frame
	end
	for key, value in props do
		(frame :: any)[key] = value
	end
	return frame
end

-- The big framed box that menus live in.
function Kit.window(props): Frame
	local frame = make("Frame", { Active = true, BackgroundColor3 = Kit.color.window }, { Kit.corner(24), Kit.stroke(Kit.color.ink, 5), Kit.pad(20), shading() })
	for key, value in props do
		(frame :: any)[key] = value
	end
	return frame
end

function Kit.scroller(props, layout: Instance): ScrollingFrame
	local frame = make("ScrollingFrame", {
		BackgroundTransparency = 1,
		ScrollBarThickness = 8,
		ScrollBarImageColor3 = Kit.color.text,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
	}, { layout, make("UIPadding", { PaddingRight = UDim.new(0, 10), PaddingTop = UDim.new(0, 2), PaddingLeft = UDim.new(0, 2), PaddingBottom = UDim.new(0, 8) }) })
	for key, value in props do
		(frame :: any)[key] = value
	end
	return frame
end

local FILLS = { primary = rgb(74, 200, 72), blue = rgb(48, 164, 255), plain = rgb(74, 126, 240), danger = rgb(240, 78, 72), off = rgb(116, 128, 160) }

-- style: "primary", "blue", "plain", "danger" or "off"
function Kit.button(text: string, style: string, props, onClick): TextButton
	local squash = make("UIScale", {})
	local button = make("TextButton", {
		AutoButtonColor = style ~= "off",
		BackgroundColor3 = FILLS[style],
		Font = Kit.bold,
		Text = text,
		TextSize = 17,
		TextWrapped = true,
		TextColor3 = if style == "off" then rgb(214, 220, 236) else Kit.color.text,
		Size = UDim2.fromOffset(150, 44),
	}, { Kit.stroke(Kit.color.ink, 3), Kit.corner(12), Kit.outline(1.6), shading(), squash })
	for key, value in props or {} do
		(button :: any)[key] = value
	end
	button.MouseButton1Down:Connect(function()
		Kit.tween(squash, 0.06, { Scale = 0.94 })
	end)
	local function release()
		Kit.tween(squash, 0.12, { Scale = 1 })
	end
	button.MouseButton1Up:Connect(release)
	button.MouseLeave:Connect(release)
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
	local fill = make("Frame", { BackgroundColor3 = tint, Size = UDim2.fromScale(0, 1) }, { Kit.corner(9), shading() })
	local text = Kit.label("", 14, Kit.color.text, { Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, Font = Kit.bold, ZIndex = 3 })
	Kit.outline(1.6).Parent = text
	local frame = make("Frame", { BackgroundColor3 = Kit.color.ink, Size = UDim2.new(1, 0, 0, 18) }, { Kit.corner(9), Kit.stroke(Kit.color.ink, 2), fill, text })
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
