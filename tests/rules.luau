-- Catalog, economy, crafting and combat rule tests.
local Mock = require("./mock")
local T = require("./check")
local world = Mock.world()
local vm = world.vm()
local Shared = world.game:GetService("ReplicatedStorage").Shared
local function shared(n)
	return vm.require(Shared:FindFirstChild(n))
end
local Config, Parts, Elements, Compounds = shared("Config"), shared("Parts"), shared("Elements"), shared("Compounds")
local Goals, Stats, Upgrades, Progress = shared("Goals"), shared("Stats"), shared("Upgrades"), shared("ElementProgress")
local Logic = vm.require(world.server.Logic.ProfileLogic)
local Engine = vm.require(world.server.Logic.CombatEngine)
local V3 = vm.env.Vector3
local NOW = 1_800_000_000

print("Catalogs")
T.test("36 unique elements in six tiers", function()
	T.eq(#Elements.list, 36)
	local seen = {}
	for _, e in Elements.list do
		assert(not seen[e.name], e.name)
		seen[e.name] = true
	end
end)
T.test("recipes use 2-4 different basic elements and never repeat", function()
	local keys, names, used = {}, {}, {}
	for _, c in Compounds.list do
		assert(#c.recipe >= 2 and #c.recipe <= 4, c.name)
		local inRecipe = {}
		for _, e in c.recipe do
			assert(Elements.byName[e], `{c.name} uses non-element {e}`)
			assert(not inRecipe[e], `{c.name} repeats {e}`)
			inRecipe[e] = true
			used[e] = (used[e] or 0) + 1
		end
		local key = Compounds.keyOf(c.recipe)
		assert(not keys[key], `{c.name} shares a recipe with {keys[key]}`)
		assert(not names[c.name] and not Elements.byName[c.name])
		keys[key], names[c.name] = c.name, true
	end
	for _, e in Elements.list do
		assert((used[e.name] or 0) >= 2, `{e.name} is used in fewer than 2 recipes`)
	end
end)
T.test("compound names have at most two words", function()
	for _, c in Compounds.list do
		local _, spaces = c.name:gsub(" ", "")
		assert(spaces <= 1, c.name)
	end
end)
T.test("every compound has a unique behaviour signature", function()
	local seen = {}
	for _, c in Compounds.list do
		local bits = { c.kind }
		for _, list in { c.effects or {}, c.selfEffects or {} } do
			for _, e in list do
				table.insert(bits, e[1])
			end
			table.insert(bits, "|")
		end
		for _, flag in { "homing", "splash", "leech", "blocks", "delay", "count" } do
			table.insert(bits, if c[flag] then flag else "")
		end
		local s = table.concat(bits, ",")
		assert(not seen[s], `{c.name} behaves like {seen[s]}: {s}`)
		seen[s] = c.name
		assert(Engine.kinds[c.kind], c.kind)
	end
end)
T.test("the example recipes from the design brief all work", function()
	for _, r in { { "Fire", "Air" }, { "Water", "Ice" }, { "Sand", "Metal" }, { "Shadow", "Light" }, { "Gravity", "Space" }, { "Nature", "Water", "Earth" }, { "Lightning", "Storm", "Energy" }, { "Crystal", "Light", "Star", "Energy" } } do
		assert(Compounds.byKey[Compounds.keyOf(r)], table.concat(r, "+"))
	end
end)
T.test("parts: unique ids, a free starter per slot, cosmetics have no stats", function()
	for _, slot in Config.Slots do
		assert(Parts.starters[slot], slot)
	end
	for _, p in Parts.list do
		if p.slot == "Cosmetic" then
			T.eq(next(p.stats), nil, p.id)
		end
		for stat in p.stats do
			assert(Config.BaseStats[stat], `{p.id} has unknown stat {stat}`)
		end
	end
end)
T.test("crafting options open up steadily with default research", function()
	local p = Logic.newProfile()
	local counts = {}
	for i = 1, 36 do
		Logic.addElementHits(p, Progress.needed(Progress.count(p.elements)))
		local n = 0
		for _, c in Compounds.list do
			local ok = true
			for _, e in c.recipe do
				ok = ok and p.elements[e]
			end
			n += if ok then 1 else 0
		end
		counts[i] = n
	end
	assert(counts[4] >= 1, "nothing craftable after 4 elements")
	assert(counts[6] >= 4)
	T.eq(counts[36], #Compounds.list)
	T.eq(p.elementTarget, "")
end)

print("Economy")
T.test("buying charges once and cannot be repeated", function()
	local p = Logic.newProfile()
	p.scrap = 500
	assert(Logic.buyPart(p, "VisorBlock"))
	T.eq(p.scrap, 280)
	assert(not Logic.buyPart(p, "VisorBlock"))
	T.eq(p.scrap, 280)
end)
T.test("failed purchases change nothing", function()
	local p = Logic.newProfile()
	for _, id in { "TitanKeel", "ChampionCape", "AlchemistRing", "nope" } do
		p.scrap = if id == "TitanKeel" then 100 else 1e6
		local before = p.scrap
		assert(not Logic.buyPart(p, id), id)
		T.eq(p.scrap, before)
		assert(not p.parts[id])
	end
	assert(not Logic.buyPart(p, nil))
	assert(not Logic.buyPart(p, {}))
	assert(not Logic.equipPart(p, "TitanKeel"))
end)
T.test("upgrades stop at their caps", function()
	local p = Logic.newProfile()
	p.scrap = 1e6
	for _ = 1, 30 do
		Logic.buyUpgrade(p, "Health")
		Logic.upgradePart(p, "CrateFrame")
	end
	T.eq(p.upgrades.Health, 10)
	T.eq(p.parts.CrateFrame.level, 5)
end)
T.test("hostile inputs never error or grant anything", function()
	local p = Logic.newProfile()
	p.scrap = 1000
	local bad = { 0 / 0, -1, math.huge, 1.5, "", "x", {}, { { "Fire" } }, true }
	for _, name in { "buyPart", "equipPart", "upgradePart", "buyUpgrade", "repairPart", "craft", "setElementTarget", "saveBlueprint", "loadBlueprint", "claimChallenge", "claimAchievement" } do
		for _, v in bad do
			assert(not Logic[name](p, v), `{name} accepted {v}`)
		end
		assert(not Logic[name](p, nil), name)
	end
	for _, v in bad do
		assert(not Logic.setPaint(p, "primary", v))
		assert(not Logic.setPaint(p, v, 1))
		assert(not Logic.equipCompound(p, v, "Emberlash"))
		assert(not Logic.setSetting(p, v, v))
	end
	T.eq(p.scrap, 1000)
end)
T.test("daily reward pays once per day and tracks the streak", function()
	local p = Logic.newProfile()
	assert(Logic.claimDaily(p, NOW))
	assert(not Logic.claimDaily(p, NOW + 60))
	assert(Logic.claimDaily(p, NOW + 86400))
	T.eq(p.daily.streak, 2)
	assert(Logic.claimDaily(p, NOW + 86400 * 4))
	T.eq(p.daily.streak, 1)
end)
T.test("challenges and achievements pay once", function()
	local p = Logic.newProfile()
	Logic.refreshDay(p, NOW)
	T.eq(#p.challenges.list, 3)
	assert(not Logic.claimChallenge(p, 1))
	p.challenges.list[1].progress = 1e9
	assert(Logic.claimChallenge(p, 1))
	assert(not Logic.claimChallenge(p, 1))
	assert(not Logic.claimAchievement(p, "FirstWin"))
	p.stats.wins = 1
	assert(Logic.claimAchievement(p, "FirstWin"))
	assert(not Logic.claimAchievement(p, "FirstWin"))
end)
T.test("repairs cost scrap, patches are free and limited", function()
	local p = Logic.newProfile()
	p.parts.CrateFrame.condition = 20
	p.parts.StompLegs.condition = 60
	local before = p.scrap
	assert(Logic.patch(p))
	T.eq(p.parts.CrateFrame.condition, Config.Repair.PatchTo)
	T.eq(p.parts.StompLegs.condition, 60)
	T.eq(p.scrap, before)
	assert(not Logic.patch(p))
	assert(Logic.repairAll(p))
	assert(p.scrap < before)
	T.eq(p.parts.StompLegs.condition, 100)
	assert(not Logic.repairAll(p))
end)
T.test("blueprints restore equipment, paint and compounds", function()
	local p = Logic.newProfile()
	p.scrap = 1e5
	p.compounds.Emberlash = true
	Logic.buyPart(p, "VisorBlock")
	Logic.equipPart(p, "VisorBlock")
	Logic.setPaint(p, "primary", 4)
	Logic.equipCompound(p, 2, "Emberlash")
	assert(Logic.saveBlueprint(p, 1))
	Logic.equipPart(p, "ScoutDome")
	Logic.equipCompound(p, 2, "")
	Logic.setPaint(p, "primary", 1)
	assert(Logic.loadBlueprint(p, 1))
	T.eq(p.equipped.Head, "VisorBlock")
	T.eq(p.paint.primary, 4)
	T.eq(p.loadout[2], "Emberlash")
	assert(not Logic.loadBlueprint(p, 2))
end)

print("Crafting")
T.test("strict crafting rules", function()
	local p = Logic.newProfile()
	p.scrap = 1e5
	for _, e in { "Fire", "Air", "Water", "Earth", "Metal" } do
		p.elements[e] = true
	end
	assert(not Logic.craft(p, { "Fire" }), "one element")
	assert(not Logic.craft(p, { "Fire", "Fire" }), "duplicate")
	assert(not Logic.craft(p, { "Fire", "Air", "Water", "Earth", "Metal" }), "five elements")
	assert(not Logic.craft(p, { "Lightning", "Metal" }), "locked element")
	assert(not Logic.craft(p, { "Fire", "Water" }), "no reaction")
	T.eq(p.scrap, 1e5, "failed crafts are free")
	assert(Logic.craft(p, { "Air", "Fire" }), "order does not matter")
	local after = p.scrap
	assert(not Logic.craft(p, { "Fire", "Air" }), "no duplicate rewards")
	T.eq(p.scrap, after)
	assert(not Logic.craft(p, { "Emberlash", "Fire" }), "compound + element")
	assert(not Logic.craft(p, { "Emberlash", "Mudlock" }), "compound + compound")
end)
T.test("elements cannot be equipped or cast", function()
	local p = Logic.newProfile()
	p.elements.Fire = true
	assert(not Logic.equipCompound(p, 1, "Fire"))
	local e = Engine.new({ raycast = function() end, emit = function() end, move = function() end })
	local f = e:addFighter(1, Stats.compute(p.equipped, p.parts, p.upgrades), Parts.byId.WrenchClub.weapon, { "Fire", "", "" }, V3.zero)
	assert(not e:cast(f, 1, V3.new(0, 0, -5)))
end)
T.test("one compound cannot fill two slots", function()
	local p = Logic.newProfile()
	p.compounds.Emberlash, p.compounds.Mudlock = true, true
	Logic.equipCompound(p, 1, "Emberlash")
	Logic.equipCompound(p, 2, "Mudlock")
	Logic.equipCompound(p, 2, "Emberlash")
	T.eq(p.loadout[2], "Emberlash")
	T.eq(p.loadout[1], "Mudlock")
end)

print("Match rewards")
local function result(over)
	local r = { outcome = "win", bot = false, foeId = "9", hits = 20, damage = 400, casts = 5, seconds = 60, wear = { Chassis = 12 }, roll = 1, pick = 0 }
	for k, v in over or {} do
		r[k] = v
	end
	return r
end
T.test("winning pays more than losing, and losing still progresses", function()
	local a, b = Logic.newProfile(), Logic.newProfile()
	local w = Logic.applyMatch(a, result(), NOW)
	local l = Logic.applyMatch(b, result({ outcome = "loss" }), NOW)
	assert(w.scrap > l.scrap and l.scrap > 0)
	T.eq(w.hits, l.hits, "element progress depends on hits, not the outcome")
	assert(#l.unlocked >= 1)
	T.eq(b.parts.CrateFrame.condition, 88)
end)
T.test("repeating the same opponent fades to zero", function()
	local p = Logic.newProfile()
	local last
	for _ = 1, 6 do
		last = Logic.applyMatch(p, result(), NOW)
	end
	T.eq(last.scrap, 0)
	T.eq(last.hits, 0)
	assert(Logic.applyMatch(p, result({ foeId = "10" }), NOW).scrap > 0)
	assert(Logic.applyMatch(p, result(), NOW + 86400).scrap > 0, "resets next day")
end)
T.test("instant forfeits and passive players earn nothing", function()
	local p = Logic.newProfile()
	T.eq(Logic.applyMatch(p, result({ outcome = "loss", seconds = 3 }), NOW).scrap, 0)
	T.eq(Logic.applyMatch(p, result({ outcome = "loss", damage = 0, hits = 0 }), NOW).scrap, 0)
end)
T.test("practice hits are capped per day and never count as wins", function()
	local p = Logic.newProfile()
	local total = 0
	for _ = 1, 10 do
		total += Logic.applyMatch(p, result({ bot = true, hits = 40 }), NOW).hits
	end
	T.eq(total, Config.Hits.BotHitsPerDay)
	T.eq(p.stats.wins, 0)
end)

print("Saved data")
T.test("a corrupt or old save is repaired, not wiped", function()
	T.eq(Logic.sanitize(nil).scrap, Config.StartingScrap)
	local p = Logic.sanitize({ scrap = 777, parts = { Gone = {}, VisorBlock = { level = 99 } }, equipped = { Head = "VisorBlock", Arms = "VisorBlock" }, elements = { Fire = true, Cheese = true }, loadout = { "Nope" }, upgrades = "bad", stats = { wins = 0 / 0 } })
	T.eq(p.scrap, 777)
	T.eq(p.parts.VisorBlock.level, 5)
	T.eq(p.equipped.Head, "VisorBlock")
	T.eq(p.equipped.Arms, "PistonArms")
	assert(p.elements.Fire and not p.elements.Cheese)
	T.eq(p.stats.wins, 0)
end)
T.test("sanitize keeps a healthy profile unchanged", function()
	local p = Logic.newProfile()
	p.scrap = 1e5
	Logic.refreshDay(p, NOW)
	Logic.addElementHits(p, 80)
	Logic.craft(p, { "Fire", "Air" })
	Logic.saveBlueprint(p, 3)
	Logic.applyMatch(p, result(), NOW)
	local function same(a, b, path)
		if type(a) ~= "table" then
			T.eq(b, a, path)
			return
		end
		for k, v in a do
			same(v, b[k], path .. "." .. tostring(k))
		end
	end
	local q = Logic.sanitize(Mock.copy(p))
	same(p, q, "p")
	same(q, p, "q")
end)

print("Combat")
local function duel(loadoutA)
	local moves, events = {}, {}
	local e = Engine.new({
		raycast = function() end,
		emit = function(x)
			table.insert(events, x)
		end,
		move = function(f, kind, v)
			table.insert(moves, { f = f, kind = kind, v = v })
		end,
	}, 7)
	e.floorY = 0
	local p = Logic.newProfile()
	local s = Stats.compute(p.equipped, p.parts, p.upgrades)
	local a = e:addFighter(1, table.clone(s), Parts.byId.WrenchClub.weapon, loadoutA or { "", "", "" }, V3.new(0, 0, 0))
	local b = e:addFighter(2, table.clone(s), Parts.byId.WrenchClub.weapon, { "Emberlash", "", "" }, V3.new(0, 0, -8))
	return e, a, b, moves, events
end
T.test("weapon obeys range, facing and cooldown", function()
	local e, a, b = duel()
	assert(e:cast(a, 0, b.pos))
	assert(b.hp < b.stats.health)
	assert(not e:cast(a, 0, b.pos), "cooldown")
	e:step(1)
	local hp = b.hp
	e:cast(a, 0, V3.new(0, 0, 50))
	T.eq(b.hp, hp, "facing away")
	e:step(1)
	b.pos = V3.new(0, 0, -40)
	e:cast(a, 0, b.pos)
	T.eq(b.hp, hp, "out of range")
end)
T.test("walls stop shots", function()
	local e, a, b = duel({ "SlagShot", "", "" })
	b.pos = V3.new(0, 0, -30)
	e.hooks.raycast = function()
		return V3.new(0, 0, -5)
	end
	e:cast(a, 1, b.pos)
	for _ = 1, 60 do
		e:step(1 / 30)
	end
	T.eq(b.hp, b.stats.health)
end)
T.test("every compound runs, costs energy and does something", function()
	for _, c in Compounds.list do
		local e, a, b, moves = duel({ c.id, "", "" })
		b.pos = V3.new(0, 0, if c.kind == "dash" then -6 else -11)
		for _ = 1, 40 do
			e:step(1 / 30)
		end
		a.hp -= 100
		local energy, hp, mine = a.energy, b.hp, a.hp
		b.energy = 50
		assert(e:cast(a, 1, b.pos), c.name)
		assert(a.energy < energy, c.name .. " is free")
		assert(not e:cast(a, 1, b.pos), c.name .. " ignores cooldown")
		local changed = next(a.status) ~= nil or #moves > 0
		for _ = 1, 90 do
			e:step(1 / 30)
		end
		assert(changed or b.hp < hp or a.hp > mine or #moves > 0, c.name .. " did nothing")
		if c.damage and c.damage > 0 then
			assert(b.hp < hp, c.name .. " dealt no damage")
		end
		assert(hp - b.hp < 0.45 * b.stats.health, `{c.name} removes {(hp - b.hp) / b.stats.health} of a health bar`)
		assert(#e.projectiles == 0 or c.speed and c.speed < 45, c.name .. " leaked projectiles")
	end
end)
T.test("control effects cannot be chained", function()
	local e, a, b = duel()
	e:apply(b, "root", 1, 1.5, a.pos)
	assert(e:has(b, "root"))
	for _ = 1, 50 do
		e:step(1 / 30)
	end
	assert(not e:has(b, "root"))
	e:apply(b, "root", 1, 1.5, a.pos)
	assert(not e:has(b, "root"), "immunity window")
end)
T.test("hits on an idle robot or in rapid bursts do not farm progress", function()
	local e, a, b = duel()
	b.hp = 1e9
	for _ = 1, 30 * 30 do
		e:step(1 / 30)
		e:cast(a, 0, b.pos)
	end
	assert(a.hits > 0 and a.hits <= Config.Hits.IdleSeconds / 0.62 + 1, `counted {a.hits}`)
end)
T.test("reflect between two reflecting robots terminates", function()
	local e, a, b = duel()
	e:apply(a, "reflect", 0.5, 5, a.pos)
	e:apply(b, "reflect", 0.5, 5, a.pos)
	e:cast(a, 0, b.pos)
end)

T.finish()
