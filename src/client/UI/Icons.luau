-- Icons drawn from plain frames on a 24 x 24 grid, so they stay sharp at any size and need no uploads.
local Icons = {}

-- { "r", x, y, width, height, rotation?, corner? } solid, { "o", x, y, width, height, line, rotation?, corner? } outline.
-- x and y are the centre. "cut" at the end uses the background colour instead.
local SHAPES = {
	Play = { { "r", 12, 7.5, 13, 3, 38, 1 }, { "r", 12, 7.5, 13, 3, -38, 1 }, { "r", 12, 16, 13, 9, 0, 1 }, { "r", 12, 18, 4, 6, 0, 0, "cut" } },
	Garage = { { "r", 12, 13, 4, 16, 45, 2 }, { "o", 17, 7, 8, 8, 3, 0, 9 }, { "r", 19.5, 4.5, 4, 5, 45, 0, "cut" } },
	Upgrades = { { "r", 8.6, 8, 10, 3.4, -45, 1 }, { "r", 15.4, 8, 10, 3.4, 45, 1 }, { "r", 8.6, 15, 10, 3.4, -45, 1 }, { "r", 15.4, 15, 10, 3.4, 45, 1 } },
	Elements = { { "o", 12, 12, 20, 7, 1.8, 0, 12 }, { "o", 12, 12, 20, 7, 1.8, 60, 12 }, { "o", 12, 12, 20, 7, 1.8, -60, 12 }, { "r", 12, 12, 5, 5, 0, 9 } },
	Crafting = { { "r", 12, 4, 9, 2.6, 0, 1 }, { "r", 12, 7.5, 5, 6, 0, 0 }, { "r", 12, 15.5, 15, 12, 0, 6 }, { "r", 12, 14, 9, 2, 0, 1, "cut" }, { "r", 9.5, 17.5, 2.4, 2.4, 0, 9, "cut" } },
	Arena = { { "o", 12, 12, 15, 15, 2.4, 0, 12 }, { "r", 12, 4, 2.4, 6, 0, 1 }, { "r", 12, 20, 2.4, 6, 0, 1 }, { "r", 4, 12, 6, 2.4, 0, 1 }, { "r", 20, 12, 6, 2.4, 0, 1 }, { "r", 12, 12, 3, 3, 0, 9 } },
	Repair = { { "r", 12, 12, 6.4, 19, 0, 1.5 }, { "r", 12, 12, 19, 6.4, 0, 1.5 } },
	Settings = { { "r", 12, 12, 4, 21, 0, 1 }, { "r", 12, 12, 4, 21, 60, 1 }, { "r", 12, 12, 4, 21, -60, 1 }, { "r", 12, 12, 15, 15, 0, 9 }, { "r", 12, 12, 6, 6, 0, 9, "cut" } },
	Rulebook = { { "r", 7.2, 12, 8.6, 16, 0, 1.5 }, { "r", 16.8, 12, 8.6, 16, 0, 1.5 }, { "r", 7.2, 9, 5, 1.5, 0, 0, "cut" }, { "r", 7.2, 12.5, 5, 1.5, 0, 0, "cut" }, { "r", 16.8, 9, 5, 1.5, 0, 0, "cut" }, { "r", 16.8, 12.5, 5, 1.5, 0, 0, "cut" } },
	Scrap = { { "r", 12, 12, 17, 9.8, 0, 1 }, { "r", 12, 12, 17, 9.8, 60, 1 }, { "r", 12, 12, 17, 9.8, -60, 1 }, { "r", 12, 12, 8, 8, 0, 9, "cut" } },
	Level = { { "r", 12, 12, 13, 13, 45, 1.5 }, { "r", 12, 12, 6, 6, 45, 1, "cut" } },
	Energy = { { "r", 10.4, 8, 4.4, 11, 28, 0.5 }, { "r", 12, 12, 10, 3, 0, 0.5 }, { "r", 13.6, 16, 4.4, 11, 28, 0.5 } },
	Health = { { "o", 12, 11, 16, 15, 2.6, 0, 4 }, { "r", 12, 11, 3, 8, 0, 0.5 }, { "r", 12, 11, 8, 3, 0, 0.5 } },
	Close = { { "r", 12, 12, 19, 3.6, 45, 1 }, { "r", 12, 12, 19, 3.6, -45, 1 } },
	Camera = { { "r", 10, 13, 15, 11, 0, 2 }, { "r", 20, 13, 5, 6, 0, 1 }, { "r", 9.5, 13, 5, 5, 0, 9, "cut" } },
	Exit = { { "o", 9, 12, 12, 18, 2.4, 0, 1 }, { "r", 17, 12, 10, 2.8, 0, 1 }, { "r", 19.6, 10, 6, 2.6, 45, 1 }, { "r", 19.6, 14, 6, 2.6, -45, 1 } },
}
Icons.shapes = SHAPES

function Icons.new(name: string, size: number, tint: Color3, back: Color3, props): Frame
	local k = size / 24
	local holder = Instance.new("Frame")
	holder.Name = "Icon"
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.fromOffset(size, size)
	for i, s in SHAPES[name] do
		local outline = s[1] == "o"
		local cut = s[#s] == "cut"
		local rotation, corner = if outline then s[7] else s[6], if outline then s[8] else s[7]
		local bit = Instance.new("Frame")
		bit.BorderSizePixel = 0
		bit.AnchorPoint = Vector2.new(0.5, 0.5)
		bit.Position = UDim2.fromOffset(s[2] * k, s[3] * k)
		bit.Size = UDim2.fromOffset(s[4] * k, s[5] * k)
		bit.Rotation = rotation or 0
		bit.ZIndex = i
		bit.BackgroundColor3 = if cut then back else tint
		bit.BackgroundTransparency = if outline then 1 else 0
		if corner and corner > 0 then
			local round = Instance.new("UICorner")
			round.CornerRadius = UDim.new(0, corner * k)
			round.Parent = bit
		end
		if outline then
			local line = Instance.new("UIStroke")
			line.Color, line.Thickness = tint, s[6] * k
			line.Parent = bit
		end
		bit.Name = if cut then "Cut" else "Ink"
		bit.Parent = holder
	end
	for key, value in props or {} do
		(holder :: any)[key] = value
	end
	return holder
end

-- Recolours an icon, for selected and unselected buttons.
function Icons.tint(icon: Instance, tint: Color3, back: Color3)
	for _, bit in icon:GetChildren() do
		if bit:IsA("Frame") then
			bit.BackgroundColor3 = if bit.Name == "Cut" then back else tint
			local line = bit:FindFirstChildOfClass("UIStroke")
			if line then
				line.Color = tint
			end
		end
	end
end

return Icons
