-- The rulebook: chapters on the left, the open chapter on the right.
local Rulebook = require(game:GetService("ReplicatedStorage").Shared.Rulebook)
local Kit = require(script.Parent.Parent.Kit)
local Icons = require(script.Parent.Parent.Icons)
local C = Kit.color

local open = 1 -- remembered while you play

return function(page: Frame, _ctx)
	local index = Kit.scroller({ Size = UDim2.new(0.28, -8, 1, 0), Parent = page }, Kit.list(6))
	local sheet = Kit.scroller({ Position = UDim2.new(0.28, 8, 0, 0), Size = UDim2.new(0.72, -8, 1, 0), Parent = page }, Kit.list(10))
	local tabs = {}

	local function show()
		for i, tab in tabs do
			Kit.select(tab, i == open)
		end
		Kit.clear(sheet)
		sheet.CanvasPosition = Vector2.zero
		for i, section in Rulebook[open].sections do
			local card = Kit.panel({ LayoutOrder = i, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = sheet }, { Kit.pad(16), Kit.list(8) })
			Kit.label(section[1], 18, C.forge, { Font = Kit.bold, Size = UDim2.new(1, 0, 0, 24), Parent = card })
			for n, line in section[2] do
				Kit.label(line, 16, C.text, { LayoutOrder = n, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextYAlignment = Enum.TextYAlignment.Top, LineHeight = 1.12, Parent = card })
			end
		end
	end

	for i, chapter in Rulebook do
		local tab = Kit.button(chapter.title, "plain", { LayoutOrder = i, Size = UDim2.new(1, 0, 0, 46), TextSize = 15, TextXAlignment = Enum.TextXAlignment.Left, Parent = index }, function()
			open = i
			show()
		end)
		Kit.make("UIPadding", { PaddingLeft = UDim.new(0, 44), Parent = tab })
		Icons.new(chapter.icon, 20, C.forge, C.panel, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, -32, 0.5, 0), Parent = tab })
		tabs[i] = tab
	end
	show()
	return function() end
end
