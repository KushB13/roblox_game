-- Robot-wide upgrade tracks.
local Shared = game:GetService("ReplicatedStorage").Shared
local Upgrades = require(Shared.Upgrades)
local Kit = require(script.Parent.Parent.Kit)
local State = require(script.Parent.Parent.Parent.State)
local C = Kit.color

return function(page: Frame, ctx)
	Kit.label("Upgrades apply to your robot whatever parts it wears. Each level adds a little less than the last, so a balanced robot gets the most for its Scrap.", 15, C.muted, { Size = UDim2.new(1, 0, 0, 40), Parent = page })
	local grid = Kit.grid(0, 118, 10)
	grid.CellSize = if ctx.side then UDim2.new(1, -4, 0, 118) else UDim2.new(0.5, -8, 0, 118)
	local list = Kit.scroller({ Position = UDim2.fromOffset(0, 48), Size = UDim2.new(1, 0, 1, -48), Parent = page }, grid)

	return function(p)
		Kit.clear(list)
		for i, track in Upgrades.tracks do
			local level = p.upgrades[track.id]
			local scale = if track.percent then 100 else 1
			local now = Upgrades.total(track.perLevel, level) * scale
			local after = Upgrades.total(track.perLevel, level + 1) * scale
			local card = Kit.panel({ LayoutOrder = i, Parent = list }, { Kit.pad(12) })
			Kit.label(track.name, 17, C.text, { Font = Kit.bold, Size = UDim2.new(1, -120, 0, 22), Parent = card })
			Kit.label(track.desc, 14, C.muted, { Position = UDim2.fromOffset(0, 22), Size = UDim2.new(1, -120, 0, 20), Parent = card })
			local maxed = level >= Upgrades.maxLevel
			local text = string.format(track.format, now) .. (if maxed then "" else "  >  " .. string.format(track.format, after))
			Kit.label(text, 14, C.energy, { Position = UDim2.fromOffset(0, 62), Size = UDim2.new(1, 0, 0, 20), Parent = card })
			local pips = Kit.make("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 10), Parent = card }, { Kit.list(4, true) })
			for step = 1, Upgrades.maxLevel do
				Kit.make("Frame", { BackgroundColor3 = if step <= level then C.forge else C.line, Size = UDim2.new(0.1, -4, 1, 0), LayoutOrder = step, Parent = pips }, { Kit.corner(3) })
			end
			local cost = Upgrades.cost(level)
			Kit.button(if maxed then "Maxed" else `Upgrade\n{cost}`, if maxed or p.scrap < cost then "off" else "primary", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.fromOffset(108, 54), Parent = card }, function()
				if not maxed then
					State.act("buyUpgrade", track.id)
				end
			end)
		end
	end
end
