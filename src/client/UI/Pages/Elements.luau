-- Element Lab: all 36 elements, unlock progress and research target.
local Shared = game:GetService("ReplicatedStorage").Shared
local Elements = require(Shared.Elements)
local Compounds = require(Shared.Compounds)
local ElementProgress = require(Shared.ElementProgress)
local Kit = require(script.Parent.Parent.Kit)
local State = require(script.Parent.Parent.Parent.State)
local C = Kit.color

return function(page: Frame, ctx)
	local selected = nil
	local refresh
	local top = Kit.panel({ Size = UDim2.new(1, 0, 0, 76), Parent = page }, { Kit.pad(12) })
	local status = Kit.label("", 17, C.text, { Font = Kit.bold, Parent = top })
	local bar, setBar = Kit.bar(C.forge, { Position = UDim2.new(0, 0, 1, -20), Size = UDim2.new(1, 0, 0, 20), Parent = top })
	bar.ZIndex = 2

	local grid = Kit.grid(0, 62, 8)
	grid.CellSize = UDim2.new(1 / 6, -8, 0, 62)
	local list = Kit.scroller({ Position = UDim2.fromOffset(0, 86), Size = UDim2.new(0.66, -8, 1, -86), Parent = page }, grid)
	local info = Kit.panel({ Position = UDim2.new(0.66, 8, 0, 86), Size = UDim2.new(0.34, -8, 1, -86), Parent = page }, { Kit.pad(16) })

	local function showInfo(p, element)
		Kit.clear(info)
		local unlocked = p.elements[element.name]
		Kit.make("Frame", { BackgroundColor3 = Kit.tint(element.color), Size = UDim2.fromOffset(44, 44), Parent = info }, { Kit.corner(22) })
		Kit.label(element.name, 22, C.text, { Font = Kit.bold, Position = UDim2.fromOffset(56, 0), Size = UDim2.new(1, -56, 0, 26), Parent = info })
		Kit.label(`Tier {element.tier}, {if unlocked then "unlocked" else "locked"}`, 14, if unlocked then C.good else C.muted, { Position = UDim2.fromOffset(56, 24), Size = UDim2.new(1, -56, 0, 20), Parent = info })
		Kit.label(element.desc, 16, C.text, { Position = UDim2.fromOffset(0, 58), Size = UDim2.new(1, 0, 0, 62), TextYAlignment = Enum.TextYAlignment.Top, Parent = info })

		local ready, total = 0, 0
		for _, compound in Compounds.list do
			if table.find(compound.recipe, element.name) then
				total += 1
				local have = true
				for _, name in compound.recipe do
					have = have and p.elements[name] == true
				end
				ready += if have then 1 else 0
			end
		end
		Kit.label(`Used in {total} compounds. You can forge {ready} of them now.`, 15, C.energy, { Position = UDim2.fromOffset(0, 124), Size = UDim2.new(1, 0, 0, 42), TextYAlignment = Enum.TextYAlignment.Top, Parent = info })

		local bottom = { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 48), Parent = info }
		if unlocked then
			Kit.button("Open Compound Forge", "plain", bottom, function()
				ctx.open("Crafting")
			end)
		elseif p.elementTarget == element.name then
			Kit.button("Researching", "off", bottom)
		elseif ElementProgress.canTarget(p.elements, element.name) then
			Kit.button("Research this next", "primary", bottom, function()
				State.act("setElementTarget", element.name)
			end)
		else
			Kit.button(`Unlock 4 tier {element.tier - 1} elements first`, "off", bottom)
		end
	end

	function refresh(p)
		local count = ElementProgress.count(p.elements)
		local need = ElementProgress.needed(count)
		if p.elementTarget ~= "" then
			status.Text = `{count} of 36 unlocked. Researching {p.elementTarget}: land hits on enemy robots to finish it.`
			setBar(p.elementProgress / need, `{p.elementProgress} / {need} hits`)
		else
			status.Text = "All 36 elements unlocked"
			setBar(1, "Complete")
		end
		Kit.clear(list)
		for i, element in Elements.list do
			local unlocked = p.elements[element.name]
			local tint = Kit.tint(element.color)
			local tile = Kit.button(element.name, "plain", {
				LayoutOrder = i, TextSize = 14, BackgroundColor3 = if unlocked then tint:Lerp(C.panel, 0.55) else C.panel,
				TextColor3 = if unlocked then C.text else C.muted, TextYAlignment = Enum.TextYAlignment.Bottom, Parent = list,
			}, function()
				selected = element
				refresh(State.profile)
			end)
			Kit.pad(6).Parent = tile
			Kit.make("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromOffset(24, 24), BackgroundColor3 = if unlocked then tint else C.line, Parent = tile }, { Kit.corner(12) })
			local ring = tile:FindFirstChildOfClass("UIStroke")
			if selected == element then
				ring.Color, ring.Thickness = C.text, 2
			elseif p.elementTarget == element.name then
				ring.Color, ring.Thickness = C.forge, 2
			end
		end
		showInfo(p, selected or Elements.byName[if p.elementTarget ~= "" then p.elementTarget else "Fire"])
	end
	return refresh
end
