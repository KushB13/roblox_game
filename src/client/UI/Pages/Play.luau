-- Home: quick play, daily reward, challenges and achievements.
local Shared = game:GetService("ReplicatedStorage").Shared
local Goals = require(Shared.Goals)
local Levels = require(Shared.Levels)
local Config = require(Shared.Config)
local ElementProgress = require(Shared.ElementProgress)
local Kit = require(script.Parent.Parent.Kit)
local State = require(script.Parent.Parent.Parent.State)
local C = Kit.color

local byId = {}
for _, c in Goals.challenges do
	byId[c.id] = c
end

local function metric(p, name: string): number
	local function count(t)
		local n = 0
		for _ in t do
			n += 1
		end
		return n
	end
	return if name == "elements" then ElementProgress.count(p.elements)
		elseif name == "compounds" then count(p.compounds)
		elseif name == "partsOwned" then count(p.parts)
		else p.stats[name] or 0
end

return function(page: Frame, ctx)
	local left = Kit.make("Frame", { BackgroundTransparency = 1, Size = UDim2.new(0.42, -8, 1, 0), Parent = page }, { Kit.list(12) })
	local nextStep = Kit.panel({ Size = UDim2.new(1, 0, 0, 190), Parent = left }, { Kit.pad(16), Kit.list(8) })
	Kit.label("Next step", 14, C.muted, { Parent = nextStep })
	local tip = Kit.label("", 18, C.text, { Size = UDim2.new(1, 0, 0, 66), TextYAlignment = Enum.TextYAlignment.Top, Font = Kit.bold, Parent = nextStep })
	local go = Kit.make("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 50), Parent = nextStep }, { Kit.list(10, true) })
	Kit.button("Find a battle", "primary", { Size = UDim2.new(0.5, -5, 1, 0), TextSize = 18, Parent = go }, function()
		ctx.open("Arena")
		if not State.queued then
			ctx.queue(true)
		end
	end)
	Kit.button("Practice", "plain", { Size = UDim2.new(0.5, -5, 1, 0), TextSize = 18, Parent = go }, function()
		State.act("practice")
	end)

	local progress = Kit.panel({ Size = UDim2.new(1, 0, 0, 120), Parent = left }, { Kit.pad(16), Kit.list(8) })
	local levelText = Kit.label("", 18, C.text, { Font = Kit.bold, Parent = progress })
	local xpBar, setXp = Kit.bar(C.forge, { Parent = progress })
	xpBar.LayoutOrder = 1
	local record = Kit.label("", 15, C.muted, { LayoutOrder = 2, Parent = progress })

	local daily = Kit.panel({ Size = UDim2.new(1, 0, 0, 100), Parent = left }, { Kit.pad(16) })
	Kit.label("Daily reward", 18, C.text, { Font = Kit.bold, Size = UDim2.new(1, -160, 0, 24), Parent = daily })
	local dailyText = Kit.label("", 15, C.muted, { Position = UDim2.fromOffset(0, 28), Size = UDim2.new(1, -160, 0, 40), TextYAlignment = Enum.TextYAlignment.Top, Parent = daily })
	local dailyButton = Kit.button("Collect", "primary", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.fromScale(1, 0.5), Parent = daily }, function()
		State.act("claimDaily")
	end)

	local goals = Kit.scroller({ Position = UDim2.new(0.42, 8, 0, 0), Size = UDim2.new(0.58, -8, 1, 0), Parent = page }, Kit.list(8))

	local function goalRow(title: string, text: string, now: number, goal: number, reward: string, claimed: boolean, claim)
		local done = now >= goal
		local row = Kit.panel({ Size = UDim2.new(1, 0, 0, 74), BackgroundTransparency = if claimed then 0.5 else 0, Parent = goals }, { Kit.pad(12) })
		Kit.label(title, 16, if claimed then C.muted else C.text, { Font = Kit.bold, Size = UDim2.new(1, -130, 0, 20), Parent = row })
		Kit.label(text, 14, C.muted, { Position = UDim2.fromOffset(0, 20), Size = UDim2.new(1, -130, 0, 18), Parent = row })
		local bar, set = Kit.bar(if done then C.good else C.forge, { Position = UDim2.new(0, 0, 1, -8), Size = UDim2.new(1, -130, 0, 8), Parent = row })
		bar.ZIndex = 2
		set(now / goal)
		if claimed then
			Kit.label("Claimed", 15, C.muted, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.fromScale(1, 0.5), Size = UDim2.fromOffset(116, 40), TextXAlignment = Enum.TextXAlignment.Center, Parent = row })
		elseif done then
			Kit.button(reward, "primary", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.fromScale(1, 0.5), Size = UDim2.fromOffset(116, 44), Parent = row }, claim)
		else
			Kit.label(`{math.floor(now)} / {goal}\n{reward}`, 14, C.muted, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.fromScale(1, 0.5), Size = UDim2.fromOffset(116, 44), TextXAlignment = Enum.TextXAlignment.Center, Parent = row })
		end
	end

	return function(p)
		local level, into, need = Levels.fromXP(p.xp)
		levelText.Text = `Pilot level {level}`
		setXp(into / need, `{math.floor(into)} / {need} XP`)
		record.Text = `{p.stats.wins} wins, {p.stats.losses} losses, {math.floor(p.stats.hits)} hits landed`

		local today = workspace:GetServerTimeNow() // 86400
		local ready = p.daily.lastDay < today
		dailyButton.Visible = ready
		local streak = if p.daily.lastDay >= today - 1 then p.daily.streak else 0
		dailyText.Text = if ready
			then `Day {streak + 1}: {Config.DailyRewards[streak % #Config.DailyRewards + 1]} Scrap is waiting.`
			else `Day {p.daily.streak} collected. Come back tomorrow.`

		local elements = ElementProgress.count(p.elements)
		tip.Text = if elements == 0 then "Land hits in battle to unlock your first element. Practice battles count too."
			elseif elements < 2 then "One more element and you can start forging compounds."
			elseif next(p.compounds) == nil then "Mix two elements in the Compound Forge to create your first power."
			elseif elements < 36 then `Land {ElementProgress.needed(elements) - p.elementProgress} more hits to unlock {p.elementTarget}.`
			else "Every element is yours. Find the last compounds and climb the leaderboard."

		Kit.clear(goals)
		Kit.label("Today's challenges", 16, C.muted, { Parent = goals })
		for index, entry in p.challenges.list do
			local def = byId[entry.id]
			goalRow(def.text, `Resets daily. Also gives {def.xp} XP.`, entry.progress, def.goal, `+{def.scrap} Scrap`, entry.claimed, function()
				State.act("claimChallenge", index)
			end)
		end
		Kit.label("Achievements", 16, C.muted, { Parent = goals })
		-- Claimable first, then in progress, then finished.
		for pass = 1, 3 do
			for _, a in Goals.achievements do
				local now = metric(p, a.metric)
				local group = if p.achievements[a.id] then 3 elseif now >= a.goal then 1 else 2
				if group == pass then
					goalRow(a.name, a.text, math.min(now, a.goal), a.goal, `+{a.scrap} Scrap`, group == 3, function()
						State.act("claimAchievement", a.id)
					end)
				end
			end
		end
	end
end
