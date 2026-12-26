-- Small touches that make the world feel alive. All of it runs only on this screen.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Showcase = require(script.Parent.Showcase)
local State = require(script.Parent.State)

local World = {}
local cheerUntil = 0
local fans = {}

-- The crowd jumps harder for a while after something exciting.
function World.cheer(seconds: number)
	cheerUntil = math.max(cheerUntil, os.clock() + seconds)
end

local function marker()
	local gui = Instance.new("BillboardGui")
	gui.Name = "RobotMarker"
	gui.Size = UDim2.fromOffset(240, 84)
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.MaxDistance = 700
	gui.ResetOnSpawn = false
	for i, text in { "YOUR ROBOT", "▼" } do
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Position = UDim2.fromScale(0, (i - 1) * 0.5)
		label.Size = UDim2.fromScale(1, 0.5)
		label.Font = Enum.Font.FredokaOne
		label.TextSize = 30
		label.TextColor3 = if i == 1 then Color3.new(1, 1, 1) else Color3.fromRGB(255, 206, 64)
		label.Text = text
		local stroke = Instance.new("UIStroke")
		stroke.Color = Color3.fromRGB(30, 38, 66)
		stroke.Thickness = 3
		stroke.Parent = label
		label.Parent = gui
	end
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	return gui
end

function World.start()
	local function addFan(fan)
		fans[fan] = { seed = math.random() * 6, last = false }
	end
	CollectionService:GetInstanceAddedSignal("Fan"):Connect(addFan)
	CollectionService:GetInstanceRemovedSignal("Fan"):Connect(function(fan)
		fans[fan] = nil
	end)
	for _, fan in CollectionService:GetTagged("Fan") do
		addFan(fan)
	end

	local arrow = marker()
	local fanClock = 0
	RunService.Heartbeat:Connect(function(dt)
		local now = os.clock()
		local eye = workspace.CurrentCamera.CFrame.Position

		-- Arrow over the player's own robot until they get in
		local robot = if State.mode == "avatar" and not Showcase.active then Showcase.robot() else nil
		arrow.Enabled = robot ~= nil
		if robot then
			local scale = robot:GetAttribute("Scale") or 1
			arrow.Adornee = robot.PrimaryPart
			arrow.StudsOffsetWorldSpace = Vector3.new(0, (6.2 + math.sin(now * 3) * 0.25) * scale, 0)
		end

		for _, thing in CollectionService:GetTagged("Spin") do
			local pivot = thing:GetPivot()
			if (pivot.Position - eye).Magnitude < 320 then
				thing:PivotTo(pivot * CFrame.Angles(0, dt * (thing:GetAttribute("Speed") or 1), 0))
			end
		end

		-- The crowd moves at 20 steps a second, which is plenty for something this small.
		fanClock += dt
		if fanClock < 0.05 or not State.battle then
			return
		end
		fanClock = 0
		local excited = now < cheerUntil
		for fan, info in fans do
			local base = fan:GetAttribute("Home")
			if not base or (base.Position - eye).Magnitude > 260 then
				continue
			end
			local wave = math.sin(now * (if excited then 11 else 3) + info.seed)
			local hop = math.max(0, wave) * (if excited then 1.1 else 0.22)
			fan:PivotTo(base * CFrame.new(0, 0.75 + hop, 0) * CFrame.Angles(0, 0, wave * 0.08))
		end
	end)
end

return World
