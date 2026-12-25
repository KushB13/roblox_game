-- Turns a robot build into final combat statistics. Pure, so the server uses it
-- for combat and the client uses the same code for previews.
local Config = require(script.Parent.Config)
local Parts = require(script.Parent.Parts)
local Upgrades = require(script.Parent.Upgrades)

local Stats = {}

function Stats.conditionPenalty(condition: number): number
	return Config.Repair.MaxPenalty * (1 - math.clamp(condition, 0, 100) / 100)
end

-- ownedParts: { [partId] = { level, condition } }
function Stats.compute(equipped, ownedParts, upgradeLevels)
	local stats = table.clone(Config.BaseStats)
	local worn = 0
	for _, slot in Config.Slots do
		local part = Parts.byId[equipped[slot] or Parts.starters[slot]]
		local owned = ownedParts[part.id] or { level = 0, condition = 100 }
		local boost = 1 + owned.level * Config.PartLevelBonus
		for stat, value in part.stats do
			-- Levels improve strengths; they never make a drawback worse.
			stats[stat] += if value > 0 then value * boost else value
		end
		-- Parts without a headline stat still gain something from levels.
		if slot ~= "Cosmetic" then
			stats.health += owned.level * 4
			if slot == "Weapon" then
				stats.weapon += owned.level * 0.015
			end
			worn += Stats.conditionPenalty(owned.condition)
		end
	end
	for _, track in Upgrades.tracks do
		local level = (upgradeLevels and upgradeLevels[track.id]) or 0
		stats[track.stat] += Upgrades.total(track.perLevel, level)
		if track.second then
			stats[track.second.stat] += Upgrades.total(track.second.perLevel, level)
		end
	end
	-- Wear averages over the seven working slots, so one broken part is never crippling.
	local wear = 1 - worn / 7
	stats.health *= wear
	stats.attack *= wear
	stats.speed *= 1 - (1 - wear) / 2

	stats.health = math.floor(stats.health + 0.5)
	stats.armor = math.max(stats.armor, 0)
	stats.speed = math.clamp(stats.speed, 12, 26)
	stats.resist = math.clamp(stats.resist, 0, 0.4)
	stats.regen = math.max(stats.regen, 4)
	stats.energy = math.max(stats.energy, 60)
	return stats
end

-- One number for matchmaking and the garage.
function Stats.power(stats): number
	local survivability = stats.health * (1 + stats.armor / 130) / (1 - stats.resist * 0.5)
	local offense = stats.attack * (0.55 * stats.weapon + 0.45 * stats.special)
	local utility = (stats.speed / 17) ^ 0.5 * ((stats.regen / 9) * (stats.energy / 100)) ^ 0.15
	return math.floor(survivability * offense * utility / 4.4 + 0.5)
end

return Stats
