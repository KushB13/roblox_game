-- Battle Arena: matchmaking, practice, arena list and leaderboards.
local Shared = game:GetService("ReplicatedStorage").Shared
local Arenas = require(Shared.Arenas)
local Levels = require(Shared.Levels)
local Stats = require(Shared.Stats)
local Kit = require(script.Parent.Parent.Kit)
local State = require(script.Parent.Parent.Parent.State)
local C = Kit.color

return function(page: Frame, ctx)
	local left = Kit.make("Frame", { BackgroundTransparency = 1, Size = UDim2.new(0.55, -8, 1, 0), Parent = page })
	local play = Kit.panel({ Size = UDim2.new(1, 0, 0, 168), Parent = left }, { Kit.pad(16) })
	local status = Kit.label("", 18, C.text, { Font = Kit.bold, Size = UDim2.new(1, 0, 0, 26), Parent = play })
	local caption = Kit.label("", 15, C.muted, { Position = UDim2.fromOffset(0, 28), Size = UDim2.new(1, 0, 0, 42), TextYAlignment = Enum.TextYAlignment.Top, Parent = play })
	local buttons = Kit.make("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 54), Parent = play }, { Kit.list(10, true) })

	Kit.label("Arenas", 16, C.muted, { Position = UDim2.fromOffset(0, 178), Parent = left })
	local arenas = Kit.scroller({ Position = UDim2.fromOffset(0, 206), Size = UDim2.new(1, 0, 1, -206), Parent = left }, Kit.list(8))
	local boards = Kit.scroller({ Position = UDim2.new(0.55, 8, 0, 0), Size = UDim2.new(0.45, -8, 1, 0), Parent = page }, Kit.list(8))
	local loadedAt = -100

	local function loadBoards()
		if os.clock() - loadedAt < 30 then
			return
		end
		loadedAt = os.clock()
		task.spawn(function()
			local ok, data = State.act("leaderboards")
			if not ok or not boards.Parent then
				loadedAt = -100
				return
			end
			Kit.clear(boards)
			for _, board in data do
				local card = Kit.panel({ Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = boards }, { Kit.pad(12), Kit.list(2) })
				Kit.label(board.title, 16, C.forge, { Font = Kit.bold, Parent = card })
				if #board.rows == 0 then
					Kit.label("No entries yet. The first spot is open.", 14, C.muted, { Parent = card })
				end
				for rank, row in board.rows do
					local line = Kit.make("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 20), LayoutOrder = rank, Parent = card })
					Kit.label(`{rank}. {row.name}`, 14, C.text, { Size = UDim2.new(0.75, 0, 1, 0), TextTruncate = Enum.TextTruncate.AtEnd, TextWrapped = false, Parent = line })
					Kit.label(tostring(row.value), 14, C.text, { Position = UDim2.fromScale(0.75, 0), Size = UDim2.new(0.25, 0, 1, 0), TextXAlignment = Enum.TextXAlignment.Right, Parent = line })
				end
			end
		end)
	end

	return function(p)
		local power = Stats.power(Stats.compute(p.equipped, p.parts, p.upgrades))
		Kit.clear(buttons)
		if State.queued then
			status.Text = "Searching for an opponent..."
			caption.Text = "The search widens the longer you wait. You can keep building while you search."
			Kit.button("Cancel search", "danger", { Size = UDim2.new(0.5, -5, 1, 0), TextSize = 18, Parent = buttons }, function()
				ctx.queue(false)
			end)
		else
			status.Text = `Ready to fight at power {power}`
			caption.Text = "Battles match you with a robot of similar power. Practice gives 40% Scrap and up to 80 counted hits a day."
			Kit.button("Find a battle", "primary", { Size = UDim2.new(0.5, -5, 1, 0), TextSize = 18, Parent = buttons }, function()
				ctx.queue(true)
			end)
		end
		Kit.button("Practice", "plain", { Size = UDim2.new(0.5, -5, 1, 0), TextSize = 18, LayoutOrder = 2, Parent = buttons }, function()
			State.act("practice")
		end)

		local level = Levels.fromXP(p.xp)
		Kit.clear(arenas)
		for _, arena in Arenas do
			local open = level >= arena.level
			local card = Kit.panel({ Size = UDim2.new(1, 0, 0, 66), BackgroundTransparency = if open then 0 else 0.4, Parent = arenas }, { Kit.pad(12) })
			Kit.label(arena.name, 17, if open then C.text else C.muted, { Font = Kit.bold, Size = UDim2.new(1, -110, 0, 22), Parent = card })
			Kit.label(arena.desc, 14, C.muted, { Position = UDim2.fromOffset(0, 22), Size = UDim2.new(1, -110, 0, 20), Parent = card })
			Kit.label(if open then "Open" else `Level {arena.level}`, 15, if open then C.good else C.muted, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.fromScale(1, 0.5), Size = UDim2.fromOffset(100, 24), TextXAlignment = Enum.TextXAlignment.Right, Parent = card })
		end
		loadBoards()
	end
end
