-- Robot part catalog. Appearance for each id lives in PartVisuals.
-- `level` is the player level needed to buy. `drop = true` parts cannot be bought.
local list = {
	-- HEADS: sensors, energy and cooldown handling
	{ id = "ScoutDome", slot = "Head", name = "Scout Dome", price = 0, level = 1, rarity = "Common", stats = {}, desc = "Factory sensor dome. Reliable and light." },
	{ id = "VisorBlock", slot = "Head", name = "Visor Block", price = 220, level = 1, rarity = "Common", stats = { health = 25, armor = 4 }, desc = "A thick visor that shrugs off glancing shots." },
	{ id = "TwinOptic", slot = "Head", name = "Twin Optic", price = 480, level = 3, rarity = "Uncommon", stats = { attack = 0.06, health = -10 }, desc = "Paired lenses find weak seams in enemy plating." },
	{ id = "AntennaCrown", slot = "Head", name = "Antenna Crown", price = 900, level = 5, rarity = "Rare", stats = { regen = 2, energy = 10, armor = -4 }, desc = "Harvests stray charge from the arena." },
	{ id = "OracleLens", slot = "Head", name = "Oracle Lens", price = 1700, level = 9, rarity = "Epic", stats = { special = 0.09, energy = 10, health = -20 }, desc = "One great eye tuned to compound reactions." },
	{ id = "WardenHelm", slot = "Head", name = "Warden Helm", price = 2600, level = 13, rarity = "Legendary", stats = { health = 45, resist = 0.07, speed = -0.5 }, desc = "A crested command helm for front-line machines." },

	-- CHASSIS: the biggest health choice
	{ id = "CrateFrame", slot = "Chassis", name = "Crate Frame", price = 0, level = 1, rarity = "Common", stats = {}, desc = "A bolted box. Every legend starts here." },
	{ id = "BarrelCore", slot = "Chassis", name = "Barrel Core", price = 300, level = 1, rarity = "Common", stats = { health = 60, speed = -0.7 }, desc = "Round, heavy and hard to dent." },
	{ id = "SprintRib", slot = "Chassis", name = "Sprint Rib", price = 620, level = 3, rarity = "Uncommon", stats = { speed = 1.6, health = -35 }, desc = "An open rib cage that trades cover for pace." },
	{ id = "BulwarkHull", slot = "Chassis", name = "Bulwark Hull", price = 1200, level = 6, rarity = "Rare", stats = { health = 95, armor = 10, speed = -1.6 }, desc = "A walking bunker." },
	{ id = "ReactorShell", slot = "Chassis", name = "Reactor Shell", price = 2100, level = 10, rarity = "Epic", stats = { energy = 30, regen = 2, health = 10, armor = -6 }, desc = "Vented plating around an oversized energy loop." },
	{ id = "TitanKeel", slot = "Chassis", name = "Titan Keel", price = 3600, level = 15, rarity = "Legendary", stats = { health = 110, attack = 0.05, resist = 0.05, speed = -1.4 }, desc = "The spine of a siege machine." },

	-- ARMS: attack handling
	{ id = "PistonArms", slot = "Arms", name = "Piston Arms", price = 0, level = 1, rarity = "Common", stats = {}, desc = "Simple hydraulic pistons." },
	{ id = "GripClamps", slot = "Arms", name = "Grip Clamps", price = 240, level = 1, rarity = "Common", stats = { weapon = 0.05, armor = 2 }, desc = "Wide clamps steady any weapon." },
	{ id = "FluxCables", slot = "Arms", name = "Flux Cables", price = 560, level = 4, rarity = "Uncommon", stats = { weapon = 0.1, health = -25 }, desc = "Whip-fast cable limbs with thin casing." },
	{ id = "RamFists", slot = "Arms", name = "Ram Fists", price = 1050, level = 6, rarity = "Rare", stats = { attack = 0.09, speed = -0.6 }, desc = "Oversized fists with serious follow-through." },
	{ id = "ConduitArms", slot = "Arms", name = "Conduit Arms", price = 1850, level = 10, rarity = "Epic", stats = { special = 0.08, regen = 1, armor = -3 }, desc = "Open conduits feed compounds straight to the palm." },
	{ id = "ColossusArms", slot = "Arms", name = "Colossus Arms", price = 3000, level = 14, rarity = "Legendary", stats = { attack = 0.09, health = 40, speed = -0.8 }, desc = "Crane-grade limbs from a retired forge titan." },

	-- LEGS: movement style
	{ id = "StompLegs", slot = "Legs", name = "Stomp Legs", price = 0, level = 1, rarity = "Common", stats = {}, desc = "Flat-footed and dependable." },
	{ id = "SpringStilts", slot = "Legs", name = "Spring Stilts", price = 260, level = 1, rarity = "Common", stats = { speed = 1.4, armor = -4 }, desc = "Coiled stilts that cover ground quickly." },
	{ id = "TreadBase", slot = "Legs", name = "Tread Base", price = 600, level = 4, rarity = "Uncommon", stats = { health = 45, armor = 6, speed = -0.8 }, desc = "Twin treads with a low, stable stance." },
	{ id = "RaptorLegs", slot = "Legs", name = "Raptor Legs", price = 1100, level = 7, rarity = "Rare", stats = { speed = 2.4, health = -30 }, desc = "Reverse-jointed sprinters." },
	{ id = "HoverSkids", slot = "Legs", name = "Hover Skids", price = 1900, level = 11, rarity = "Epic", stats = { speed = 1.8, resist = 0.05, energy = -8 }, desc = "Glides over the floor on a cushion of light." },
	{ id = "PillarLegs", slot = "Legs", name = "Pillar Legs", price = 2900, level = 14, rarity = "Legendary", stats = { health = 70, armor = 10, resist = 0.04, speed = -1 }, desc = "Temple-thick supports that never buckle." },

	-- ARMOR
	{ id = "BarePlate", slot = "Armor", name = "Bare Plate", price = 0, level = 1, rarity = "Common", stats = { armor = 6 }, desc = "One plate, four bolts." },
	{ id = "ScrapMail", slot = "Armor", name = "Scrap Mail", price = 280, level = 1, rarity = "Common", stats = { armor = 14, speed = -0.3 }, desc = "Layered offcuts from the yard." },
	{ id = "SlopeGuard", slot = "Armor", name = "Slope Guard", price = 640, level = 4, rarity = "Uncommon", stats = { armor = 18, resist = 0.02, speed = -0.5 }, desc = "Angled faces turn heavy hits aside." },
	{ id = "MeshWeave", slot = "Armor", name = "Mesh Weave", price = 1000, level = 6, rarity = "Rare", stats = { armor = 10, resist = 0.1 }, desc = "Insulating mesh that dampens compounds." },
	{ id = "SpikeRig", slot = "Armor", name = "Spike Rig", price = 1750, level = 10, rarity = "Epic", stats = { armor = 14, attack = 0.07 }, desc = "The best defence has points." },
	{ id = "AegisSuit", slot = "Armor", name = "Aegis Suit", price = 3200, level = 15, rarity = "Legendary", stats = { armor = 28, resist = 0.06, speed = -1 }, desc = "Full ceremonial battle plate." },

	-- WEAPONS: physical tools. Elements never appear here; compounds do that job.
	{ id = "WrenchClub", slot = "Weapon", name = "Wrench Club", price = 0, level = 1, rarity = "Common", stats = {}, desc = "Close range. Quick, honest swings.",
		weapon = { kind = "cone", damage = 30, cooldown = 0.62, range = 12, angle = 110 } },
	{ id = "BoltCaster", slot = "Weapon", name = "Bolt Caster", price = 260, level = 1, rarity = "Common", stats = {}, desc = "Long range. Steady single bolts.",
		weapon = { kind = "projectile", damage = 19, cooldown = 0.5, range = 130, speed = 150, radius = 0.8 } },
	{ id = "ScatterGun", slot = "Weapon", name = "Scatter Gun", price = 650, level = 4, rarity = "Uncommon", stats = {}, desc = "Short range. Five pellets per blast.",
		weapon = { kind = "projectile", damage = 11.5, cooldown = 1, range = 48, speed = 140, radius = 0.7, count = 5, spread = 16 } },
	{ id = "BuzzCutter", slot = "Weapon", name = "Buzz Cutter", price = 1150, level = 7, rarity = "Rare", stats = {}, desc = "Close range. Rapid cuts that chew armor.",
		weapon = { kind = "cone", damage = 15, cooldown = 0.32, range = 11, angle = 80, effects = { { "corrode", 5, 2 } } } },
	{ id = "RailDriver", slot = "Weapon", name = "Rail Driver", price = 2000, level = 11, rarity = "Epic", stats = { speed = -0.5 }, desc = "Extreme range. Slow, precise rail slugs.",
		weapon = { kind = "beam", damage = 60, cooldown = 1.7, range = 170, width = 1.2 } },
	{ id = "QuakeMaul", slot = "Weapon", name = "Quake Maul", price = 3300, level = 15, rarity = "Legendary", stats = { speed = -0.6 }, desc = "Close range. Every blow shoves the enemy back.",
		weapon = { kind = "cone", damage = 58, cooldown = 1.15, range = 14, angle = 130, effects = { { "knock", 34 } } } },

	-- POWER CORES
	{ id = "CoalCell", slot = "Core", name = "Coal Cell", price = 0, level = 1, rarity = "Common", stats = {}, desc = "Smoky, simple, and yours." },
	{ id = "DynamoCell", slot = "Core", name = "Dynamo Cell", price = 300, level = 2, rarity = "Common", stats = { regen = 1.5 }, desc = "Spins up spare charge while you move." },
	{ id = "BatteryStack", slot = "Core", name = "Battery Stack", price = 680, level = 4, rarity = "Uncommon", stats = { energy = 35, speed = -0.3 }, desc = "Deep reserves for long combos." },
	{ id = "PulseHeart", slot = "Core", name = "Pulse Heart", price = 1250, level = 8, rarity = "Rare", stats = { regen = 2.5, weapon = 0.04 }, desc = "Beats faster as the fight heats up." },
	{ id = "PrismReactor", slot = "Core", name = "Prism Reactor", price = 2300, level = 12, rarity = "Epic", stats = { special = 0.1, regen = 1.5, health = -20 }, desc = "Refracts energy into stronger compounds." },
	{ id = "ForgeStar", slot = "Core", name = "Forge Star", price = 4000, level = 16, rarity = "Legendary", stats = { energy = 25, regen = 2, attack = 0.04, special = 0.04 }, desc = "A bottled ember from the First Forge." },

	-- COSMETICS: never affect combat
	{ id = "NoCosmetic", slot = "Cosmetic", name = "Clean Build", price = 0, level = 1, rarity = "Common", stats = {}, desc = "No attachment." },
	{ id = "ExhaustPipes", slot = "Cosmetic", name = "Exhaust Pipes", price = 350, level = 1, rarity = "Common", stats = {}, desc = "Twin back pipes. Loud in spirit." },
	{ id = "SignalFlag", slot = "Cosmetic", name = "Signal Flag", price = 500, level = 2, rarity = "Uncommon", stats = {}, desc = "Fly your glow colour." },
	{ id = "GearHalo", slot = "Cosmetic", name = "Gear Halo", price = 1500, level = 8, rarity = "Rare", stats = {}, desc = "A slow ring of machined teeth." },
	{ id = "ScrapWings", slot = "Cosmetic", name = "Scrap Wings", price = 3500, level = 12, rarity = "Epic", stats = {}, desc = "They do not fly. They do impress." },
	{ id = "BullHorns", slot = "Cosmetic", name = "Bull Horns", price = 0, level = 1, rarity = "Rare", drop = true, stats = {}, desc = "Rare drop from arena wins." },
	{ id = "NeonMohawk", slot = "Cosmetic", name = "Neon Mohawk", price = 0, level = 1, rarity = "Epic", drop = true, stats = {}, desc = "Rare drop from arena wins." },
	{ id = "ChampionCape", slot = "Cosmetic", name = "Champion Cape", price = 0, level = 1, rarity = "Legendary", drop = true, stats = {}, desc = "Rare drop from arena wins." },
	{ id = "AlchemistRing", slot = "Cosmetic", name = "Alchemist Ring", price = 0, level = 1, rarity = "Legendary", award = true, stats = {}, desc = "Awarded for forging 40 compounds." },
}

local byId, bySlot, starters, drops = {}, {}, {}, {}
for index, part in list do
	part.order = index
	byId[part.id] = part
	bySlot[part.slot] = bySlot[part.slot] or {}
	table.insert(bySlot[part.slot], part)
	if part.drop then
		table.insert(drops, part.id)
	elseif part.price == 0 and not part.award then
		starters[part.slot] = part.id
	end
end

return { list = list, byId = byId, bySlot = bySlot, starters = starters, drops = drops }
