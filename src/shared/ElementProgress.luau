-- Rules for unlocking elements with hits.
local Elements = require(script.Parent.Elements)

local ElementProgress = {}

function ElementProgress.count(unlocked): number
	local n = 0
	for _, element in Elements.list do
		if unlocked[element.name] then
			n += 1
		end
	end
	return n
end

-- Hits needed for the next element when `n` are already unlocked.
function ElementProgress.needed(n: number): number
	return 6 + n * 3
end

-- A tier opens once four elements of the tier before it are unlocked.
function ElementProgress.tierOpen(unlocked, tier: number): boolean
	if tier <= 1 then
		return true
	end
	local have = 0
	for _, element in Elements.list do
		if element.tier == tier - 1 and unlocked[element.name] then
			have += 1
		end
	end
	return have >= 4 and ElementProgress.tierOpen(unlocked, tier - 1)
end

function ElementProgress.canTarget(unlocked, name): boolean
	local element = Elements.byName[name]
	return element ~= nil and not unlocked[name] and ElementProgress.tierOpen(unlocked, element.tier)
end

function ElementProgress.defaultTarget(unlocked): string
	for _, element in Elements.list do
		if ElementProgress.canTarget(unlocked, element.name) then
			return element.name
		end
	end
	return ""
end

return ElementProgress
