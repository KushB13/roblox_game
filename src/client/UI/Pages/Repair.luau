-- Repair Station: condition of every equipped part, with paid repairs and a free patch.
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local Parts = require(Shared.Parts)
local Stats = require(Shared.Stats)
local Kit = require(script.Parent.Parent.Kit)
local Preview = require(script.Parent.Parent.Preview)
local State = require(script.Parent.Parent.Parent.State)
local C = Kit.color

-- Same formula as the server, for display only.
local function costOf(p, id: string): number
	local missing = (100 - p.parts[id].condition) / 100
	return if missing <= 0.001 then 0 else math.ceil((Config.Repair.MinCostPerPart + Parts.byId[id].price * Config.Repair.CostFactor) * missing)
end

return function(page: Frame, ctx)
	local beside = ctx.side ~= nil
	local show = function(_build) end
	if not beside then
		local _
		_, show = Preview.new({ Size = UDim2.new(0.38, -8, 1, 0), Parent = page })
	end
	local right = Kit.make("Frame", { BackgroundTransparency = 1, Position = if beside then UDim2.new() else UDim2.new(0.38, 8, 0, 0), Size = if beside then UDim2.fromScale(1, 1) else UDim2.new(0.62, -8, 1, 0), Parent = page })
	local list = Kit.scroller({ Size = UDim2.new(1, 0, 1, -112), Parent = right }, Kit.list(8))
	local bottom = Kit.make("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 104), Parent = right })
	Kit.label(`Worn parts lose up to {Config.Repair.MaxPenalty * 100}% strength but never stop working. Badly worn parts can be patched for free.`, 14, C.muted, { Size = UDim2.new(1, 0, 0, 40), Parent = bottom })
	local buttons = Kit.make("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 52), Parent = bottom }, { Kit.list(10, true) })

	return function(p)
		show(p)
		Kit.clear(list)
		local total, needsPatch = 0, false
		for _, slot in Config.Slots do
			if slot == "Cosmetic" then
				continue
			end
			local id = p.equipped[slot]
			local condition = p.parts[id].condition
			local cost = costOf(p, id)
			total += cost
			needsPatch = needsPatch or condition < Config.Repair.PatchBelow
			local row = Kit.panel({ Size = UDim2.new(1, 0, 0, 62), Parent = list }, { Kit.pad(10) })
			Kit.label(`{Parts.byId[id].name}`, 16, C.text, { Font = Kit.bold, Size = UDim2.new(1, -140, 0, 20), Parent = row })
			local tint = if condition >= 70 then C.good elseif condition >= 40 then C.forge else C.bad
			local _, set = Kit.bar(tint, { Position = UDim2.new(0, 0, 1, -18), Size = UDim2.new(1, -140, 0, 18), Parent = row })
			local penalty = Stats.conditionPenalty(condition) * 100
			set(condition / 100, `{math.floor(condition + 0.5)}%` .. (if penalty >= 1 then `, {math.floor(penalty + 0.5)}% weaker` else ""))
			Kit.button(if cost == 0 then "Perfect" else `Repair  {cost}`, if cost == 0 or p.scrap < cost then "off" else "plain", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.fromScale(1, 0.5), Size = UDim2.fromOffset(126, 42), Parent = row }, function()
				if cost > 0 then
					State.act("repairPart", id)
				end
			end)
		end
		Kit.clear(buttons)
		Kit.button(if total == 0 then "Nothing to repair" else `Repair everything  {total}`, if total == 0 or p.scrap < total then "off" else "primary", { Size = UDim2.new(0.6, -5, 1, 0), TextSize = 18, Parent = buttons }, function()
			if total > 0 then
				State.act("repairAll")
			end
		end)
		Kit.button("Free patch", if needsPatch then "plain" else "off", { Size = UDim2.new(0.4, -5, 1, 0), TextSize = 18, LayoutOrder = 2, Parent = buttons }, function()
			State.act("patch")
		end)
	end
end
