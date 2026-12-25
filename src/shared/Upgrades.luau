-- Robot-wide upgrade tracks. Gains shrink with each level so spreading points
-- out always beats pouring everything into one track.
local tracks = {
	{ id = "Health", name = "Health", stat = "health", perLevel = 14, desc = "More hull before shutdown.", format = "+%d health" },
	{ id = "Armor", name = "Armor", stat = "armor", perLevel = 2.6, desc = "Reduces all damage taken.", format = "+%.1f armor" },
	{ id = "Speed", name = "Movement Speed", stat = "speed", perLevel = 0.32, desc = "Faster walking and strafing.", format = "+%.1f speed" },
	{ id = "Attack", name = "Attack Power", stat = "attack", perLevel = 0.022, desc = "Raises weapon and compound damage.", format = "+%.1f%% damage", percent = true },
	{ id = "Energy", name = "Energy Capacity", stat = "energy", perLevel = 6, second = { stat = "regen", perLevel = 0.25 }, desc = "A deeper tank that refills faster.", format = "+%d energy" },
	{ id = "Weapon", name = "Weapon Performance", stat = "weapon", perLevel = 0.028, desc = "Shorter time between weapon attacks.", format = "+%.1f%% attack rate", percent = true },
	{ id = "Defense", name = "Defensive Systems", stat = "resist", perLevel = 0.016, desc = "Weakens enemy compounds and their effects.", format = "+%.1f%% compound resist", percent = true },
	{ id = "Special", name = "Special Equipment", stat = "special", perLevel = 0.026, desc = "Stronger, faster-recharging compounds.", format = "+%.1f%% compound power", percent = true },
}

local Upgrades = { tracks = tracks, byId = {}, maxLevel = 10 }
for _, track in tracks do
	Upgrades.byId[track.id] = track
end

-- Sum of diminishing steps: 1, 0.94, 0.88 ... of perLevel.
function Upgrades.total(perLevel: number, level: number): number
	local sum = 0
	for step = 1, level do
		sum += perLevel * (1 - 0.06 * (step - 1))
	end
	return sum
end

function Upgrades.cost(currentLevel: number): number
	return math.floor((70 * 1.42 ^ currentLevel) / 5 + 0.5) * 5
end

function Upgrades.partCost(price: number, currentLevel: number): number
	return math.floor((60 + price * 0.18) * (1 + currentLevel * 0.6) / 5 + 0.5) * 5
end

return Upgrades
