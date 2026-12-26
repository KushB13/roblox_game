-- Small touches that make the world feel alive. All of it runs only on this screen.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Showcase = require(script.Parent.Showcase)
local State = require(script.Parent.State)

local Scenery = require(script.Parent.Scenery)

local World = {}
local cheerUntil = 0
local stands = {} -- [stand] = { parts, homes, seeds }

local SHIRTS = { "ec4a42", "409eff", "ffc834", "62cc5c", "9e62f6", "ff8c2c", "ff7ab2", "f6f6f0", "2eccc4" }
local SKIN = { "ffd6b2", "e0ac80", "a8704c", "704a34" }

-- Fills one row of the stadium with people. They exist only on this screen.
local function seatCrowd(stand: BasePart)
	local seats, width = stand:GetAttribute("Seats"), stand:GetAttribute("Width")
	if not seats or stands[stand] then
		return
	end
	local rng = Random.new(stand:GetAttribute("Seed"))
	local crowd = { parts = {}, homes = {}, seeds = {} }
	stands[stand] = crowd
	local folder = Instance.new("Folder")
	folder.Name = "Crowd"
	folder.Parent = stand
	for k = 1, seats do
		if rng:NextNumber() < 0.86 then
			local shirt, skin = Color3.fromHex(SHIRTS[rng:NextInteger(1, #SHIRTS)]), Color3.fromHex(SKIN[rng:NextInteger(1, #SKIN)])
			local x = (k - (seats + 1) / 2) * (width / seats) + rng:NextNumber(-0.7, 0.7)
			local seed = rng:NextNumber(0, 6)
			local home = stand.CFrame * CFrame.new(x, 1.5, 0) * CFrame.Angles(0, math.pi, 0)
			local entries = Scenery.prop("fan", 1, shirt, skin)
			if not stand.Parent then
				return
			end
			local part: BasePart
			if entries then
				part = Scenery.finish(entries[1], 1)
				home *= CFrame.new(entries[1].centre)
			else
				part = Instance.new("Part")
				part.Size, part.Color = Vector3.new(1.3, 2.2, 0.8), shirt
				part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery = true, false, false, false
				home *= CFrame.new(0, 1.1, 0)
			end
			part.Name = "Fan"
			part.CastShadow = false
			part.CFrame = home
			part.Parent = folder
			table.insert(crowd.parts, part)
			table.insert(crowd.homes, home)
			table.insert(crowd.seeds, seed)
		end
	end
end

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
	CollectionService:GetInstanceAddedSignal("Stand"):Connect(function(stand)
		task.defer(seatCrowd, stand)
	end)
	CollectionService:GetInstanceRemovedSignal("Stand"):Connect(function(stand)
		stands[stand] = nil
	end)
	for _, stand in CollectionService:GetTagged("Stand") do
		task.spawn(seatCrowd, stand)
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
		if fanClock < 0.05 or not State.battle or (State.profile and State.profile.settings.fast) then
			return
		end
		fanClock = 0
		local excited = now < cheerUntil
		for stand, crowd in stands do
			if not stand.Parent then
				stands[stand] = nil
				continue
			end
			if (stand.Position - eye).Magnitude > 240 then
				continue
			end
			local frames = table.create(#crowd.parts)
			for i, home in crowd.homes do
				local wave = math.sin(now * (if excited then 11 else 3) + crowd.seeds[i])
				local hop = math.max(0, wave) * (if excited then 1.1 else 0.22)
				frames[i] = home * CFrame.new(0, hop, 0) * CFrame.Angles(0, 0, wave * 0.08)
			end
			workspace:BulkMoveTo(crowd.parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end)
end

return World
