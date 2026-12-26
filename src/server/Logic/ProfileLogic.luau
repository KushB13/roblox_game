--[[
	All rules that change a player's saved profile. Pure functions: no services,
	no yielding. Because nothing here yields, two requests can never interleave,
	which is what makes purchases safe from duplication.

	Every action returns (ok: boolean, message: string).
]]
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local Parts = require(Shared.Parts)
local Elements = require(Shared.Elements)
local Compounds = require(Shared.Compounds)
local ElementProgress = require(Shared.ElementProgress)
local Goals = require(Shared.Goals)
local Levels = require(Shared.Levels)
local Upgrades = require(Shared.Upgrades)

local Logic = {}

local challengeById, achievementById = {}, {}
for _, c in Goals.challenges do
	challengeById[c.id] = c
end
for _, a in Goals.achievements do
	achievementById[a.id] = a
end

---------------------------------------------------------------- creation

function Logic.newProfile()
	local parts, equipped = {}, {}
	for slot, id in Parts.starters do
		parts[id] = { level = 0, condition = 100 }
		equipped[slot] = id
	end
	local upgrades = {}
	for _, track in Upgrades.tracks do
		upgrades[track.id] = 0
	end
	return {
		version = Config.DataVersion,
		scrap = Config.StartingScrap,
		xp = 0,
		parts = parts,
		equipped = equipped,
		paint = { primary = 1, secondary = 2, glow = 1 },
		blueprints = {},
		upgrades = upgrades,
		elements = {},
		elementProgress = 0,
		elementTarget = Elements.list[1].name,
		compounds = {},
		loadout = { "", "", "" },
		stats = {
			wins = 0, losses = 0, matches = 0, hits = 0, damage = 0, casts = 0,
			repairs = 0, upgradesBought = 0, scrapEarned = 0,
		},
		achievements = {},
		challenges = { day = 0, list = {} },
		daily = { lastDay = 0, streak = 0 },
		recent = { day = 0, foes = {}, botHits = 0 },
		settings = { firstPerson = true, shake = true, sound = true, music = true, fast = false, sensitivity = 1, tutorial = 1 },
	}
end

local function number(value, default, min, max)
	if type(value) ~= "number" or value ~= value then
		return default
	end
	return math.clamp(value, min, max)
end

