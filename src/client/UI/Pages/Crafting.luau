-- Compound Forge: mix unlocked elements, see hints, and install finished compounds.
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local Elements = require(Shared.Elements)
local Compounds = require(Shared.Compounds)
local Kit = require(script.Parent.Parent.Kit)
local State = require(script.Parent.Parent.Parent.State)
local C = Kit.color

return function(page: Frame, _ctx)
	local picked = {} -- element names, in the order chosen
	local chosen = nil -- compound id shown in the detail panel
	local tab = "Hints"
	local refresh

	-- Left: element shelf and crucible
	local left = Kit.make("Frame", { BackgroundTransparency = 1, Size = UDim2.new(0.5, -8, 1, 0), Parent = page })
	Kit.label("Pick 2 to 4 different elements", 16, C.muted, { Parent = left })
	local shelfGrid = Kit.grid(0, 46, 6)
	shelfGrid.CellSize = UDim2.new(0.25, -6, 0, 46)
	local shelf = Kit.scroller({ Position = UDim2.fromOffset(0, 28), Size = UDim2.new(1, 0, 1, -200), Parent = left }, shelfGrid)
	local crucible = Kit.panel({ AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 162), Parent = left }, { Kit.pad(14) })
	local wells = Kit.make("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 52), Parent = crucible }, { Kit.list(8, true) })
	local verdict = Kit.label("", 16, C.muted, { Position = UDim2.fromOffset(0, 58), Size = UDim2.new(1, 0, 0, 24), Font = Kit.bold, TextXAlignment = Enum.TextXAlignment.Center, Parent = crucible })
	local forgeButton = Kit.make("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 48), Parent = crucible })

	-- Right: hints / forged list and details
	local right = Kit.make("Frame", { BackgroundTransparency = 1, Position = UDim2.new(0.5, 8, 0, 0), Size = UDim2.new(0.5, -8, 1, 0), Parent = page })
	local tabRow = Kit.make("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 40), Parent = right }, { Kit.list(8, true) })
	local tabs = {}
	for _, name in { "Hints", "Forged" } do
		tabs[name] = Kit.button(name, "plain", { Size = UDim2.new(0.5, -4, 1, 0), Parent = tabRow }, function()
			tab = name
			refresh(State.profile)
		end)
	end
	local list = Kit.scroller({ Position = UDim2.fromOffset(0, 48), Size = UDim2.new(1, 0, 1, -270), Parent = right }, Kit.list(6))
	local detail = Kit.panel({ AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 214), Parent = right }, { Kit.pad(14) })

	local function chips(parent: Instance, names, size: number)
		for i, name in names do
			local element = Elements.byName[name]
			Kit.make("Frame", { LayoutOrder = i, BackgroundColor3 = if element then Kit.tint(element.color) else C.line, Size = UDim2.fromOffset(size, size), Parent = parent }, { Kit.corner(size // 2) })
		end
	end

	local function toggle(name: string)
		local at = table.find(picked, name)
		if at then
			table.remove(picked, at)
		elseif #picked < 4 then
			table.insert(picked, name)
		else
			State.notify("A recipe holds at most 4 elements.", false)
		end
		refresh(State.profile)
	end

	local function showCrucible(p)
		Kit.clear(wells)
		for i = 1, 4 do
			local name = picked[i]
			Kit.button(name or if i <= 2 then "Empty" else "Optional", "plain", {
				LayoutOrder = i, Size = UDim2.new(0.25, -6, 1, 0), TextSize = 14,
				BackgroundColor3 = if name then Kit.tint(Elements.byName[name].color):Lerp(C.panel, 0.45) else C.ink,
				TextColor3 = if name then C.text else C.muted, Parent = wells,
			}, function()
				if name then
					toggle(name)
				end
			end)
		end
		Kit.clear(forgeButton)
		local compound = #picked >= 2 and Compounds.byKey[Compounds.keyOf(picked)] or nil
		local size = { Size = UDim2.fromScale(1, 1), TextSize = 18, Parent = forgeButton }
		if #picked < 2 then
			verdict.Text, verdict.TextColor3 = "The crucible is waiting", C.muted
			Kit.button("Forge", "off", size)
		elseif not compound then
			verdict.Text, verdict.TextColor3 = "No reaction. Try another mix, it costs nothing.", C.bad
			Kit.button("Forge", "off", size)
		elseif p.compounds[compound.id] then
			verdict.Text, verdict.TextColor3 = `Already forged: {compound.name}`, C.muted
			Kit.button("Forge", "off", size)
		else
			verdict.Text, verdict.TextColor3 = `A {compound.rarity:lower()} reaction is building`, Kit.rarity(compound.rarity)
			Kit.button(`Forge  {compound.cost} Scrap`, if p.scrap >= compound.cost then "primary" else "off", size, function()
				local ok, id = State.act("craft", picked)
				if ok then
					picked = {}
					chosen, tab = id, "Forged"
					refresh(State.profile)
				end
			end)
		end
	end

	local function showDetail(p)
		Kit.clear(detail)
		local compound = chosen and Compounds.byId[chosen]
		if not compound or not p.compounds[chosen] then
			Kit.label("Select a forged compound to see what it does and install it on your robot.", 16, C.muted, { Size = UDim2.new(1, 0, 0, 60), TextYAlignment = Enum.TextYAlignment.Top, Parent = detail })
			return
		end
		Kit.label(compound.name, 20, Kit.rarity(compound.rarity), { Font = Kit.bold, Parent = detail })
		Kit.label(`{compound.rarity} {compound.role:lower()} compound: {table.concat(compound.recipe, " + ")}`, 14, C.muted, { Position = UDim2.fromOffset(0, 28), Parent = detail })
		Kit.label(compound.desc, 16, C.text, { Position = UDim2.fromOffset(0, 52), Size = UDim2.new(1, 0, 0, 42), TextYAlignment = Enum.TextYAlignment.Top, Parent = detail })
		local numbers = { `{compound.energy} energy`, `{compound.cooldown}s cooldown` }
		if compound.damage and compound.damage > 0 then
			table.insert(numbers, 1, `{compound.damage}{if compound.count then " x" .. compound.count else ""} power`)
		end
		if compound.range then
			table.insert(numbers, `range {compound.range}`)
		end
		Kit.label(table.concat(numbers, ", "), 14, C.energy, { Position = UDim2.fromOffset(0, 98), Parent = detail })
		local slots = Kit.make("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 52), Parent = detail }, { Kit.list(8, true) })
		for slot = 1, Config.LoadoutSize do
			local here = p.loadout[slot]
			local mine = here == compound.id
			local caption = if mine then `Remove from {slot}` elseif here ~= "" then `Slot {slot}: replace\n{Compounds.byId[here].name}` else `Install in slot {slot}`
			Kit.button(caption, if mine then "plain" else "primary", { LayoutOrder = slot, Size = UDim2.new(1 / 3, -6, 1, 0), TextSize = 14, Parent = slots }, function()
				State.act("equipCompound", { slot = slot, id = if mine then "" else compound.id })
			end)
		end
	end

	local function listRow(title: string, tint: Color3, caption: string, recipe, onClick, highlighted: boolean)
		local row = Kit.button("", "plain", { Size = UDim2.new(1, 0, 0, 54), BackgroundColor3 = if highlighted then C.raised else C.panel, Parent = list }, onClick)
		Kit.label(title, 16, tint, { Font = Kit.bold, Position = UDim2.fromOffset(12, 6), Size = UDim2.new(1, -130, 0, 20), Parent = row })
		Kit.label(caption, 14, C.muted, { Position = UDim2.fromOffset(12, 28), Size = UDim2.new(1, -130, 0, 20), Parent = row })
		local dots = Kit.make("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), Size = UDim2.fromOffset(104, 20), Parent = row }, { Kit.list(6, true) })
		dots:FindFirstChildOfClass("UIListLayout").HorizontalAlignment = Enum.HorizontalAlignment.Right
		chips(dots, recipe, 20)
	end

	function refresh(p)
		for i = #picked, 1, -1 do
			if not p.elements[picked[i]] then
				table.remove(picked, i)
			end
		end
		Kit.clear(shelf)
		local any = false
		for i, element in Elements.list do
			if p.elements[element.name] then
				any = true
				local on = table.find(picked, element.name) ~= nil
				Kit.button(element.name, "plain", {
					LayoutOrder = i, TextSize = 14,
					BackgroundColor3 = Kit.tint(element.color):Lerp(C.panel, if on then 0.25 else 0.7), Parent = shelf,
				}, function()
					toggle(element.name)
				end)
			end
		end
		if not any then
			Kit.label("No elements yet. Hit enemy robots in battle to unlock them.", 16, C.text, { Parent = shelf })
		end
		showCrucible(p)

		for name, button in tabs do
			button.BackgroundColor3 = if name == tab then C.forge else C.raised
			button.TextColor3 = if name == tab then C.ink else C.text
		end
		Kit.clear(list)
		local shown, forged = 0, 0
		for _, compound in Compounds.list do
			local owned = p.compounds[compound.id]
			forged += if owned then 1 else 0
			if tab == "Forged" and owned then
				shown += 1
				listRow(compound.name, Kit.rarity(compound.rarity), compound.role, compound.recipe, function()
					chosen = compound.id
					refresh(State.profile)
				end, chosen == compound.id)
			elseif tab == "Hints" and not owned then
				local have = true
				for _, name in compound.recipe do
					have = have and p.elements[name] == true
				end
				if have then
					-- Valid with your elements: one ingredient stays hidden so there is still something to discover.
					shown += 1
					local hint = table.clone(compound.recipe)
					hint[#hint] = "?"
					listRow(table.concat(hint, " + "), C.text, `{compound.rarity} {compound.role:lower()}, {compound.cost} Scrap`, hint, function()
						picked = table.clone(compound.recipe)
						table.remove(picked)
						refresh(State.profile)
					end, false)
				end
			end
		end
		tabs.Forged.Text = `Forged {forged}/{#Compounds.list}`
		if shown == 0 then
			Kit.label(if tab == "Hints" then "No new reactions with your current elements. Unlock more in battle." else "Nothing forged yet.", 16, C.muted, { Size = UDim2.new(1, 0, 0, 48), Parent = list })
		end
		showDetail(p)
	end
	return refresh
end
