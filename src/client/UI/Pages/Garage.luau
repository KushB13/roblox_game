-- Robot Garage: preview, parts, part levels, paint and blueprints.
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local Parts = require(Shared.Parts)
local Stats = require(Shared.Stats)
local Levels = require(Shared.Levels)
local Upgrades = require(Shared.Upgrades)
local Kit = require(script.Parent.Parent.Kit)
local Preview = require(script.Parent.Parent.Preview)
local State = require(script.Parent.Parent.Parent.State)
local C = Kit.color

local STAT_NAMES = {
	{ "health", "Health", 1 }, { "armor", "Armor", 1 }, { "speed", "Speed", 10 }, { "attack", "Attack", 100, "%" },
	{ "energy", "Energy", 1 }, { "regen", "Recharge", 10 }, { "weapon", "Attack rate", 100, "%" }, { "resist", "Compound resist", 100, "%" }, { "special", "Compound power", 100, "%" },
}

local function statText(stats): string
	local bits = {}
	for _, row in STAT_NAMES do
		local value = stats[row[1]]
		if value and value ~= 0 then
			local shown = if row[4] then value * 100 else value
			table.insert(bits, `{if value > 0 then "+" else ""}{math.floor(shown * 10 + 0.5) / 10}{row[4] or ""} {row[2]:lower()}`)
		end
	end
	return table.concat(bits, ", ")
end