-- Rebuilds a valid profile from whatever was stored: fills new fields, and drops
-- ids that no longer exist in the catalogs.
function Logic.sanitize(raw)
	local p = Logic.newProfile()
	if type(raw) ~= "table" then
		return p
	end
	local function sub(name)
		return type(raw[name]) == "table" and raw[name] or {}
	end
	p.scrap = math.floor(number(raw.scrap, p.scrap, 0, Config.MaxScrap))
	p.xp = math.floor(number(raw.xp, 0, 0, 1e9))
	for id, owned in sub("parts") do
		if Parts.byId[id] and type(owned) == "table" then
			p.parts[id] = {
				level = math.floor(number(owned.level, 0, 0, Config.PartMaxLevel)),
				condition = number(owned.condition, 100, 0, 100),
			}
		end
	end
	for slot, id in sub("equipped") do
		if p.parts[id] and Parts.byId[id].slot == slot then
			p.equipped[slot] = id
		end
	end
	local paint = sub("paint")
	p.paint.primary = math.floor(number(paint.primary, 1, 1, #Config.Paints))
	p.paint.secondary = math.floor(number(paint.secondary, 2, 1, #Config.Paints))
	p.paint.glow = math.floor(number(paint.glow, 1, 1, #Config.Glows))
	for index = 1, Config.BlueprintCount do
		local bp = sub("blueprints")[tostring(index)]
		if type(bp) == "table" and type(bp.equipped) == "table" and type(bp.paint) == "table" then
			p.blueprints[tostring(index)] = bp
		end
	end
	for id in p.upgrades do
		p.upgrades[id] = math.floor(number(sub("upgrades")[id], 0, 0, Upgrades.maxLevel))
	end
	for name in sub("elements") do
		if Elements.byName[name] then
			p.elements[name] = true
		end
	end
	p.elementProgress = math.floor(number(raw.elementProgress, 0, 0, 1e6))
	p.elementTarget = ElementProgress.canTarget(p.elements, raw.elementTarget) and raw.elementTarget
		or ElementProgress.defaultTarget(p.elements)
	for id in sub("compounds") do
		if Compounds.byId[id] then
			p.compounds[id] = true
		end
	end
	local seen = {}
	for index = 1, Config.LoadoutSize do
		local id = sub("loadout")[index]
		if type(id) == "string" and p.compounds[id] and not seen[id] then
			p.loadout[index] = id
			seen[id] = true
		end
	end
	for name in p.stats do
		p.stats[name] = number(sub("stats")[name], 0, 0, 1e12)
	end
	for id in sub("achievements") do
		if achievementById[id] then
			p.achievements[id] = true
		end
	end
	local ch = sub("challenges")
	p.challenges.day = number(ch.day, 0, 0, 1e9)
	for _, entry in type(ch.list) == "table" and ch.list or {} do
		if type(entry) == "table" and challengeById[entry.id] and #p.challenges.list < Config.ChallengesPerDay then
			table.insert(p.challenges.list, {
				id = entry.id,
				progress = number(entry.progress, 0, 0, 1e9),
				claimed = entry.claimed == true,
			})
		end
	end
	p.daily.lastDay = number(sub("daily").lastDay, 0, 0, 1e9)
	p.daily.streak = number(sub("daily").streak, 0, 0, 1e9)
	p.recent.day = number(sub("recent").day, 0, 0, 1e9)
	p.recent.botHits = number(sub("recent").botHits, 0, 0, 1e9)
	if type(sub("recent").foes) == "table" then
		for id, count in sub("recent").foes do
			p.recent.foes[tostring(id)] = number(count, 0, 0, 1e6)
		end
	end
	local s = sub("settings")
	for name, default in p.settings do
		if type(s[name]) == type(default) then
			p.settings[name] = s[name]
		end
	end
	p.settings.sensitivity = number(p.settings.sensitivity, 1, 0.2, 3)
	p.settings.tutorial = number(p.settings.tutorial, 1, 0, 99) // 1
	if type(s.tutorial) ~= "number" and p.xp > 0 then
		p.settings.tutorial = 0 -- pilots from before the tutorial existed do not need it
	end
	return p
end

---------------------------------------------------------------- shared helpers

function Logic.dayOf(now: number): number
	return math.floor(now / 86400)
end

function Logic.level(p): number
	return (Levels.fromXP(p.xp))
end

function Logic.addScrap(p, amount: number)
	amount = math.max(0, math.floor(amount))
	p.scrap = math.min(p.scrap + amount, Config.MaxScrap)
	p.stats.scrapEarned += amount
end

local function spend(p, amount: number): boolean
	if amount < 0 or p.scrap < amount then
		return false
	end
	p.scrap -= amount
	return true
end

local function countKeys(t)
	local n = 0
	for _ in t do
		n += 1
	end
	return n
end

function Logic.metric(p, metric: string): number
	if metric == "elements" then
		return ElementProgress.count(p.elements)
	elseif metric == "compounds" then
		return countKeys(p.compounds)
	elseif metric == "partsOwned" then
		return countKeys(p.parts)
	end
	return p.stats[metric] or 0
end

-- Adds to a lifetime stat and to any active daily challenge that tracks it.
function Logic.track(p, metric: string, amount: number)
	p.stats[metric] = (p.stats[metric] or 0) + amount
	for _, entry in p.challenges.list do
		local def = challengeById[entry.id]
		if def.metric == metric then
			entry.progress = math.min(entry.progress + amount, def.goal)
		end
	end
end

---------------------------------------------------------------- daily state

-- Call on join and periodically. Rolls challenges and anti-farm counters over at UTC midnight.
function Logic.refreshDay(p, now: number)
	local day = Logic.dayOf(now)
	if p.recent.day ~= day then
		p.recent = { day = day, foes = {}, botHits = 0 }
	end
	if p.challenges.day ~= day or #p.challenges.list == 0 then
		local rng = Random.new(day)
		local pool = table.clone(Goals.challenges)
		local list, usedMetric = {}, {}
		while #list < Config.ChallengesPerDay and #pool > 0 do
			local def = table.remove(pool, rng:NextInteger(1, #pool))
			if not usedMetric[def.metric] then
				usedMetric[def.metric] = true
				table.insert(list, { id = def.id, progress = 0, claimed = false })
			end
		end
		p.challenges = { day = day, list = list }
	end
end

function Logic.claimDaily(p, now: number)
	local day = Logic.dayOf(now)
	if p.daily.lastDay >= day then
		return false, "Daily reward already collected. Come back tomorrow."
	end
	p.daily.streak = if p.daily.lastDay == day - 1 then p.daily.streak + 1 else 1
	p.daily.lastDay = day
	local reward = Config.DailyRewards[(p.daily.streak - 1) % #Config.DailyRewards + 1]
	Logic.addScrap(p, reward)
	return true, `Day {p.daily.streak} reward: +{reward} Scrap`
end

function Logic.claimChallenge(p, index)
	local entry = type(index) == "number" and p.challenges.list[index]
	if not entry then
		return false, "That challenge no longer exists."
	end
	local def = challengeById[entry.id]
	if entry.claimed then
		return false, "Already claimed."
	elseif entry.progress < def.goal then
		return false, "Challenge is not finished yet."
	end
	entry.claimed = true
	Logic.addScrap(p, def.scrap)
	p.xp += def.xp
	return true, `Challenge complete: +{def.scrap} Scrap`
end

function Logic.claimAchievement(p, id)
	local def = type(id) == "string" and achievementById[id]
	if not def then
		return false, "Unknown achievement."
	elseif p.achievements[id] then
		return false, "Already claimed."
	elseif Logic.metric(p, def.metric) < def.goal then
		return false, "Not finished yet."
	end
	p.achievements[id] = true
	Logic.addScrap(p, def.scrap)
	if def.part and not p.parts[def.part] then
		p.parts[def.part] = { level = 0, condition = 100 }
	end
	return true, `{def.name}: +{def.scrap} Scrap`
end

---------------------------------------------------------------- garage

function Logic.buyPart(p, id)
	local part = type(id) == "string" and Parts.byId[id]
	if not part then
		return false, "Unknown part."
	elseif p.parts[id] then
		return false, "You already own this part."
	elseif part.drop or part.award then
		return false, "This part has to be earned."
	elseif Logic.level(p) < part.level then
		return false, `Requires level {part.level}.`
	elseif not spend(p, part.price) then
		return false, `You need {part.price - p.scrap} more Scrap.`
	end
	p.parts[id] = { level = 0, condition = 100 }
	return true, `Bought {part.name}`
end

function Logic.equipPart(p, id)
	local part = type(id) == "string" and Parts.byId[id]
	if not part or not p.parts[id] then
		return false, "You do not own that part."
	end
	p.equipped[part.slot] = id
	return true, `{part.name} equipped`
end

function Logic.upgradePart(p, id)
	local part = type(id) == "string" and Parts.byId[id]
	local owned = part and p.parts[id]
	if not owned then
		return false, "You do not own that part."
	elseif part.slot == "Cosmetic" then
		return false, "Cosmetics cannot be upgraded."
	elseif owned.level >= Config.PartMaxLevel then
		return false, "This part is at its maximum level."
	end
	local cost = Upgrades.partCost(part.price, owned.level)
	if not spend(p, cost) then
		return false, `You need {cost - p.scrap} more Scrap.`
	end
	owned.level += 1
	Logic.track(p, "upgradesBought", 1)
	return true, `{part.name} is now level {owned.level}`
end

function Logic.setPaint(p, role, index)
	local list = if role == "glow" then Config.Glows else Config.Paints
	if (role ~= "primary" and role ~= "secondary" and role ~= "glow") or type(index) ~= "number" or not list[index] then
		return false, "Invalid paint."
	end
	p.paint[role] = index
	return true, "Paint applied"
end

local function blueprintKey(index): string?
	if type(index) == "number" and index % 1 == 0 and index >= 1 and index <= Config.BlueprintCount then
		return tostring(index)
	end
	return nil
end

function Logic.saveBlueprint(p, index)
	local key = blueprintKey(index)
	if not key then
		return false, "Invalid blueprint slot."
	end
	p.blueprints[key] = { equipped = table.clone(p.equipped), paint = table.clone(p.paint), loadout = table.clone(p.loadout) }
	return true, `Saved to Blueprint {key}`
end

function Logic.loadBlueprint(p, index)
	local key = blueprintKey(index)
	local bp = key and p.blueprints[key]
	if not bp then
		return false, "That blueprint is empty."
	end
	for slot, id in bp.equipped do
		if p.parts[id] and Parts.byId[id].slot == slot then
			p.equipped[slot] = id
		end
	end
	for role, value in bp.paint do
		Logic.setPaint(p, role, value)
	end
	if type(bp.loadout) == "table" then
		p.loadout = { "", "", "" }
		for slot = 1, Config.LoadoutSize do
			local id = bp.loadout[slot]
			if id and id ~= "" then
				Logic.equipCompound(p, slot, id)
			end
		end
	end
	return true, `Blueprint {key} loaded`
end

function Logic.buyUpgrade(p, id)
	local track = type(id) == "string" and Upgrades.byId[id]
	if not track then
		return false, "Unknown upgrade."
	end
	local level = p.upgrades[id]
	if level >= Upgrades.maxLevel then
		return false, "This system is fully upgraded."
	end
	local cost = Upgrades.cost(level)
	if not spend(p, cost) then
		return false, `You need {cost - p.scrap} more Scrap.`
	end
	p.upgrades[id] = level + 1
	Logic.track(p, "upgradesBought", 1)
	return true, `{track.name} upgraded to level {level + 1}`
end

---------------------------------------------------------------- repairs

function Logic.repairCost(p, id): number
	local owned = p.parts[id]
	local missing = owned and (100 - owned.condition) / 100 or 0
	if missing <= 0.001 then
		return 0
	end
	return math.ceil((Config.Repair.MinCostPerPart + Parts.byId[id].price * Config.Repair.CostFactor) * missing)
end

function Logic.repairPart(p, id)
	if type(id) ~= "string" or not p.parts[id] then
		return false, "You do not own that part."
	end
	local cost = Logic.repairCost(p, id)
	if cost == 0 then
		return false, "This part is already in perfect condition."
	elseif not spend(p, cost) then
		return false, `You need {cost - p.scrap} more Scrap.`
	end
	p.parts[id].condition = 100
	Logic.track(p, "repairs", 1)
	return true, `{Parts.byId[id].name} repaired`
end

function Logic.repairAll(p)
	local total = 0
	for _, id in p.equipped do
		total += Logic.repairCost(p, id)
	end
	if total == 0 then
		return false, "Your robot is already in perfect condition."
	elseif not spend(p, total) then
		return false, `You need {total - p.scrap} more Scrap. Try a free patch.`
	end
	for _, id in p.equipped do
		p.parts[id].condition = 100
	end
	Logic.track(p, "repairs", 1)
	return true, `Robot fully repaired for {total} Scrap`
end

-- Free, so a broke player is never stuck with a wrecked robot.
function Logic.patch(p)
	local patched = false
	for _, id in p.equipped do
		local owned = p.parts[id]
		if owned.condition < Config.Repair.PatchBelow then
			owned.condition = Config.Repair.PatchTo
			patched = true
		end
	end
	if not patched then
		return false, `Free patches fix parts below {Config.Repair.PatchBelow}% condition.`
	end
	return true, `Worn parts patched to {Config.Repair.PatchTo}%`
end

---------------------------------------------------------------- elements and crafting

function Logic.setElementTarget(p, name)
	if type(name) ~= "string" or not ElementProgress.canTarget(p.elements, name) then
		return false, "That element cannot be researched yet."
	end
	p.elementTarget = name
	return true, `Now researching {name}`
end

-- Adds counted hits and unlocks elements. Returns the list of names unlocked.
function Logic.addElementHits(p, hits: number): { string }
	local unlocked = {}
	p.elementProgress += math.max(0, math.floor(hits))
	while p.elementTarget ~= "" do
		local need = ElementProgress.needed(ElementProgress.count(p.elements))
		if p.elementProgress < need then
			break
		end
		p.elementProgress -= need
		p.elements[p.elementTarget] = true
		table.insert(unlocked, p.elementTarget)
		p.elementTarget = ElementProgress.defaultTarget(p.elements)
	end
	if p.elementTarget == "" then
		p.elementProgress = 0
	end
	return unlocked
end

-- `names` comes straight from the client, so nothing about it is trusted.
function Logic.craft(p, names)
	if type(names) ~= "table" then
		return false, "Pick 2 to 4 elements."
	end
	local clean, seen = {}, {}
	for key, name in names do
		if type(key) ~= "number" or #clean >= 4 then
			return false, "Use 2 to 4 different elements."
		end
		if type(name) ~= "string" or not Elements.byName[name] then
			return false, "Only basic elements can be combined."
		elseif seen[name] then
			return false, "Each element can only be used once per recipe."
		elseif not p.elements[name] then
			return false, `You have not unlocked {name}.`
		end
		seen[name] = true
		table.insert(clean, name)
	end
	if #clean < 2 then
		return false, "Use 2 to 4 different elements."
	end
	local compound = Compounds.byKey[Compounds.keyOf(clean)]
	if not compound then
		return false, "Unstable mix. Those elements do not react."
	elseif p.compounds[compound.id] then
		return false, `You already forged {compound.name}.`
	elseif not spend(p, compound.cost) then
		return false, `Forging this needs {compound.cost - p.scrap} more Scrap.`
	end
	p.compounds[compound.id] = true
	p.xp += 40
	for slot = 1, Config.LoadoutSize do
		if p.loadout[slot] == "" then
			p.loadout[slot] = compound.id
			break
		end
	end
	return true, `Forged {compound.name}!`, compound.id
end

-- An empty id clears the slot. Equipping something already installed moves it.
function Logic.equipCompound(p, slot, id)
	if type(slot) ~= "number" or slot % 1 ~= 0 or slot < 1 or slot > Config.LoadoutSize then
		return false, "Invalid slot."
	end
	if id == "" or id == nil then
		p.loadout[slot] = ""
		return true, "Slot cleared"
	end
	if type(id) ~= "string" or not p.compounds[id] then
		return false, "You have not forged that compound."
	end
	for other = 1, Config.LoadoutSize do
		if p.loadout[other] == id then
			p.loadout[other] = p.loadout[slot]
		end
	end
	p.loadout[slot] = id
	return true, `{Compounds.byId[id].name} installed in slot {slot}`
end

function Logic.setSetting(p, name, value)
	local current = nil
	if type(name) == "string" then
		current = p.settings[name]
	end
	if current == nil or type(value) ~= type(current) then
		return false, "Invalid setting."
	end
	if name == "sensitivity" then
		value = number(value, 1, 0.2, 3)
	elseif name == "tutorial" then
		value = number(value, 1, 0, 99) // 1
	end
	p.settings[name] = value
	return true, ""
end

---------------------------------------------------------------- battle results

--[[
	result = {
		outcome = "win" | "loss" | "draw", bot = boolean, foeId = string?,
		hits, damage, casts = number, seconds = number,
		wear = { [slot] = condition lost }, roll = 0..1, pick = 0..1 (random numbers)
	}
]]
function Logic.applyMatch(p, result, now: number)
	Logic.refreshDay(p, now)
	local R = Config.Rewards
	local hits = math.min(result.hits, Config.Hits.MaxPerMatch)
	local scale = 1

	if result.bot then
		scale = Config.Match.BotRewardScale
		hits = math.min(hits, math.max(0, Config.Hits.BotHitsPerDay - p.recent.botHits))
		p.recent.botHits += hits
	else
		local fought = (p.recent.foes[result.foeId] or 0) + 1
		p.recent.foes[result.foeId] = fought
		scale = Config.Hits.FoeMultipliers[fought] or 0
		hits = math.floor(hits * scale)
	end

	-- Instant forfeits and robots that never fought earn nothing.
	local fair = result.seconds >= Config.Hits.MinMatchSeconds or result.outcome == "win"
	local fought = result.damage > 0
	if result.seconds < Config.Hits.MinMatchSeconds then
		scale *= 0.25
		hits = math.min(hits, 8)
	end
	if not fair or not fought then
		scale = 0
	end

	local base = if result.outcome == "win" then R.Win elseif result.outcome == "draw" then R.Draw else R.Loss
	local scrap = math.floor((base + math.min(result.hits * R.PerHit, R.MaxHitBonus)) * scale + 0.5)
	local xp = math.floor((if result.outcome == "win" then R.WinXP else R.LossXP) * scale + 0.5)

	local levelBefore = Logic.level(p)
	Logic.addScrap(p, scrap)
	p.xp += xp

	if scale > 0 then
		Logic.track(p, "matches", 1)
		-- Practice wins never feed the win leaderboard or win achievements.
		if not result.bot then
			Logic.track(p, if result.outcome == "win" then "wins" else "losses", 1)
		end
		Logic.track(p, "damage", math.floor(result.damage))
		Logic.track(p, "casts", result.casts)
	end
	Logic.track(p, "hits", hits)
	local unlocked = Logic.addElementHits(p, hits)

	for slot, loss in result.wear do
		local owned = p.parts[p.equipped[slot]]
		if owned then
			owned.condition = math.clamp(owned.condition - loss, 0, 100)
		end
	end

	local drop
	if result.outcome == "win" and not result.bot and scale > 0 and result.roll < R.DropChance then
		local missing = {}
		for _, id in Parts.drops do
			if not p.parts[id] then
				table.insert(missing, id)
			end
		end
		if #missing > 0 then
			drop = missing[math.clamp(math.floor(result.pick * #missing) + 1, 1, #missing)]
			p.parts[drop] = { level = 0, condition = 100 }
		end
	end

	return {
		outcome = result.outcome,
		scrap = scrap,
		xp = xp,
		hits = hits,
		damage = math.floor(result.damage),
		unlocked = unlocked,
		drop = drop,
		level = Logic.level(p),
		leveledUp = Logic.level(p) > levelBefore,
		reduced = scale < 1 and not result.bot,
	}
end

return Logic
