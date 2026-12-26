-- What appears when you press your robot (climb in, improve, battle), plus the cockpit around you.
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage").Shared
local Stats = require(Shared.Stats)
local Parts = require(Shared.Parts)
local Kit = require(script.Parent.Kit)
local Icons = require(script.Parent.Icons)
local Menu = require(script.Parent.Menu)
local State = require(script.Parent.Parent.State)
local Showcase = require(script.Parent.Parent.Showcase)
local CameraController = require(script.Parent.Parent.CameraController)
local Sounds = require(script.Parent.Parent.Sounds)
local C = Kit.color

local RobotMenu = { opened = false }

function RobotMenu.start()
	local make = Kit.make
	local gui, onResize = Kit.screen("ForgeRobot", 8)

	---------------------------------------------------------------- choice card
	local catcher = make("TextButton", { Text = "", AutoButtonColor = false, Modal = true, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Visible = false, Parent = gui })
	local card = Kit.window({ AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -40, 0.5, 0), Size = UDim2.fromOffset(430, 500), Visible = false, Parent = gui })
	local name = Kit.label("", 30, C.text, { Font = Kit.heading, Size = UDim2.new(1, -56, 0, 36), Parent = card })
	local detail = Kit.label("", 16, C.muted, { Position = UDim2.fromOffset(0, 40), Size = UDim2.new(1, 0, 0, 24), Parent = card })
	local condition = Kit.label("", 15, C.bad, { Font = Kit.bold, Position = UDim2.fromOffset(0, 64), Size = UDim2.new(1, 0, 0, 22), Parent = card })
	local buttons = make("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 98), Size = UDim2.new(1, 0, 1, -98), Parent = card }, { Kit.list(14) })

	local function choice(order: number, icon: string, title: string, note: string, style: string, height: number, run)
		local button = Kit.button("", style, { LayoutOrder = order, Size = UDim2.new(1, 0, 0, height), Parent = buttons }, run)
		local ink, big = Kit.on(style), height > 90
		Icons.new(icon, if big then 44 else 32, ink, button.BackgroundColor3, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 46, 0.5, 0), Parent = button })
		Kit.label(title, if big then 27 else 22, ink, { Font = Kit.heading, Position = UDim2.fromOffset(92, if big then 14 else 10), Size = UDim2.new(1, -104, 0, 32), ZIndex = 3, Parent = button })
		Kit.label(note, 15, ink, { Position = UDim2.fromOffset(92, if big then 48 else 40), Size = UDim2.new(1, -104, 0, 40), TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 3, Parent = button })
	end

	function RobotMenu.close()
		card.Visible, catcher.Visible = false, false
		if not Menu.isOpen() then
			Showcase.close()
			Menu.showBar()
		end
	end

	-- A quick blackout hides the swap between bodies.
	local fade = make("Frame", { BackgroundColor3 = Color3.fromRGB(12, 16, 30), BackgroundTransparency = 1, Size = UDim2.fromScale(2, 2), Position = UDim2.fromScale(-0.5, -0.5), ZIndex = 50, Parent = gui })
	local function through(action: string)
		Kit.tween(fade, 0.2, { BackgroundTransparency = 0 })
		Sounds.play("hatch")
		task.wait(0.22)
		RobotMenu.close()
		local ok = State.act(action)
		if ok then
			Sounds.play("power")
		end
		task.wait(0.15)
		Kit.tween(fade, 0.5, { BackgroundTransparency = 1 })
	end

	choice(1, "Exit", "Play as robot", "Climb into the cockpit and stomp around the island.", "primary", 104, function()
		through("pilot")
	end)
	choice(2, "Garage", "Improve robot", "New parts, stronger upgrades, paint and repairs.", "blue", 104, function()
		RobotMenu.close()
		Menu.open("Garage")
	end)
	choice(3, "Arena", "Battle", "Win Scrap and unlock elements.", "danger", 78, function()
		RobotMenu.close()
		Menu.open("Arena")
	end)
	Kit.iconButton("Close", "danger", { Name = "Close", AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.fromOffset(42, 40), Parent = card }, RobotMenu.close)

	function RobotMenu.open()
		local p = State.profile
		if not p or State.battle or Menu.isOpen() or card.Visible or not Showcase.open(0.62) then
			return
		end
		name.Text = `{Players.LocalPlayer.DisplayName}'s robot`
		detail.Text = `Power {Stats.power(Stats.compute(p.equipped, p.parts, p.upgrades))}, armed with {Parts.byId[p.equipped.Weapon].name}`
		local worst = 100
		for slot, id in p.equipped do
			if slot ~= "Cosmetic" and p.parts[id] then
				worst = math.min(worst, p.parts[id].condition)
			end
		end
		condition.Text = if worst < 60 then "Some parts are worn out. Repair them soon!" else "Everything is in good shape."
		condition.TextColor3 = if worst < 60 then C.bad else C.good
		Menu.hideBar()
		catcher.Visible, card.Visible = true, true
		RobotMenu.opened = true
		Sounds.play("good")
	end

	-- Dragging anywhere outside the card turns the robot.
	local dragging, lastX = false, 0
	catcher.InputBegan:Connect(function(input)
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

	---------------------------------------------------------------- while driving
	local touch = UserInputService.TouchEnabled
	local drive = make("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 74), Size = UDim2.fromOffset(170, 120), Visible = false, Parent = gui }, { Kit.list(10) })
	local function leave()
		if State.mode == "robot" and not Menu.isOpen() then
			through("exitRobot")
		end
	end
	Kit.button(if touch then "Get out" else "Get out  [F]", "danger", { Size = UDim2.new(1, 0, 0, 48), Parent = drive }, leave)
	Kit.button(if touch then "Camera" else "Camera  [V]", "blue", { LayoutOrder = 2, Size = UDim2.new(1, 0, 0, 48), Parent = drive }, CameraController.toggle)
	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and (input.KeyCode == Enum.KeyCode.F or input.KeyCode == Enum.KeyCode.ButtonL1) then
			leave()
		end
	end)

	---------------------------------------------------------------- cockpit (first person, driving or fighting)
	local cockpitGui, onCockpitResize = Kit.screen("ForgeCockpit", 2)
	local cockpit = make("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ClipsDescendants = true, Visible = false, Parent = cockpitGui })
	local shell, rim, glow = Color3.fromRGB(26, 30, 38), Color3.fromRGB(74, 85, 105), C.energy
	local function strut(anchor: Vector2, position: UDim2, size: UDim2, rotation: number)
		local s = make("Frame", { AnchorPoint = anchor, Position = position, Size = size, Rotation = rotation, BackgroundColor3 = shell, Parent = cockpit }, { Kit.corner(8), Kit.stroke(rim, 3) })
		make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = if size.X.Offset > size.Y.Offset then UDim2.new(0.9, 0, 0, 4) else UDim2.new(0, 4, 0.9, 0), BackgroundColor3 = glow, BackgroundTransparency = 0.35, Parent = s })
	end
	strut(Vector2.new(0.5, 0.5), UDim2.new(0, 6, 0.5, 0), UDim2.fromOffset(56, 1100), 9)
	strut(Vector2.new(0.5, 0.5), UDim2.new(1, -6, 0.5, 0), UDim2.fromOffset(56, 1100), -9)
	strut(Vector2.new(0.5, 1), UDim2.new(0.5, 0, 0, 5), UDim2.fromOffset(2600, 40), 0)
	local dash = make("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 1, -30), Size = UDim2.new(0.8, 0, 0, 80), BackgroundColor3 = shell, Parent = cockpit }, { Kit.corner(24), Kit.stroke(rim, 4) })
	local readout = Kit.label("", 15, glow, { Font = Kit.bold, Size = UDim2.new(1, 0, 0, 28), TextXAlignment = Enum.TextXAlignment.Center, Parent = dash })
	onCockpitResize(function() end)
	onResize(function(view: Vector2)
		card.Size = UDim2.fromOffset(430, math.min(500, view.Y - 24))
	end)

	local HEADINGS = { "N", "NE", "E", "SE", "S", "SW", "W", "NW" }
	RunService.Heartbeat:Connect(function()
		local inside = CameraController.firstPerson and (State.mode == "robot" or State.battle ~= nil) and not Showcase.active
		cockpit.Visible = inside
		dash.Visible = State.battle == nil -- ability buttons live there in battle
		if inside then
			local character = Players.LocalPlayer.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root then
				local v = root.AssemblyLinearVelocity
				local look = workspace.CurrentCamera.CFrame.LookVector
				local heading = math.floor(math.atan2(look.X, -look.Z) / (math.pi / 4) + 0.5) % 8 + 1
				readout.Text = `SPEED {math.floor(Vector3.new(v.X, 0, v.Z).Magnitude + 0.5)}     HEADING {HEADINGS[heading]}`
			end
		end
	end)

	State.onChange(function()
		drive.Visible = State.mode == "robot" and not State.battle
	end)
end

return RobotMenu
