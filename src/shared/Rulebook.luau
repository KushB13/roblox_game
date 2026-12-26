--[[
	How everything works, in plain words. Every number is read from the same tables the game runs
	on, so the book cannot drift away from the rules. The Rulebook page shows it in the game;
	tests/feel writes the same text to RULEBOOK.md.
]]
local Arenas = require(script.Parent.Arenas)
local Compounds = require(script.Parent.Compounds)
local Config = require(script.Parent.Config)
local ElementProgress = require(script.Parent.ElementProgress)
local Elements = require(script.Parent.Elements)
local Goals = require(script.Parent.Goals)
local Parts = require(script.Parent.Parts)
local Upgrades = require(script.Parent.Upgrades)

local function percent(n: number): string
	return `{math.floor(n * 100 + 0.5)}%`
end

local match, reward, hits, repairs = Config.Match, Config.Rewards, Config.Hits, Config.Repair

local weapons = {}
for _, part in Parts.bySlot.Weapon do
	local w = part.weapon
	local times = if w.count then ` x {w.count}` else ""
	table.insert(weapons, `{part.name} ({part.rarity}): {w.damage}{times} damage every {w.cooldown} seconds, reach {w.range}. {part.desc}`)
end
local tracks = {}
for _, track in Upgrades.tracks do
	table.insert(tracks, `{track.name}: {track.desc}`)
end
local arenas = {}
for _, arena in Arenas do
	table.insert(arenas, `{arena.name} (level {arena.level}): {arena.desc}`)
end
local roles = {}
for _, compound in Compounds.list do
	roles[compound.role] = (roles[compound.role] or 0) + 1
end
local roleList = {}
for role, count in roles do
	table.insert(roleList, `{count} {role:lower()}`)
end
table.sort(roleList)

-- { icon, title, { { heading, { line, ... } }, ... } }
return {
	{ icon = "Play", title = "The basics", sections = {
		{ "What you do", {
			"You own one giant robot. Build it, fight with it, and use what you win to make it stronger.",
			"Every battle pays Scrap and pilot XP, and every hit you land moves you toward a new element. Elements mix into compounds, which are your robot's special powers.",
		} },
		{ "On the island", {
			"Your robot stands in your own hangar. Walk up and press it to climb in, improve it, or go to battle.",
			"The stalls around the plaza open the same pages as the Menu button.",
		} },
		{ "Free to play", { "Nothing here costs Robux. Every part, element and compound is earned by playing." } },
	} },
	{ icon = "Camera", title = "Controls", sections = {
		{ "Keyboard and mouse", { "WASD to move, Space to jump, hold the left mouse button to attack.", "Q, E and R use your three compounds. V changes the camera. M opens the menu on the island. F gets you out of the robot." } },
		{ "Gamepad", { "Left stick to move, right stick to look, RT to attack. X, Y and B use compounds. D-pad up changes the camera." } },
		{ "Touch", { "Hold the weapon button to attack and tap a compound to use it. Shots lean toward a nearby target, so turning the camera is enough to aim." } },
	} },
	{ icon = "Garage", title = "Robot parts", sections = {
		{ "Slots", {
			`A robot has {#Config.Slots} slots: {table.concat(Config.Slots, ", ")}. Cosmetic parts only change your looks.`,
			`Parts are bought with Scrap once your pilot level is high enough. Each part can be improved {Config.PartMaxLevel} times, and each step makes its good stats {percent(Config.PartLevelBonus)} better.`,
			`Blueprints save up to {Config.BlueprintCount} complete robots, so you can switch in one press.`,
		} },
		{ "Weapons", weapons },
		{ "Upgrades", {
			`Upgrades belong to the robot, whatever parts it wears. There are {#Upgrades.tracks} tracks with {Upgrades.maxLevel} levels each, and every level adds a little less than the one before. Spreading them out is the best value.`,
			table.unpack(tracks),
		} },
	} },
	{ icon = "Arena", title = "Battles", sections = {
		{ "How a match runs", {
			`Two robots, one arena, {match.Duration} seconds. The match ends when a robot's health reaches zero. If time runs out, the robot with the larger share of its health left wins.`,
			`Matchmaking looks for a robot within {match.RatingWindow} power of yours and widens the search the longer you wait.`,
			"Practice battles use a computer pilot and are always available.",
		} },
		{ "Rewards", {
			`Win: {reward.Win} Scrap and {reward.WinXP} XP. Draw: {reward.Draw} Scrap. Loss: {reward.Loss} Scrap and {reward.LossXP} XP.`,
			`Each counted hit adds {reward.PerHit} Scrap, up to {reward.MaxHitBonus}. Practice pays {percent(match.BotRewardScale)} of the Scrap.`,
			`A win against a player has a {percent(reward.DropChance)} chance to drop a rare cosmetic.`,
			"Fighting the same player again and again on one day pays less each time, and then nothing.",
		} },
		{ "Arenas", arenas },
	} },
	{ icon = "Elements", title = "Elements", sections = {
		{ "Unlocking", {
			`There are {#Elements.list} elements in six tiers. Choose one to research in the Element Lab, then land hits to finish it. Hits count, not wins.`,
			`The first element takes {ElementProgress.needed(0)} hits, and each new one takes {ElementProgress.needed(1) - ElementProgress.needed(0)} more than the last.`,
			"A tier opens once you have four elements from the tier before it.",
		} },
		{ "What counts as a hit", {
			`Up to {hits.MaxPerMatch} hits count in one match, and {hits.BotHitsPerDay} practice hits in one day.`,
			`Hits closer together than {hits.MinInterval} seconds count once. Hits on a robot that has stood idle for {hits.IdleSeconds} seconds do not count.`,
		} },
	} },
	{ icon = "Crafting", title = "Compounds", sections = {
		{ "Forging", {
			`Mix two to four different elements in the Compound Forge. {#Compounds.list} recipes work ({table.concat(roleList, ", ")}). Trying a mix that does nothing is free.`,
			"The Hints tab lists every recipe your elements can already make, with one ingredient hidden.",
		} },
		{ "Using them", {
			`Install up to {Config.LoadoutSize} compounds. Each needs energy and then cools down. Energy refills by itself during the fight.`,
			"After a stun, root or jam ends, your robot resists the next one for a moment, so nobody can be held forever.",
		} },
	} },
	{ icon = "Repair", title = "Damage and repair", sections = {
		{ "Wear", {
			"Parts wear down as your robot takes damage. You can see it: paint scrapes off, metal rusts, then sparks and smoke appear.",
			`A completely worn part is {percent(repairs.MaxPenalty)} weaker. Parts never stop working and are never lost.`,
		} },
		{ "Fixing", {
			"The Repair Station fixes one part or everything for Scrap. Better parts cost more to fix.",
			`Any part under {repairs.PatchBelow}% can be patched to {repairs.PatchTo}% for free, so running out of Scrap never stops you.`,
		} },
	} },
	{ icon = "Level", title = "Levels and goals", sections = {
		{ "Pilot level", { "XP raises your pilot level, which opens better parts and new arenas." } },
		{ "Every day", {
			`Collect a daily reward. It grows from {Config.DailyRewards[1]} to {Config.DailyRewards[#Config.DailyRewards]} Scrap over {#Config.DailyRewards} days in a row.`,
			`You also get {Config.ChallengesPerDay} new challenges a day. {#Goals.achievements} achievements pay out once each.`,
		} },
	} },
}
