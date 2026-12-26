-- Main menu window, top bar and pop-up messages.
local UserInputService = game:GetService("UserInputService")
local Levels = require(game:GetService("ReplicatedStorage").Shared.Levels)
local Kit = require(script.Parent.Kit)
local State = require(script.Parent.Parent.State)
local Sounds = require(script.Parent.Parent.Sounds)
local Showcase = require(script.Parent.Parent.Showcase)
local C = Kit.color

local PAGES = {
	{ "Play", "Play" }, { "Garage", "Robot Garage" }, { "Upgrades", "Upgrades" }, { "Elements", "Element Lab" },
	{ "Crafting", "Compound Crafting" }, { "Arena", "Battle Arena" }, { "Repair", "Repair Station" }, { "Settings", "Settings" },
}

-- These pages show the real robot in its hangar beside a narrower window.
local BESIDE_ROBOT = { { "Garage", "Parts" }, { "Upgrades", "Upgrades" }, { "Repair", "Repair" } }
local beside = { Garage = true, Upgrades = true, Repair = true }
local SIDE_WIDTH = 660

local Menu = {}

function Menu.start()
	local gui, onResize = Kit.screen("ForgeMenu", 10)
	local current, refreshPage = nil, nil

	-- Top bar, visible in the hub
	local bar = Kit.make("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 10), Size = UDim2.fromOffset(520, 46), Visible = false, Parent = gui }, { Kit.list(10, true) })
	local menuButton = Kit.button("Menu", "primary", { Size = UDim2.fromOffset(110, 46), TextSize = 18, Parent = bar })
	local scrapBox = Kit.panel({ Size = UDim2.fromOffset(200, 46), LayoutOrder = 2, Parent = bar })
	local scrapText = Kit.label("", 19, C.gold, { Font = Kit.bold, Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, Parent = scrapBox }, true)
	Kit.stroke(C.ink, 3).Parent = scrapBox
	local levelBox = Kit.panel({ Size = UDim2.fromOffset(190, 46), LayoutOrder = 3, Parent = bar })
	local levelText = Kit.label("", 16, C.text, { Font = Kit.bold, Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, Parent = levelBox }, true)
	Kit.stroke(C.ink, 3).Parent = levelBox

	-- Window. The full-screen Modal button frees the mouse in first person.
	local shade = Kit.make("TextButton", { Text = "", AutoButtonColor = false, Modal = true, BackgroundColor3 = C.ink, BackgroundTransparency = 0.35, Size = UDim2.fromScale(4, 4), Position = UDim2.fromScale(-1, -1), Visible = false, Parent = gui })
	-- Left of the window when the robot is on show: page tabs, extras, and dragging to turn it
	local side = Kit.make("TextButton", { Text = "", AutoButtonColor = false, Modal = true, BackgroundTransparency = 1, Visible = false, ZIndex = 2, Parent = gui })
	local sideTabs = Kit.make("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(18, 18), Size = UDim2.new(1, -36, 0, 50), Parent = side }, { Kit.list(10, true) })
	local extras = Kit.make("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(18, 78), Size = UDim2.new(1, -36, 1, -96), Parent = side })
	local window = Kit.window({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Visible = false, ZIndex = 2, Parent = gui })
	local nav = Kit.make("Frame", { BackgroundTransparency = 1, Size = UDim2.new(0, 178, 1, 0), Parent = window })
	Kit.label("ROBOT FORGE", 24, C.gold, { Font = Kit.heading, Size = UDim2.new(1, 0, 0, 34), Parent = nav }, true)
	local navList = Kit.make("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 42), Size = UDim2.new(1, 0, 1, -42), Parent = nav }, { Kit.list(6) })
	local title = Kit.label("", 28, C.text, { Font = Kit.bold, Position = UDim2.fromOffset(196, 0), Size = UDim2.new(1, -460, 0, 36), Parent = window }, true)
	local wallet = Kit.label("", 20, C.gold, { Font = Kit.bold, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -60, 0, 0), Size = UDim2.fromOffset(200, 36), TextXAlignment = Enum.TextXAlignment.Right, Parent = window }, true)
	local close = Kit.button("X", "danger", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.fromOffset(44, 38), Parent = window })
	local body = Kit.make("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(196, 48), Size = UDim2.new(1, -196, 1, -48), Parent = window })

	local canvas, showing = Vector2.new(1180, 680), false
	local function layout()
		local width = if showing then SIDE_WIDTH else math.min(1130, canvas.X - 24)
		window.Size = UDim2.fromOffset(width, math.min(if showing then 660 else 630, canvas.Y - 24))
		window.AnchorPoint = Vector2.new(if showing then 1 else 0.5, 0.5)
		window.Position = if showing then UDim2.new(1, -14, 0.5, 0) else UDim2.fromScale(0.5, 0.5)
		side.Size = UDim2.new(1, -SIDE_WIDTH - 14, 1, 0)
		local left = if showing then 0 else 196
		nav.Visible, side.Visible = not showing, showing
		title.Position, title.Size = UDim2.fromOffset(left, 0), UDim2.new(1, -left - 264, 0, 36)
		body.Position, body.Size = UDim2.fromOffset(left, 48), UDim2.new(1, -left, 1, -48)
	end
	onResize(function(view: Vector2)
		canvas = view
		layout()
	end)

	local dragging, lastX = false, 0
	side.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging, lastX = true, input.Position.X
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			Showcase.drag(input.Position.X - lastX)
			lastX = input.Position.X
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end)

	local navButtons, sideButtons, pageFrames = {}, {}, {}
	local ctx = {}

	local function redraw()
		local p = State.profile
		if not p then
			return
		end
		scrapText.Text = `{math.floor(p.scrap)} Scrap`
		wallet.Text = scrapText.Text
		levelText.Text = `Pilot level {(Levels.fromXP(p.xp))}`
		if current and refreshPage then
			refreshPage(p)
		end
	end

	function ctx.open(name: string)
		if State.battle or not State.profile then
			return
		end
		if current ~= name or not window.Visible then
			showing = beside[name] == true and Showcase.open(1 - (SIDE_WIDTH + 14) / canvas.X)
			if not showing then
				Showcase.close()
			end
			layout()
		end
		-- Pages may put extra panels beside the robot.
		ctx.side = if showing then extras else nil
		shade.Visible, window.Visible, bar.Visible = not showing, true, false
		if current ~= name then
			if current then
				pageFrames[current]:Destroy()
				pageFrames[current] = nil
				Kit.clear(extras)
			end
			current = name
			local frame = Kit.make("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = body })
			pageFrames[name] = frame
			refreshPage = require(script.Parent.Pages:WaitForChild(name))(frame, ctx)
		end
		for id, button in navButtons do
			button.BackgroundColor3 = if id == name then C.forge else C.panel
		end
		for id, button in sideButtons do
			button.BackgroundColor3 = if id == name then C.forge else C.panel
		end
		for _, entry in PAGES do
			if entry[1] == name then
				title.Text = entry[2]
			end
		end
		redraw()
	end

	function Menu.close()
		shade.Visible, window.Visible, side.Visible = false, false, false
		Kit.clear(extras)
		Showcase.close()
		bar.Visible = State.battle == nil and State.profile ~= nil
		if current then
			pageFrames[current]:Destroy()
			pageFrames[current] = nil
			current, refreshPage = nil, nil
		end
	end

	function ctx.queue(join: boolean)
		local ok = State.act(if join then "joinQueue" else "leaveQueue")
		if ok then
			State.queued = join
			redraw()
		end
	end

	Menu.open = ctx.open
	Menu.isOpen = function()
		return window.Visible
	end

	for i, entry in PAGES do
		navButtons[entry[1]] = Kit.button(entry[2], "plain", { LayoutOrder = i, Size = UDim2.new(1, 0, 0, 46), TextSize = 15, BackgroundColor3 = C.panel, Parent = navList }, function()
			ctx.open(entry[1])
		end)
	end
	for i, entry in BESIDE_ROBOT do
		sideButtons[entry[1]] = Kit.button(entry[2], "plain", { LayoutOrder = i, Size = UDim2.fromOffset(132, 50), TextSize = 19, Parent = sideTabs }, function()
			ctx.open(entry[1])
		end)
	end
	function Menu.hideBar()
		bar.Visible = false
	end
	function Menu.showBar()
		bar.Visible = State.battle == nil and State.profile ~= nil and not window.Visible
	end
	menuButton.Activated:Connect(function()
		ctx.open("Play")
	end)
	close.Activated:Connect(function()
		Menu.close()
	end)
	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and (input.KeyCode == Enum.KeyCode.M or input.KeyCode == Enum.KeyCode.ButtonSelect) then
			if window.Visible then
				Menu.close()
			else
				ctx.open("Play")
			end
		end
	end)

	-- Pop-up messages
	local toastGui = Kit.screen("ForgeToasts", 30)
	local toasts = Kit.make("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -150), Size = UDim2.fromOffset(460, 180), Parent = toastGui }, { Kit.list(6) })
	toasts:FindFirstChildOfClass("UIListLayout").VerticalAlignment = Enum.VerticalAlignment.Bottom
	State.notify = function(text: string, good: boolean?)
		local live = 0
		for _, old in toasts:GetChildren() do
			live += if old:IsA("Frame") then 1 else 0
		end
		if live >= 3 then
			local oldest = toasts:FindFirstChildOfClass("Frame")
			if oldest then
				oldest:Destroy()
			end
		end
		Sounds.play(if good == false then "bad" else "good")
		local toast = Kit.panel({ Size = UDim2.new(1, 0, 0, 44), BackgroundColor3 = if good == false then Color3.fromRGB(214, 66, 62) else Color3.fromRGB(56, 172, 66), Parent = toasts }, { Kit.stroke(C.ink, 3) })
		Kit.label(text, 16, C.text, { Size = UDim2.new(1, -20, 1, 0), Position = UDim2.fromOffset(10, 0), TextXAlignment = Enum.TextXAlignment.Center, Font = Kit.bold, Parent = toast })
		task.delay(3, function()
			toast:Destroy()
		end)
	end

	State.onChange(function()
		if not window.Visible and not Showcase.active then
			Menu.showBar()
		end
		redraw()
	end)
end

return Menu
