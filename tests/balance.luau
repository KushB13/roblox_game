-- Bot-versus-bot simulation for tuning. Not a pass/fail test except for the limits at the end.
local Mock = require("./mock")
local T = require("./check")
local section = require("@lune/process").args[1] -- weapons | parts | upgrades | compounds1..4 (nothing = all)
local function on(name)
	return section == nil or section == name
end
local world = Mock.world()
local vm = world.vm()
local Shared = world.game:GetService("ReplicatedStorage").Shared
local Config, Parts, Compounds, Stats, Upgrades = vm.require(Shared.Config), vm.require(Shared.Parts), vm.require(Shared.Compounds), vm.require(Shared.Stats), vm.require(Shared.Upgrades)
local Logic = vm.require(world.server.Logic.ProfileLogic)
local Engine = vm.require(world.server.Logic.CombatEngine)
local Brain = vm.require(world.server.Logic.BotBrain)
local V3 = vm.env.Vector3

local function build(o)
	o = o or {}
	local p = Logic.newProfile()
	for slot, id in o.parts or {} do
		p.equipped[slot] = id
		p.parts[id] = { level = 0, condition = 100 }
	end
	for id, level in o.upgrades or {} do
		p.upgrades[id] = level
	end
	return { stats = Stats.compute(p.equipped, p.parts, p.upgrades), weapon = Parts.byId[p.equipped.Weapon].weapon, loadout = o.loadout or { "", "", "" } }
end

-- Crude kinematics: walk speed, impulses with friction, 50-stud arena radius, no cover.
local function fight(A, B, seed)
	local e
	e = Engine.new({
		raycast = function(_, to)
			return if to.Y < -3 then to else nil
		end,
		emit = function() end,
		move = function(f, kind, v)
			if kind == "teleport" then
				f.pos = v
			else
				f.push = V3.new(v.X, 0, v.Z) * 0.6
			end
		end,
	}, seed)
	e.floorY = 0
	local a = e:addFighter(1, A.stats, A.weapon, A.loadout, V3.new(0, 0, 25))
	local b = e:addFighter(2, B.stats, B.weapon, B.loadout, V3.new(0, 0, -25))
	local ba, bb = Brain.new(0.7, seed * 2 + 1), Brain.new(0.7, seed * 3 + 5)
	local dt = 1 / 30
	while e.time < 120 do
		for _, x in { { a, b, ba }, { b, a, bb } } do
			local me, foe, brain = x[1], x[2], x[3]
			local dir = brain:think(e, me, foe)
			me.velocity = dir * e:speedOf(me)
			local push = me.push or V3.zero
			me.push = push * 0.9
			local p = me.pos + (me.velocity + push) * dt
			local flat = V3.new(p.X, 0, p.Z)
			me.pos = if flat.Magnitude > 50 then flat.Unit * 50 else flat
		end
		e:step(dt)
		if e:result(false) then
			break
		end
	end
	return e:result(true), e.time, a, b
end

-- Average health margin at the end, from -1 to 1. Bot fights have little randomness, so win
-- rate would exaggerate small edges; margin shows how big the edge really is.
local function series(A, B, n)
	local margin, time, hits = 0, 0, 0
	for i = 1, n do
		local t, a, b, _
		if i % 2 == 0 then
			_, t, a, b = fight(A, B, i * 17)
		else
			_, t, b, a = fight(B, A, i * 17)
		end
		margin += a.hp / a.stats.health - b.hp / b.stats.health
		hits += a.hits
		time += t
	end
	return margin / n, time / n, hits / n
end

local N = 30
local bad = {}
local function row(name, limit, ...)
	local m, t, h = ...
	print(string.format("  %-15s %+.2f  %3.0fs  %2.0f hits%s", name, m, t, h, if m > limit then "   <-- too strong" else ""))
	if m > limit then
		table.insert(bad, name)
	end
	return m
end

if on("weapons") then
	print("Weapons vs Wrench Club")
	for _, part in Parts.bySlot.Weapon do
		row(part.id, 0.5, series(build({ parts = { Weapon = part.id } }), build(), N))
	end
end
if on("parts") then
	print("Single part vs starter")
	for _, part in Parts.list do
		if part.slot ~= "Weapon" and part.slot ~= "Cosmetic" and part.price > 0 then
			row(part.id, 0.45, series(build({ parts = { [part.slot] = part.id }, loadout = { "SlagShot", "Emberlash", "" } }), build({ loadout = { "SlagShot", "Emberlash", "" } }), 16))
		end
	end
end
if on("upgrades") then
	print("Six levels in one track vs none")
	local kit = { "SlagShot", "Emberlash", "" }
	local maxed = {}
	for _, track in Upgrades.tracks do
		maxed[track.id] = 10
		row(track.id, 0.35, series(build({ upgrades = { [track.id] = 6 }, loadout = kit }), build({ loadout = kit }), N))
	end
	row("all maxed", 1, series(build({ upgrades = maxed, loadout = kit }), build({ loadout = kit }), 10))
end
local byRarity = {}
for i, c in Compounds.list do
	if on("compounds" .. (i % 4 + 1)) then
		local m = row(c.rarity:sub(1, 1) .. " " .. c.id, 0.5, series(build({ loadout = { c.id, "", "" } }), build(), 16))
		byRarity[c.rarity] = byRarity[c.rarity] or { 0, 0 }
		byRarity[c.rarity][1] += m
		byRarity[c.rarity][2] += 1
	end
end
if section == nil then
	for r, v in byRarity do
		print(string.format("  average %-10s %+.2f", r, v[1] / v[2]))
	end
end
T.test("no single choice dominates", function()
	T.eq(table.concat(bad, ", "), "")
end)
T.finish()
