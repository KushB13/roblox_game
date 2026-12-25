local Levels = { max = 50 }

function Levels.xpFor(level: number): number -- xp needed to go from level to level + 1
	return 100 + (level - 1) * 45
end

-- returns level, xp into that level, xp needed for the next one
function Levels.fromXP(xp: number): (number, number, number)
	local level = 1
	while level < Levels.max and xp >= Levels.xpFor(level) do
		xp -= Levels.xpFor(level)
		level += 1
	end
	return level, xp, Levels.xpFor(level)
end

return Levels
