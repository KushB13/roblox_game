-- Main menu window, top bar and pop-up messages.
local UserInputService = game:GetService("UserInputService")
local Levels = require(game:GetService("ReplicatedStorage").Shared.Levels)
local Kit = require(script.Parent.Kit)
local State = require(script.Parent.Parent.State)
local Sounds = require(script.Parent.Parent.Sounds)
local C = Kit.color

local PAGES = {
	{ "Play", "Play" }, { "Garage", "Robot Garage" }, { "Upgrades", "Upgrades" }, { "Elements", "Element Lab" },
	{ "Crafting", "Compound Crafting" }, { "Arena", "Battle Arena" }, { "Repair", "Repair Station" }, { "Settings", "Settings" },
}

local Menu = {}

function Menu.start()
	local gui, onResize = Kit.screen("ForgeMenu", 10)
	local current, refreshPage = nil, nil

	-- Top bar, visible in the hub
	local bar = Kit.make("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 10), Size = UDim2.fromOffset(520, 46), Visible = false, Parent = gui }, { Kit.list(10, true) })
	local menuButton = Kit.button("Menu", "primary", { Size = UDim2.fromOffset(110, 46), TextSize = 18, Parent = bar })
	local scrapBox = Kit.panel({ Size = UDim2.fromOffset(200, 46), LayoutOrder = 2, Parent = bar })
	local scrapText = Kit.label("", 19, C.forge, { Font = Kit.bold, Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, Parent = scrapBox })
	local levelBox = Kit.panel({ Size = UDim2.fromOffset(190, 46), LayoutOrder = 3, Parent = bar })
	local levelText = Kit.label("", 16, C.text, { Font = Kit.bold, Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, Parent = levelBox })

	-- Window. The full-screen Modal button frees the mouse in first person.
	local shade = Kit.make("TextButton", { Text = "", AutoButtonColor = false, Modal = true, BackgroundColor3 = C.ink, BackgroundTransparency = 0.35, Size = UDim2.fromScale(4, 4), Position = UDim2.fromScale(-1, -1), Visible = false, Parent = gui })
	local window = Kit.make("Frame", { Active = true, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), BackgroundColor3 = C.ink, Visible = false, ZIndex = 2, Parent = gui }, { Kit.corner(12), Kit.stroke(C.line), Kit.pad(16) })
	local nav = Kit.make("Frame", { BackgroundTransparency = 1, Size = UDim2.new(0, 178, 1, 0), Parent = window })
	Kit.label("ROBOT FORGE", 16, C.forge, { Font = Kit.heading, Size = UDim2.new(1, 0, 0, 32), Parent = nav })
	local navList = Kit.make("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 42), Size = UDim2.new(1, 0, 1, -42), Parent = nav }, { Kit.list(6) })
	local title = Kit.label("", 24, C.text, { Font = Kit.bold, Position = UDim2.fromOffset(196, 0), Size = UDim2.new(1, -460, 0, 36), Parent = window })
	local wallet = Kit.label("", 18, C.forge, { Font = Kit.bold, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -60, 0, 0), Size = UDim2.fromOffset(200, 36), TextXAlignment = Enum.TextXAlignment.Right, Parent = window })
	local close = Kit.button("X", "plain", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.fromOffset(44, 36), Parent = window })
	local body = Kit.make("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(196, 48), Size = UDim2.new(1, -196, 1, -48), Parent = window })

	onResize(function(view: Vector2)
		window.Size = UDim2.fromOffset(math.min(1130, view.X - 24), math.min(630, view.Y - 24))
	end)

	local navButtons, pageFrames = {}, {}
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
		shade.Visible, window.Visible, bar.Visible = true, true, false
		if current ~= name then
			if current then
				pageFrames[current]:Destroy()
				pageFrames[current] = nil
			end
			current = name
			local frame = Kit.make("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = body })
			pageFrames[name] = frame
			refreshPage = require(script.Parent.Pages:WaitForChild(name))(frame, ctx)
		end
		for id, button in navButtons do
			button.BackgroundColor3 = if id == name then C.forge else C.panel
			button.TextColor3 = if id == name then C.ink else C.text
		end
		for _, entry in PAGES do
			if entry[1] == name then
				title.Text = entry[2]
			end
		end
		redraw()
	end

	function Menu.close()
		shade.Visible, window.Visible = false, false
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
		local toast = Kit.panel({ Size = UDim2.new(1, 0, 0, 44), BackgroundColor3 = C.raised, Parent = toasts }, { Kit.stroke(if good == false then C.bad else C.good) })
		Kit.label(text, 16, C.text, { Size = UDim2.new(1, -20, 1, 0), Position = UDim2.fromOffset(10, 0), TextXAlignment = Enum.TextXAlignment.Center, Parent = toast })
		task.delay(3, function()
			toast:Destroy()
		end)
	end

	State.onChange(function()
		if not window.Visible then
			bar.Visible = State.battle == nil and State.profile ~= nil
		end
		redraw()
	end)
end

return Menu