return function(page: Frame, ctx)
	local slot = "Head"
	local refresh

	-- With the real robot on show, stats sit beside it and the parts get the whole window.
	local beside = ctx.side
	local left = beside or Kit.make("Frame", { BackgroundTransparency = 1, Size = UDim2.new(0.38, -8, 1, 0), Parent = page })
	local show = function(_build) end
	if not beside then
		local _
		_, show = Preview.new({ Size = UDim2.new(1, 0, 1, -196), Parent = left })
	end
	local power = Kit.label("", 24, C.gold, { Font = Kit.bold, Position = UDim2.fromOffset(14, 10), Size = UDim2.new(1, -28, 0, 24), ZIndex = 5, Parent = left }, true)
	local statGrid = Kit.panel({ AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = if beside then UDim2.fromOffset(270, 188) else UDim2.new(1, 0, 0, 188), BackgroundTransparency = if beside then 0.2 else 0, Parent = left }, { Kit.pad(12), Kit.list(1) })

	local right = Kit.make("Frame", { BackgroundTransparency = 1, Position = if beside then UDim2.new() else UDim2.new(0.38, 8, 0, 0), Size = if beside then UDim2.fromScale(1, 1) else UDim2.new(0.62, -8, 1, 0), Parent = page })
	local tabs = Kit.make("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 84), Parent = right })
	local tabGrid = Kit.grid(100, 38, 6)
	tabGrid.CellSize = UDim2.new(0.2, -6, 0, 38)
	tabGrid.Parent = tabs
	local list = Kit.scroller({ Position = UDim2.fromOffset(0, 92), Size = UDim2.new(1, 0, 1, -92), Parent = right }, Kit.list(8))

	local tabButtons = {}
	local names = table.clone(Config.Slots)
	table.insert(names, "Paint")
	table.insert(names, "Blueprints")
	for i, name in names do
		tabButtons[name] = Kit.button(name, "plain", { LayoutOrder = i, TextSize = 14, Parent = tabs }, function()
			slot = name
			list.CanvasPosition = Vector2.zero
			refresh(State.profile)
		end)
	end

	local function partRow(p, part)
		local owned = p.parts[part.id]
		local equipped = p.equipped[part.slot] == part.id
		local rarity = Kit.rarity(part.rarity)
		local row = Kit.panel({ Size = UDim2.new(1, 0, 0, 106), BackgroundColor3 = if equipped then C.raised else C.panel, Parent = list }, { Kit.pad(12) })
		Kit.make("Frame", { BackgroundColor3 = rarity, Position = UDim2.fromOffset(-12, 0), Size = UDim2.new(0, 4, 1, 0), Parent = row })
		local level = if owned and owned.level > 0 then `  Lv {owned.level}` else ""
		Kit.label(part.name .. level, 17, C.text, { Font = Kit.bold, Size = UDim2.new(1, -170, 0, 22), Parent = row })
		Kit.label(`{part.rarity}. {part.desc}`, 14, C.muted, { Position = UDim2.fromOffset(0, 22), Size = UDim2.new(1, -170, 0, 34), TextYAlignment = Enum.TextYAlignment.Top, Parent = row })
		local detail = statText(part.stats)
		if part.weapon then
			local w = part.weapon
			detail = `{w.damage}{if w.count then " x" .. w.count else ""} damage every {w.cooldown}s, range {w.range}` .. (if detail ~= "" then ", " .. detail else "")
		end
		Kit.label(if detail ~= "" then detail else if part.slot == "Cosmetic" then "Looks only" else "Balanced, no bonuses", 14, C.energy, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, -170, 0, 20), Parent = row })

		local side = Kit.make("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0, 156, 1, 0), Parent = row }, { Kit.list(6) })
		if not owned then
			local playerLevel = Levels.fromXP(p.xp)
			if part.drop then
				Kit.label("Rare drop from PvP wins", 14, C.muted, { Size = UDim2.new(1, 0, 0, 40), Parent = side })
			elseif part.award then
				Kit.label("Achievement award", 14, C.muted, { Size = UDim2.new(1, 0, 0, 40), Parent = side })
			elseif playerLevel < part.level then
				Kit.button(`Level {part.level}`, "off", { Size = UDim2.new(1, 0, 0, 38), Parent = side })
			else
				Kit.button(`Buy  {part.price}`, if p.scrap >= part.price then "primary" else "off", { Size = UDim2.new(1, 0, 0, 38), Parent = side }, function()
					if State.act("buyPart", part.id) then
						State.act("equipPart", part.id)
					end
				end)
			end
			return
		end
		if equipped then
			Kit.label("Equipped", 15, C.good, { Font = Kit.bold, Size = UDim2.new(1, 0, 0, 36), TextXAlignment = Enum.TextXAlignment.Center, Parent = side })
		else
			Kit.button("Equip", "primary", { Size = UDim2.new(1, 0, 0, 38), Parent = side }, function()
				State.act("equipPart", part.id)
			end)
		end
		if part.slot ~= "Cosmetic" then
			if owned.level < Config.PartMaxLevel then
				local cost = Upgrades.partCost(part.price, owned.level)
				Kit.button(`Improve  {cost}`, if p.scrap >= cost then "plain" else "off", { Size = UDim2.new(1, 0, 0, 38), Parent = side }, function()
					State.act("upgradePart", part.id)
				end)
			else
				Kit.label("Max level", 14, C.muted, { TextXAlignment = Enum.TextXAlignment.Center, Parent = side })
			end
		end
	end

	local function paintRow(p, title: string, role: string, options)
		local row = Kit.panel({ Size = UDim2.new(1, 0, 0, 112), Parent = list }, { Kit.pad(12) })
		Kit.label(`{title}: {options[p.paint[role]].name}`, 16, C.text, { Font = Kit.bold, Parent = row })
		local swatches = Kit.make("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 32), Size = UDim2.new(1, 0, 0, 52), Parent = row }, { Kit.list(8, true) })
		for index, option in options do
			local swatch = Kit.button("", "plain", { BackgroundColor3 = Kit.tint(option.color), Size = UDim2.new(0.1, -8, 1, 0), Parent = swatches }, function()
				State.act("setPaint", { role = role, index = index })
			end)
			if p.paint[role] == index then
				local ring = swatch:FindFirstChildOfClass("UIStroke")
				ring.Color, ring.Thickness = C.text, 3
			end
		end
	end

	local function blueprintRow(p, index: number)
		local saved = p.blueprints[tostring(index)]
		local row = Kit.panel({ Size = UDim2.new(1, 0, 0, 84), Parent = list }, { Kit.pad(12) })
		Kit.label(`Blueprint {index}`, 17, C.text, { Font = Kit.bold, Size = UDim2.new(1, -230, 0, 22), Parent = row })
		local summary = "Empty. Save your current robot here."
		if saved then
			local chassis, weapon = Parts.byId[saved.equipped.Chassis], Parts.byId[saved.equipped.Weapon]
			summary = `{chassis and chassis.name or "Robot"} with {weapon and weapon.name or "weapon"}`
		end
		Kit.label(summary, 14, C.muted, { Position = UDim2.fromOffset(0, 24), Size = UDim2.new(1, -230, 0, 34), TextYAlignment = Enum.TextYAlignment.Top, Parent = row })
		Kit.button(if saved then "Overwrite" else "Save", "plain", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.fromScale(1, 0.5), Size = UDim2.fromOffset(104, 44), Parent = row }, function()
			State.act("saveBlueprint", index)
		end)
		if saved then
			Kit.button("Load", "primary", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -112, 0.5, 0), Size = UDim2.fromOffset(104, 44), Parent = row }, function()
				State.act("loadBlueprint", index)
			end)
		end
	end

	function refresh(p)
		show(p)
		local stats = Stats.compute(p.equipped, p.parts, p.upgrades)
		power.Text = `Power {Stats.power(stats)}`
		Kit.clear(statGrid)
		for i, row in STAT_NAMES do
			local value = if row[4] then `{math.floor(stats[row[1]] * 100 + 0.5)}%` else tostring(math.floor(stats[row[1]] * 10 + 0.5) / 10)
			local line = Kit.make("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 17), LayoutOrder = i, Parent = statGrid })
			Kit.label(row[2], 14, C.muted, { Size = UDim2.new(0.6, 0, 1, 0), Parent = line })
			Kit.label(value, 14, C.text, { Font = Kit.bold, Position = UDim2.fromScale(0.6, 0), Size = UDim2.new(0.4, 0, 1, 0), TextXAlignment = Enum.TextXAlignment.Right, Parent = line })
		end
		for name, button in tabButtons do
			button.BackgroundColor3 = if name == slot then C.forge else C.raised
		end
		Kit.clear(list)
		if slot == "Paint" then
			paintRow(p, "Main plating", "primary", Config.Paints)
			paintRow(p, "Trim", "secondary", Config.Paints)
			paintRow(p, "Glow", "glow", Config.Glows)
		elseif slot == "Blueprints" then
			for index = 1, Config.BlueprintCount do
				blueprintRow(p, index)
			end
		else
			for _, part in Parts.bySlot[slot] do
				partRow(p, part)
			end
		end
	end
	return refresh
end
