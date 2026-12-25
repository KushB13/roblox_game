-- Decides what a practice robot does. Uses the same Engine:cast as players, so it
-- obeys the same cooldowns, energy costs and status effects.
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local Parts = require(Shared.Parts)
local Compounds = require(Shared.Compounds)

local BotBrain = {}
BotBrain.__index = BotBrain

BotBrain.names = { "Rivet", "Clank", "Dynamo", "Sprocket", "Bolt-9", "Gasket", "Torque", "Cogsworth", "Pistonia", "Hex" }

-- skill: 0 (easy) to 1 (hard)
function BotBrain.new(skill: number, seed: number)
	return setmetatable({ skill = skill, rng = Random.new(seed), thinkAt = 0, strafe = 1, strafeUntil = 0 }, BotBrain)
end

-- Builds a robot whose catalog budget roughly follows the player's level.
function BotBrain.build(level: number, seed: number)
	local rng = Random.new(seed)
	local equipped, owned, upgrades = {}, {}, {}
	for _, slot in Config.Slots do
		local options = {}
		for _, part in Parts.bySlot[slot] do
			if part.level <= level and not part.drop and not part.award then
				table.insert(options, part.id)
			end
		end
		local id = options[rng:NextInteger(1, #options)]
		equipped[slot] = id
		owned[id] = { level = math.clamp(level // 5, 0, Config.PartMaxLevel), condition = rng:NextInteger(55, 100) }
	end
	for _, id in { "Health", "Armor", "Speed", "Attack", "Energy", "Weapon", "Defense", "Special" } do
		upgrades[id] = math.clamp(level // 3, 0, 10)
	end
	local rank = { Common = 1, Uncommon = 4, Rare = 7, Epic = 11, Legendary = 15 }
	local pool, loadout = {}, {}
	for _, compound in Compounds.list do
		if rank[compound.rarity] <= level then
			table.insert(pool, compound.id)
		end
	end
	for slot = 1, Config.LoadoutSize do
		-- Bots facing brand new players carry a single compound.
		loadout[slot] = if slot == 1 or level >= 3 then table.remove(pool, rng:NextInteger(1, #pool)) else ""
	end
	local paint = {
		primary = rng:NextInteger(1, #Config.Paints),
		secondary = rng:NextInteger(1, #Config.Paints),
		glow = rng:NextInteger(1, #Config.Glows),
	}
	return { equipped = equipped, parts = owned, upgrades = upgrades, loadout = loadout, paint = paint }
end

local CLOSE = { cone = true, nova = true, aura = true }

function BotBrain:wants(engine, me, foe, ability, distance: number): boolean
	local kind = ability.kind
	if CLOSE[kind] then
		return distance <= (ability.range or ability.radius) * 0.9
	elseif kind == "dash" then
		return ability.damage == 0 and distance > 40 or ability.damage > 0 and distance > 8 and distance < 35
	elseif kind == "blink" or kind == "rewind" then
		return me.hp < me.stats.health * 0.5
	elseif kind == "self" then
		for _, effect in ability.selfEffects do
			if effect[1] == "regen" then
				return me.hp < me.stats.health * 0.7
			end
		end
		return distance < 45
	end
	return distance <= ability.range * 0.9
end

-- Returns a flat move direction. Casting happens through the engine directly.
function BotBrain:think(engine, me, foe): Vector3
	local to = foe.pos - me.pos
	local flat = Vector3.new(to.X, 0, to.Z)
	local distance = flat.Magnitude
	local forward = if distance > 0.1 then flat.Unit else Vector3.new(0, 0, 1)
	local side = Vector3.new(-forward.Z, 0, forward.X)

	if engine.time > self.strafeUntil then
		self.strafe = if self.rng:NextNumber() < 0.5 then -1 else 1
		self.strafeUntil = engine.time + self.rng:NextNumber(0.7, 2)
	end

	if engine.time >= self.thinkAt then
		self.thinkAt = engine.time + self.rng:NextNumber(0.2, 0.55) + (1 - self.skill) * 0.35
		local miss = 1.5 + (1 - self.skill) * 5
		if engine:has(me, "blind") or engine:has(foe, "cloak") then
			miss += 9
		end
		local lead = foe.velocity and foe.velocity * math.clamp(distance / 140, 0, 0.6) * self.skill or Vector3.zero
		local aim = foe.pos + lead + Vector3.new(self.rng:NextNumber(-miss, miss), 0.5, self.rng:NextNumber(-miss, miss))
		local used = false
		for slot = 1, Config.LoadoutSize do
			local ability = engine:abilityIn(me, slot)
			if not used and ability and self.rng:NextNumber() < 0.35 + self.skill * 0.4 and self:wants(engine, me, foe, ability, distance) then
				used = engine:cast(me, slot, aim)
			end
		end
		if not used and distance <= me.weapon.range * 0.95 then
			engine:cast(me, 0, aim)
		end
	end

	local ideal = math.clamp(me.weapon.range * 0.6, 6, 45)
	local approach = if distance > ideal + 3 then 1 elseif distance < ideal - 3 then -0.7 else 0
	local move = forward * approach + side * self.strafe * (if approach == 1 then 0.45 else 0.9)
	return if move.Magnitude > 0.05 then move.Unit else Vector3.zero
end

return BotBrain
