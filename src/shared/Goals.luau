-- Daily challenges and permanent achievements. `metric` is a key in profile.stats
-- or a computed counter supplied by ProfileLogic.metric.
return {
	challenges = {
		{ id = "hits40", text = "Land 40 counted hits", metric = "hits", goal = 40, scrap = 120, xp = 60 },
		{ id = "hits90", text = "Land 90 counted hits", metric = "hits", goal = 90, scrap = 220, xp = 100 },
		{ id = "play3", text = "Finish 3 battles", metric = "matches", goal = 3, scrap = 110, xp = 60 },
		{ id = "play6", text = "Finish 6 battles", metric = "matches", goal = 6, scrap = 200, xp = 100 },
		{ id = "win2", text = "Win 2 battles", metric = "wins", goal = 2, scrap = 150, xp = 80 },
		{ id = "damage1500", text = "Deal 1,500 damage", metric = "damage", goal = 1500, scrap = 150, xp = 80 },
		{ id = "damage4000", text = "Deal 4,000 damage", metric = "damage", goal = 4000, scrap = 260, xp = 120 },
		{ id = "casts25", text = "Use compounds 25 times", metric = "casts", goal = 25, scrap = 150, xp = 80 },
		{ id = "repair2", text = "Use the Repair Station 2 times", metric = "repairs", goal = 2, scrap = 90, xp = 40 },
		{ id = "upgrade2", text = "Buy 2 upgrades", metric = "upgradesBought", goal = 2, scrap = 120, xp = 60 },
	},
	achievements = {
		{ id = "FirstSpark", name = "First Spark", text = "Unlock your first element", metric = "elements", goal = 1, scrap = 100 },
		{ id = "HalfTable", name = "Half the Table", text = "Unlock 18 elements", metric = "elements", goal = 18, scrap = 800 },
		{ id = "FullTable", name = "Full Table", text = "Unlock all 36 elements", metric = "elements", goal = 36, scrap = 3000 },
		{ id = "Mixer", name = "Mixer", text = "Forge your first compound", metric = "compounds", goal = 1, scrap = 100 },
		{ id = "Alchemist", name = "Alchemist", text = "Forge 15 compounds", metric = "compounds", goal = 15, scrap = 900 },
		{ id = "GrandAlchemist", name = "Grand Alchemist", text = "Forge 40 compounds", metric = "compounds", goal = 40, scrap = 2500, part = "AlchemistRing" },
		{ id = "FirstWin", name = "Still Standing", text = "Win a battle", metric = "wins", goal = 1, scrap = 80 },
		{ id = "Wins25", name = "Arena Regular", text = "Win 25 battles", metric = "wins", goal = 25, scrap = 900 },
		{ id = "Wins100", name = "Forge Champion", text = "Win 100 battles", metric = "wins", goal = 100, scrap = 3000 },
		{ id = "Hits500", name = "Heavy Hitter", text = "Land 500 counted hits", metric = "hits", goal = 500, scrap = 600 },
		{ id = "Hits2000", name = "Relentless", text = "Land 2,000 counted hits", metric = "hits", goal = 2000, scrap = 2000 },
		{ id = "Collector", name = "Collector", text = "Own 20 robot parts", metric = "partsOwned", goal = 20, scrap = 700 },
		{ id = "Hoarder", name = "Full Workshop", text = "Own 40 robot parts", metric = "partsOwned", goal = 40, scrap = 2500 },
		{ id = "Tuner", name = "Fine Tuner", text = "Buy 20 upgrades", metric = "upgradesBought", goal = 20, scrap = 700 },
		{ id = "Mechanic", name = "Field Mechanic", text = "Use the Repair Station 15 times", metric = "repairs", goal = 15, scrap = 400 },
		{ id = "Played50", name = "Seasoned Frame", text = "Finish 50 battles", metric = "matches", goal = 50, scrap = 1000 },
	},
}
