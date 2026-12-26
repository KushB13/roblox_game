-- Every tuning number that is not tied to one part, element or compound.
return {
	Version = "v3.0", -- shown in the menu, on the loading screen and in the README
	DataVersion = 1,
	StartingScrap = 250,
	MaxScrap = 10_000_000,

	Slots = { "Head", "Chassis", "Arms", "Legs", "Armor", "Weapon", "Core", "Cosmetic" },
	DamageSlots = { "Head", "Chassis", "Arms", "Legs", "Armor", "Weapon" },
	BlueprintCount = 4,
	LoadoutSize = 3,

	PartMaxLevel = 5,
	PartLevelBonus = 0.06, -- each level improves a part's positive stats by 6%

	BaseStats = {
		health = 420,
		armor = 0,
		speed = 17,
		attack = 1,
		energy = 100,
		regen = 9,
		weapon = 1,
		resist = 0,
		special = 1,
	},

	-- Hub robots tower over their owners. Battles use scale 1 inside miniature arenas,
	-- so combat numbers stay simple and the robots still look huge.
	HubRobotScale = 2.4,
	HubDriveSpeed = 1.9, -- walking pace of a hub robot, as a multiple of its battle speed

	Match = {
		Countdown = 4,
		Duration = 120,
		ResultsTime = 7,
		BotRewardScale = 0.4,
		RatingWindow = 120, -- starting power gap allowed in matchmaking
		RatingWindowGrowth = 25, -- per second spent waiting
		ArenaSpacing = 900,
		ArenaHeight = 600,
	},

	Rewards = {
		Win = 130,
		Draw = 85,
		Loss = 60,
		PerHit = 1,
		MaxHitBonus = 30,
		WinXP = 100,
		LossXP = 50,
		DropChance = 0.05, -- rare cosmetic on a PvP win
	},

	-- Element progress comes from hits, never kills. These limits stop farming.
	Hits = {
		MinInterval = 0.35, -- rapid hits inside this window count once
		MaxPerMatch = 45,
		IdleSeconds = 12, -- no progress against a robot that has stopped fighting
		BotHitsPerDay = 80,
		FoeMultipliers = { 1, 1, 1, 0.5, 0.25 }, -- repeat matches against one player per day, then 0
		MinMatchSeconds = 15,
	},

	Repair = {
		CostFactor = 0.12, -- share of part price for a 0% -> 100% repair
		MinCostPerPart = 12,
		WearPerHealth = 45, -- condition lost across the robot when a full health bar is lost
		MaxPenalty = 0.15, -- stat loss of a part at 0% condition
		PatchBelow = 40, -- free patch is offered under this condition
		PatchTo = 55,
	},

	DailyRewards = { 100, 125, 150, 200, 250, 300, 500 },
	ChallengesPerDay = 3,

	Paints = {
		{ name = "Forge Orange", color = { 226, 104, 38 } },
		{ name = "Gunmetal", color = { 74, 82, 94 } },
		{ name = "Bone White", color = { 224, 220, 206 } },
		{ name = "Cobalt", color = { 42, 92, 190 } },
		{ name = "Signal Red", color = { 188, 40, 44 } },
		{ name = "Moss", color = { 88, 122, 62 } },
		{ name = "Violet", color = { 112, 66, 176 } },
		{ name = "Hazard", color = { 236, 186, 34 } },
		{ name = "Midnight", color = { 28, 32, 44 } },
		{ name = "Teal", color = { 30, 146, 146 } },
	},
	Glows = {
		{ name = "Cyan", color = { 70, 225, 255 } },
		{ name = "Amber", color = { 255, 176, 46 } },
		{ name = "Lime", color = { 150, 255, 80 } },
		{ name = "Crimson", color = { 255, 62, 74 } },
		{ name = "Ultraviolet", color = { 184, 96, 255 } },
		{ name = "White", color = { 240, 246, 255 } },
	},
	RarityColors = {
		Common = { 170, 180, 192 },
		Uncommon = { 98, 206, 122 },
		Rare = { 74, 152, 255 },
		Epic = { 186, 98, 255 },
		Legendary = { 255, 178, 48 },
	},
}
