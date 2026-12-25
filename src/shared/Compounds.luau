--[[
	Every craftable compound: recipe plus combat behaviour.

	kind        what the ability does (see CombatEngine for the implementation)
	effects     applied to the enemy on hit:  { name, amount, seconds }
	selfEffects applied to the caster on use: { name, amount, seconds }

	To add a compound, add a row. The tests check recipe rules, name length,
	and that no two compounds share the same behaviour signature.
]]
local list = {
	-- COMMON
	{ name = "Emberlash", recipe = { "Fire", "Air" }, rarity = "Common", role = "Attack", energy = 22, cooldown = 5,
		kind = "cone", range = 24, angle = 60, damage = 44, effects = { { "burn", 7, 3 } }, desc = "A whip of cinders that keeps burning." },
	{ name = "Mudlock", recipe = { "Water", "Earth" }, rarity = "Common", role = "Trap", energy = 20, cooldown = 8,
		kind = "trap", range = 30, radius = 9, damage = 34, life = 14, effects = { { "slow", 0.5, 3 } }, desc = "A hidden bog that grabs at heavy feet." },
	{ name = "Slag Shot", recipe = { "Fire", "Metal" }, rarity = "Common", role = "Attack", energy = 20, cooldown = 4.5,
		kind = "projectile", range = 110, speed = 95, radius = 1.6, damage = 52, effects = { { "corrode", 14, 5 } }, desc = "Molten scrap that softens armor." },
	{ name = "Volt Spike", recipe = { "Lightning", "Metal" }, rarity = "Common", role = "Attack", energy = 26, cooldown = 7,
		kind = "beam", range = 80, width = 1.4, damage = 48, effects = { { "jam", 1, 1.2 } }, desc = "An instant spike that jams enemy compounds." },
	{ name = "Mistrunner", recipe = { "Air", "Water" }, rarity = "Common", role = "Movement", energy = 16, cooldown = 9,
		kind = "self", selfEffects = { { "haste", 1.4, 3.5 }, { "cleanse", 1, 0 } }, desc = "Washes off debuffs and lightens every step." },
	{ name = "Bulkhead", recipe = { "Earth", "Metal" }, rarity = "Common", role = "Defense", energy = 26, cooldown = 11,
		kind = "self", selfEffects = { { "shield", 85, 5 } }, desc = "A slab of plating that soaks damage first." },
	{ name = "Rimeburst", recipe = { "Water", "Ice" }, rarity = "Common", role = "Control", energy = 26, cooldown = 9,
		kind = "nova", radius = 17, damage = 40, effects = { { "root", 1, 1.1 } }, desc = "Flash-freezes the floor around you." },
	{ name = "Gritsaw", recipe = { "Sand", "Metal" }, rarity = "Common", role = "Attack", energy = 26, cooldown = 9,
		kind = "aura", radius = 12, damage = 14, tick = 0.5, life = 4, desc = "A ring of grinding grit orbits your robot." },
	{ name = "Sapweave", recipe = { "Nature", "Water" }, rarity = "Common", role = "Defense", energy = 28, cooldown = 13,
		kind = "self", selfEffects = { { "regen", 15, 5 } }, desc = "Living threads stitch your frame together." },
	{ name = "Vent Jump", recipe = { "Steam", "Air" }, rarity = "Common", role = "Movement", energy = 18, cooldown = 7,
		kind = "dash", speed = 70, lift = 55, damage = 0, desc = "A pressurised leap in the direction you aim." },
	{ name = "Shockchord", recipe = { "Sound", "Air" }, rarity = "Common", role = "Control", energy = 20, cooldown = 7,
		kind = "cone", range = 28, angle = 80, damage = 36, effects = { { "knock", 60 } }, desc = "One loud note. Everyone steps back." },
	{ name = "Flarelance", recipe = { "Light", "Fire" }, rarity = "Common", role = "Attack", energy = 24, cooldown = 6.5,
		kind = "beam", range = 95, width = 1.4, damage = 46, effects = { { "mark", 0.15, 4 } }, desc = "Brands the target so later hits bite deeper." },
	{ name = "Dune Veil", recipe = { "Sand", "Air" }, rarity = "Common", role = "Control", energy = 24, cooldown = 11,
		kind = "zone", range = 60, radius = 14, damage = 9, tick = 0.5, life = 4.5, effects = { { "blind", 1, 0.8 } }, desc = "A swirling veil that swallows sight." },
	{ name = "Bell Ward", recipe = { "Sound", "Metal" }, rarity = "Common", role = "Defense", energy = 22, cooldown = 11,
		kind = "self", selfEffects = { { "reflect", 0.4, 3.5 } }, desc = "A ringing shell that returns part of each blow." },
	{ name = "Arc Puddle", recipe = { "Lightning", "Water" }, rarity = "Common", role = "Control", energy = 22, cooldown = 9,
		kind = "zone", range = 55, radius = 11, damage = 12, tick = 0.5, life = 4, effects = { { "drain", 4 } }, desc = "Charged ground that drinks enemy energy." },

	-- UNCOMMON
	{ name = "Duskflash", recipe = { "Shadow", "Light" }, rarity = "Uncommon", role = "Movement", energy = 26, cooldown = 9,
		kind = "blink", range = 32, radius = 13, damage = 34, effects = { { "blind", 1, 1.6 } }, desc = "Blink away and leave a blinding flash behind." },
	{ name = "Magma Maw", recipe = { "Lava", "Earth" }, rarity = "Uncommon", role = "Area", energy = 30, cooldown = 10,
		kind = "strike", range = 70, radius = 10, delay = 0.9, damage = 62, effects = { { "burn", 9, 3 } }, desc = "The floor opens and bites." },
	{ name = "Rotvine", recipe = { "Poison", "Nature" }, rarity = "Uncommon", role = "Attack", energy = 24, cooldown = 7,
		kind = "projectile", range = 100, speed = 60, radius = 1.6, homing = 1.6, damage = 34, effects = { { "burn", 9, 4 } }, desc = "A creeping seed that seeks warm circuits." },
	{ name = "Prism Fan", recipe = { "Crystal", "Light" }, rarity = "Uncommon", role = "Attack", energy = 24, cooldown = 5.5,
		kind = "projectile", range = 70, speed = 120, radius = 1.1, count = 5, spread = 26, damage = 21, desc = "Five splinters of split light." },
	{ name = "Polar Hook", recipe = { "Magnetism", "Metal" }, rarity = "Uncommon", role = "Control", energy = 24, cooldown = 9,
		kind = "projectile", range = 85, speed = 125, radius = 1.8, damage = 42, effects = { { "pull", 75 } }, desc = "Snaps onto a chassis and reels it in." },
	{ name = "Ghostcoat", recipe = { "Smoke", "Shadow" }, rarity = "Uncommon", role = "Movement", energy = 24, cooldown = 13,
		kind = "self", selfEffects = { { "cloak", 1, 3.5 }, { "haste", 1.2, 3.5 } }, desc = "Fade out. Homing shots lose you; attacking ends it." },
	{ name = "Thornkeep", recipe = { "Nature", "Water", "Earth" }, rarity = "Uncommon", role = "Trap", energy = 28, cooldown = 10,
		kind = "trap", range = 40, radius = 9, damage = 46, life = 16, effects = { { "root", 1, 1.4 }, { "burn", 6, 3 } }, desc = "Roots wait underground for a footstep." },
	{ name = "Acid Fog", recipe = { "Poison", "Steam" }, rarity = "Uncommon", role = "Area", energy = 26, cooldown = 10,
		kind = "zone", range = 60, radius = 13, damage = 12, tick = 0.5, life = 5, effects = { { "corrode", 18, 2 } }, desc = "A lazy cloud that eats plating." },
	{ name = "Hailshard", recipe = { "Ice", "Crystal" }, rarity = "Uncommon", role = "Attack", energy = 26, cooldown = 6.5,
		kind = "projectile", range = 90, speed = 85, radius = 1.6, splash = 9, damage = 52, effects = { { "slow", 0.65, 2 } }, desc = "Bursts into chilling fragments." },
	{ name = "Cinder Mine", recipe = { "Smoke", "Sand", "Fire" }, rarity = "Uncommon", role = "Trap", energy = 26, cooldown = 9,
		kind = "trap", range = 35, radius = 9, damage = 74, life = 16, effects = { { "knock", 65 } }, desc = "Buried heat with a short temper." },
	{ name = "Ion Leash", recipe = { "Magnetism", "Lightning" }, rarity = "Uncommon", role = "Control", energy = 24, cooldown = 9,
		kind = "beam", range = 60, width = 1.6, damage = 34, effects = { { "drain", 26 } }, selfEffects = { { "charge", 14, 0 } }, desc = "Siphons charge from their core to yours." },
	{ name = "Gloomfang", recipe = { "Shadow", "Poison" }, rarity = "Uncommon", role = "Attack", energy = 26, cooldown = 7.5,
		kind = "projectile", range = 80, speed = 105, radius = 1.6, damage = 50, leech = 0.5, desc = "Bites, then brings half the damage home." },

	{ name = "Basalt Hide", recipe = { "Lava", "Water" }, rarity = "Uncommon", role = "Defense", energy = 26, cooldown = 13,
		kind = "self", selfEffects = { { "guard", 0.35, 4 } }, desc = "Quenched stone skin that shrugs off heavy hits." },

	-- RARE
	{ name = "Tempest Core", recipe = { "Lightning", "Storm", "Energy" }, rarity = "Rare", role = "Area", energy = 36, cooldown = 12,
		kind = "strike", range = 80, radius = 8, delay = 0.6, count = 4, interval = 0.4, damage = 34, desc = "Four bolts hunt across the target area." },
	{ name = "Mirror Plate", recipe = { "Glass", "Light" }, rarity = "Rare", role = "Defense", energy = 30, cooldown = 13,
		kind = "self", selfEffects = { { "shield", 60, 4 }, { "reflect", 0.3, 4 } }, desc = "A polished shield that answers back." },
	{ name = "Petal Halo", recipe = { "Bloom", "Nature", "Light" }, rarity = "Rare", role = "Area", energy = 32, cooldown = 12,
		kind = "aura", radius = 14, damage = 10, tick = 0.5, life = 5, leech = 0.35, desc = "Circling petals cut them and mend you." },
	{ name = "Tidecall", recipe = { "Moon", "Water" }, rarity = "Rare", role = "Control", energy = 28, cooldown = 11,
		kind = "zone", range = 65, radius = 16, damage = 10, tick = 0.5, life = 4, effects = { { "slow", 0.7, 0.8 }, { "pull", 22 } }, desc = "A moonlit current drags toward its centre." },
	{ name = "Comet Fall", recipe = { "Star", "Fire" }, rarity = "Rare", role = "Area", energy = 38, cooldown = 13,
		kind = "strike", range = 100, radius = 13, delay = 1.4, damage = 112, effects = { { "knock", 45 } }, desc = "Slow to arrive. Very hard to ignore." },
	{ name = "Eclipse Fang", recipe = { "Moon", "Shadow", "Ice" }, rarity = "Rare", role = "Movement", energy = 28, cooldown = 9,
		kind = "dash", speed = 105, lift = 8, damage = 56, effects = { { "blind", 1, 1.4 } }, desc = "Lunge through the dark, leaving it behind." },
	{ name = "Razorgale", recipe = { "Glass", "Sand", "Storm" }, rarity = "Rare", role = "Attack", energy = 32, cooldown = 10,
		kind = "projectile", range = 90, speed = 42, radius = 5, damage = 60, effects = { { "lift", 48 } }, desc = "A glittering twister that throws robots upward." },
	{ name = "Thunder Drum", recipe = { "Storm", "Sound" }, rarity = "Rare", role = "Area", energy = 34, cooldown = 11,
		kind = "nova", radius = 20, count = 3, interval = 0.6, damage = 32, effects = { { "slow", 0.75, 1 } }, desc = "Three rolling beats, each one shaking the floor." },
	{ name = "Astral Lance", recipe = { "Crystal", "Light", "Star", "Energy" }, rarity = "Rare", role = "Attack", energy = 42, cooldown = 13,
		kind = "beam", range = 140, width = 2.6, delay = 0.7, damage = 118, desc = "Charge up, then draw a line through the sky." },
	{ name = "Spore Drift", recipe = { "Bloom", "Poison", "Air" }, rarity = "Rare", role = "Attack", energy = 28, cooldown = 9,
		kind = "projectile", range = 90, speed = 38, radius = 1.8, count = 4, spread = 60, homing = 1.4, damage = 21, effects = { { "slow", 0.75, 1.5 } }, desc = "Four drifting spores that will find you." },
	{ name = "Overclock", recipe = { "Energy", "Metal", "Magnetism" }, rarity = "Rare", role = "Boost", energy = 26, cooldown = 14,
		kind = "self", selfEffects = { { "amp", 0.25, 5 }, { "haste", 1.15, 5 } }, desc = "Remove the limiter. Enjoy it briefly." },

	-- EPIC
	{ name = "Weightfall", recipe = { "Gravity", "Earth" }, rarity = "Epic", role = "Control", energy = 34, cooldown = 12,
		kind = "strike", range = 75, radius = 11, delay = 1, damage = 72, effects = { { "root", 1, 1.4 } }, desc = "The air above them becomes a mountain." },
	{ name = "Sunneedle", recipe = { "Plasma", "Fire", "Energy" }, rarity = "Epic", role = "Attack", energy = 32, cooldown = 8,
		kind = "projectile", range = 160, speed = 230, radius = 1, damage = 64, effects = { { "burn", 8, 3 }, { "mark", 0.12, 3 } }, desc = "A hair-thin dart from the heart of a star." },
	{ name = "Afterimage", recipe = { "Illusion", "Light", "Smoke" }, rarity = "Epic", role = "Movement", energy = 30, cooldown = 12,
		kind = "blink", range = 40, radius = 0, damage = 0, selfEffects = { { "cloak", 1, 2.5 } }, desc = "Be somewhere else, and be hard to see there." },
	{ name = "Ramjet", recipe = { "Kinetic", "Metal", "Air" }, rarity = "Epic", role = "Movement", energy = 32, cooldown = 11,
		kind = "dash", speed = 120, lift = 6, damage = 70, effects = { { "knock", 70 }, { "stagger", 1, 0.6 } }, desc = "Your robot is the projectile." },
	{ name = "Decay Field", recipe = { "Radiation", "Metal", "Poison" }, rarity = "Epic", role = "Area", energy = 34, cooldown = 13,
		kind = "aura", radius = 16, damage = 13, tick = 0.5, life = 5, effects = { { "corrode", 24, 2 } }, desc = "Everything near you gets old quickly." },
	{ name = "Lull Wave", recipe = { "Dream", "Sound", "Moon" }, rarity = "Epic", role = "Control", energy = 30, cooldown = 12,
		kind = "cone", range = 34, angle = 70, damage = 46, effects = { { "jam", 1, 2 }, { "slow", 0.6, 2 } }, desc = "A lullaby for machines." },
	{ name = "Impact Shell", recipe = { "Kinetic", "Crystal" }, rarity = "Epic", role = "Defense", energy = 30, cooldown = 14,
		kind = "self", selfEffects = { { "guard", 0.45, 3.5 }, { "amp", 0.15, 3.5 } }, desc = "Stores the force of every hit it softens." },
	{ name = "Halflife Ray", recipe = { "Radiation", "Star", "Glass" }, rarity = "Epic", role = "Attack", energy = 32, cooldown = 9,
		kind = "beam", range = 100, width = 1.8, damage = 44, effects = { { "burn", 12, 4 }, { "corrode", 16, 4 } }, desc = "The damage is only half of the story." },

	-- LEGENDARY
	{ name = "Orbit Crush", recipe = { "Gravity", "Space" }, rarity = "Legendary", role = "Control", energy = 42, cooldown = 15,
		kind = "zone", range = 75, radius = 18, damage = 18, tick = 0.5, life = 4, effects = { { "pull", 34 } }, desc = "A small, hungry world opens in the arena." },
	{ name = "Rewind Loop", recipe = { "Time", "Energy", "Light" }, rarity = "Legendary", role = "Defense", energy = 40, cooldown = 20,
		kind = "rewind", seconds = 3, maxHeal = 130, desc = "Return to where, and how, you were 3 seconds ago." },
	{ name = "Null Maw", recipe = { "Void", "Shadow", "Chaos" }, rarity = "Legendary", role = "Area", energy = 40, cooldown = 16,
		kind = "zone", range = 65, radius = 14, damage = 14, tick = 0.5, life = 4.5, blocks = true, effects = { { "drain", 5 } }, desc = "Eats shots, charge, and confidence." },
	{ name = "Rift Swap", recipe = { "Dimension", "Space" }, rarity = "Legendary", role = "Movement", energy = 32, cooldown = 14,
		kind = "swap", range = 90, damage = 40, effects = { { "stagger", 1, 0.5 } }, desc = "Trade places with your opponent." },
	{ name = "Soulmend", recipe = { "Spirit", "Nature", "Light", "Dream" }, rarity = "Legendary", role = "Defense", energy = 42, cooldown = 18,
		kind = "self", selfEffects = { { "regen", 15, 5 }, { "guard", 0.15, 5 }, { "cleanse", 1, 0 } }, desc = "The spark inside remembers being whole." },
	{ name = "Wild Surge", recipe = { "Chaos", "Plasma", "Lightning" }, rarity = "Legendary", role = "Attack", energy = 38, cooldown = 11,
		kind = "projectile", range = 100, speed = 75, radius = 1.6, count = 3, spread = 70, homing = 2.2, splash = 7, damage = 38, desc = "Three bolts that agree on nothing but the target." },
	{ name = "Stillfield", recipe = { "Time", "Ice", "Moon" }, rarity = "Legendary", role = "Control", energy = 36, cooldown = 15,
		kind = "zone", range = 65, radius = 15, damage = 8, tick = 0.5, life = 5, blocks = true, effects = { { "slow", 0.45, 0.8 } }, desc = "Seconds thicken. Shots hang and fade." },
	{ name = "Phase Step", recipe = { "Dimension", "Illusion", "Star" }, rarity = "Legendary", role = "Defense", energy = 34, cooldown = 16,
		kind = "self", selfEffects = { { "guard", 0.9, 1.3 }, { "haste", 1.5, 1.6 } }, desc = "Slip almost entirely out of the fight for a moment." },
	{ name = "Final Fold", recipe = { "Void", "Gravity", "Dimension", "Kinetic" }, rarity = "Legendary", role = "Attack", energy = 48, cooldown = 16,
		kind = "beam", range = 110, width = 3, delay = 0.9, damage = 125, effects = { { "pull", 85 }, { "stagger", 1, 0.7 } }, desc = "Creases the arena and pulls the edges together." },
	{ name = "Wraith Choir", recipe = { "Spirit", "Smoke", "Sound" }, rarity = "Legendary", role = "Attack", energy = 36, cooldown = 12,
		kind = "projectile", range = 100, speed = 55, radius = 1.6, count = 3, spread = 40, homing = 1.8, damage = 30, leech = 0.35, desc = "Three voices that return with something of theirs." },
}

local RARITY_COST = { Common = 40, Uncommon = 110, Rare = 240, Epic = 420, Legendary = 700 }

local byId, byKey = {}, {}

local function keyOf(elements)
	local sorted = table.clone(elements)
	table.sort(sorted)
	return table.concat(sorted, "+")
end

for index, compound in list do
	compound.id = string.gsub(compound.name, " ", "")
	compound.order = index
	compound.cost = RARITY_COST[compound.rarity]
	byId[compound.id] = compound
	byKey[keyOf(compound.recipe)] = compound
end

return { list = list, byId = byId, byKey = byKey, keyOf = keyOf }
