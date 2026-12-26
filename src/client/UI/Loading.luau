-- Title screen shown while this device builds the first robots and scenery. Press it to skip.
local TweenService = game:GetService("TweenService")
local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
local Baker = require(script.Parent.Parent.MeshBaker)
local Kit = require(script.Parent.Kit)
local C = Kit.color

local LONGEST = 9 -- seconds; anything left finishes behind the scenes

return function()
	local gui = Kit.screen("ForgeLoading", 100)
	local cover = Kit.make("TextButton", { Text = "", AutoButtonColor = false, BackgroundColor3 = C.ink, Size = UDim2.fromScale(2, 2), Parent = gui })
	local plate = Kit.make("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.48), Size = UDim2.fromOffset(820, 230), ZIndex = 2, Parent = gui })
	Kit.label("ROBOT FORGE", 84, C.text, { Font = Kit.heading, TextWrapped = false, Size = UDim2.new(1, 0, 0, 100), TextXAlignment = Enum.TextXAlignment.Center, Parent = plate })
	Kit.label(Config.Version, 24, C.forge, { Font = Kit.bold, Position = UDim2.fromOffset(0, 100), Size = UDim2.new(1, 0, 0, 32), TextXAlignment = Enum.TextXAlignment.Center, Parent = plate })
	Kit.hazard({ Position = UDim2.fromOffset(220, 146), Size = UDim2.new(1, -440, 0, 8), Parent = plate })
	local _, set = Kit.bar(C.forge, { Position = UDim2.fromOffset(220, 168), Size = UDim2.new(1, -440, 0, 12), Parent = plate })
	local note = Kit.label("", 15, C.muted, { Position = UDim2.fromOffset(0, 190), TextXAlignment = Enum.TextXAlignment.Center, Parent = plate })

	local skipped = false
	cover.Activated:Connect(function()
		skipped = true
	end)
	task.spawn(function()
		local began, most = os.clock(), 1
		repeat
			task.wait(0.1)
			local left = Baker.pending()
			most = math.max(most, left)
			local seconds = os.clock() - began
			set(math.max(1 - left / most, seconds / LONGEST))
			note.Text = if seconds < 2 then "Heating the forge" elseif seconds < 5 then "Bolting on the armor" else "Opening the hangars"
		until skipped or seconds > LONGEST or (left == 0 and seconds > 1.5)
		plate.Visible = false
		TweenService:Create(cover, TweenInfo.new(0.5), { BackgroundTransparency = 1 }):Play()
		task.wait(0.55)
		gui:Destroy()
	end)
end
