-- Reuses effect parts instead of creating and destroying hundreds a second.
local RunService = game:GetService("RunService")

local Pool = {}

local folder = Instance.new("Folder")
folder.Name = "Effects"
folder.Parent = workspace
Pool.folder = folder

local AWAY = CFrame.new(0, 5000, 0)
local LIMIT = 260
local idle = {}
local due = {} -- [part] = when it goes back
local tokens = {} -- [part] = which use of it this is
local made, uses = 0, 0

-- A plain part, ready to be styled, and a token for Pool.holds. Goes back to the pool by itself after `life` seconds.
function Pool.take(life: number): (Part, number)
	local part = table.remove(idle)
	if part and part.Parent ~= folder then
		made -= 1
		part = nil
	end
	if not part then
		if made >= LIMIT then
			-- Too much going on: recycle whatever would have finished first.
			local first, soonest = nil, math.huge
			for other, at in due do
				if at < soonest then
					first, soonest = other, at
				end
			end
			if first then
				Pool.free(first)
				return Pool.take(life)
			end
		end
		made += 1
		part = Instance.new("Part")
		part.Anchored = true
		part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
		part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		part.Parent = folder
	end
	local ready = part :: Part
	uses += 1
	due[ready] = os.clock() + life
	tokens[ready] = uses
	return ready, uses
end

function Pool.free(part: Part)
	if not due[part] then
		return
	end
	due[part] = nil
	part:ClearAllChildren()
	part.Transparency = 1
	part.CFrame = AWAY
	table.insert(idle, part)
end

-- True while the part still belongs to whoever was given this token.
function Pool.holds(part: Part, token: number): boolean
	return due[part] ~= nil and tokens[part] == token
end

function Pool.clear()
	for part in table.clone(due) do
		Pool.free(part)
	end
end

function Pool.start()
	RunService.Heartbeat:Connect(function()
		local now = os.clock()
		for part, at in due do
			if now >= at then
				Pool.free(part)
			end
		end
	end)
end

return Pool
