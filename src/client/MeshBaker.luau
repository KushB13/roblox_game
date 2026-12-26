--[[
	Turns geometry from MeshForge into real MeshParts on this device.

	Work happens one mesh at a time and pauses whenever a frame's share of time is used up, so the
	game keeps running smoothly. Finished meshes are cached: a second robot with the same part, paint
	and wear costs only a copy. If this device or game does not allow meshes made from code,
	Baker.available turns false and callers draw plain shapes instead.
]]
local AssetService = game:GetService("AssetService")
local Forge = require(game:GetService("ReplicatedStorage").Shared.MeshForge)

export type Entry = { part: BasePart, centre: Vector3, group: string, tag: string? }
type Piece = { group: string, mesh: Forge.Mesh, colors: { Color3 }?, tag: string?, tile: number? }

local Baker = { available = true, budget = 0.012 }

local CACHE = 700 -- finished sets kept before the least used are dropped
local cache: { [string]: { entries: { Entry }, used: number } } = {}
local cached = 0
local jobs, waiting = {}, {}
local working = false
local failures = 0

-- Gives the frame back when this slice of work has run long enough.
local sliceStart = 0
function Baker.breathe()
	if os.clock() - sliceStart > Baker.budget then
		task.wait()
		sliceStart = os.clock()
	end
end

-- After the first loading rush, use much less of each frame.
task.delay(20, function()
	Baker.budget = 0.004
end)

local function upload(piece: Piece): Entry?
	local source = piece.mesh
	if #source.t < 3 then
		return nil
	end
	local centre, size = Forge.bounds(source)
	local positions = table.create(#source.p)
	for i, p in source.p do
		positions[i] = p - centre
	end
	Baker.breathe()

	local mesh = AssetService:CreateEditableMesh()
	if not mesh then
		error("out of mesh memory")
	end
	local attribute = Enum.MeshAttribute
	local vertices = mesh:BatchAdd(attribute.Vertex, positions)
	local normals = mesh:BatchAdd(attribute.Normal, source.n)
	local faces, corners = {}, {}
	for i = 1, #source.t, 3 do
		local a, b, c = source.t[i], source.t[i + 1], source.t[i + 2]
		table.insert(faces, { vertices[a], vertices[b], vertices[c] })
		table.insert(corners, { normals[a], normals[b], normals[c] })
	end
	local ids = mesh:BatchAdd(attribute.Face, faces)
	mesh:BatchSetFaceAttributes(ids, corners)
	Baker.breathe()
	if piece.colors then
		local colors = mesh:BatchAdd(attribute.Color, piece.colors, table.create(#piece.colors, 1))
		local painted = {}
		for i = 1, #source.t, 3 do
			table.insert(painted, { colors[source.t[i]], colors[source.t[i + 1]], colors[source.t[i + 2]] })
		end
		mesh:BatchSetFaceAttributes(ids, painted)
	end

	if piece.tile then
		-- Flat projection from the nearest axis, so built-in materials keep their real-world size.
		local flat = table.create(#source.p)
		for i, p in source.p do
			local n = source.n[i]
			local x, y, z = math.abs(n.X), math.abs(n.Y), math.abs(n.Z)
			flat[i] = (if y >= x and y >= z then Vector2.new(p.X, p.Z) elseif x >= z then Vector2.new(p.Z, -p.Y) else Vector2.new(p.X, -p.Y)) / piece.tile
		end
		local uvs = mesh:BatchAdd(attribute.UV, flat)
		local mapped = {}
		for i = 1, #source.t, 3 do
			table.insert(mapped, { uvs[source.t[i]], uvs[source.t[i + 1]], uvs[source.t[i + 2]] })
		end
		mesh:BatchSetFaceAttributes(ids, mapped)
	end

	-- Freezing the mesh gives its editing memory back. If that is refused, use it as it is.
	local content = Content.fromObject(mesh)
	local frozen = false
	pcall(function()
		local result, fixed = AssetService:CreateDataModelContentAsync(content)
		if result == Enum.CreateContentResult.Success and fixed then
			content, frozen = fixed, true
		end
	end)
	local part = AssetService:CreateMeshPartAsync(content, {
		CollisionFidelity = Enum.CollisionFidelity.Box,
		RenderFidelity = Enum.RenderFidelity.Automatic,
	})
	if frozen then
		mesh:Destroy()
	end
	part.Size = size
	part.Anchored = true
	part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
	sliceStart = os.clock()
	return { part = part, centre = centre, group = piece.group, tag = piece.tag }
end

local function forgetOldest()
	local oldest, age = nil, math.huge
	for key, item in cache do
		if item.used < age then
			oldest, age = key, item.used
		end
	end
	if oldest then
		for _, entry in cache[oldest].entries do
			entry.part:Destroy()
		end
		cache[oldest] = nil
		cached -= 1
	end
end

local function run()
	working = true
	Forge.breathe = Baker.breathe
	while #jobs > 0 do
		local job = table.remove(jobs, 1) :: any
		local entries: { Entry }? = nil
		if Baker.available then
			local ok, result = pcall(function()
				local out = {}
				for _, piece in job.make() do
					table.insert(out, upload(piece))
				end
				return out
			end)
			if ok then
				entries, failures = result, 0
				cache[job.key] = { entries = result, used = os.clock() }
				cached += 1
				if cached > CACHE then
					forgetOldest()
				end
			else
				failures += 1
				if failures == 1 then
					warn("[MeshBaker]", job.key, result)
				end
				if failures >= 3 then
					Baker.available = false
				end
			end
		end
		local threads = waiting[job.key]
		waiting[job.key] = nil
		for _, thread in threads do
			task.spawn(thread, entries)
		end
	end
	working = false
end

--[[
	The finished meshes for `key`, building them with make() the first time. Yields.
	make returns { { group, mesh, colors?, tag? }, ... }. Returns nil if meshes cannot be made.
	urgent jobs (robots in a battle) go to the front of the line.
]]
function Baker.get(key: string, make: () -> { Piece }, urgent: boolean?): { Entry }?
	local ready = cache[key]
	if ready then
		ready.used = os.clock()
		return ready.entries
	end
	if not Baker.available then
		return nil
	end
	if waiting[key] then
		table.insert(waiting[key], coroutine.running())
	else
		waiting[key] = { coroutine.running() }
		table.insert(jobs, if urgent then 1 else #jobs + 1, { key = key, make = make })
		if not working then
			task.defer(run)
			working = true
		end
	end
	return coroutine.yield()
end

-- How many sets are still waiting to be made.
function Baker.pending(): number
	return if working then #jobs + 1 else 0
end

return Baker
