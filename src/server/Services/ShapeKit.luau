--[[
	Carves the bevelled shape kit once per server. See Shapes for how it is used.
	This is the fallback: when the game may build meshes from code, players' devices make far
	better models themselves (see MeshBaker) and nothing is carved here.
]]
local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shapes = require(ReplicatedStorage.Shared.Shapes)
local PartVisuals = require(ReplicatedStorage.Shared.PartVisuals)

local ShapeKit = { ready = false }

-- Can this game make meshes from code? Published games need "Allow Mesh / Image APIs" switched on.
ShapeKit.meshes = pcall(function()
	(AssetService:CreateEditableMesh() :: any):Destroy()
end)

local folder = Instance.new("Folder")
folder.Name = "ShapeKit"
folder.Parent = ReplicatedStorage

local FAR = CFrame.new(0, 6000, 0) -- carving happens out of sight, far above the map

local function solid(size: Vector3, cf: CFrame, shape): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.Size = size
	part.CFrame = FAR * cf
	part.Shape = shape or Enum.PartType.Block
	part.Parent = workspace
	return part
end

local function store(name: string, base: BasePart, others: { BasePart }, method: string, smooth: number)
	local ok, result = pcall(function()
		local options = Enum.CollisionFidelity.Box
		return if method == "union"
			then base:UnionAsync(others, options, Enum.RenderFidelity.Precise)
			else base:SubtractAsync(others, options, Enum.RenderFidelity.Precise)
	end)
	if ok and result then
		result.Name = name
		result.UsePartColor = true
		result.SmoothingAngle = smooth
		result.Anchored = false
		result.Parent = folder
	else
		warn("[ShapeKit]", name, result)
	end
	base:Destroy()
	for _, part in others do
		part:Destroy()
	end
end

-- A block with all twelve edges cut at 45 degrees.
local function bevelled(name: string)
	local x, y, z = name:match("B_(%d+)_(%d+)_(%d+)")
	local s = Shapes.Steps
	local h = Vector3.new(s[tonumber(x) :: number], s[tonumber(y) :: number], s[tonumber(z) :: number]) -- half size
	local cut = 0.26
	local cuts = {}
	for _, a in { -1, 1 } do
		for _, b in { -1, 1 } do
			local w = cut * 3
			local function add(size: Vector3, normal: Vector3, reach: number, turn: CFrame)
				table.insert(cuts, solid(size, CFrame.new(normal.Unit * ((reach - cut) / math.sqrt(2) + w / 2)) * turn))
			end
			local eighth = math.pi / 4
			add(Vector3.new(h.X * 2 + 1, w, w), Vector3.new(0, a, b), h.Y + h.Z, CFrame.Angles(eighth, 0, 0))
			add(Vector3.new(w, h.Y * 2 + 1, w), Vector3.new(a, 0, b), h.X + h.Z, CFrame.Angles(0, eighth, 0))
			add(Vector3.new(w, w, h.Z * 2 + 1), Vector3.new(a, b, 0), h.X + h.Y, CFrame.Angles(0, 0, eighth))
		end
	end
	store(name, solid(h * 2, CFrame.new()), cuts, "subtract", 0)
end

local CARVE = {
	-- Sides lean in so the top is 70% as wide as the bottom.
	T = function()
		local cuts = {}
		local lean = math.atan(0.6 / 4)
		for i = 0, 3 do
			local side = CFrame.Angles(0, i * math.pi / 2, 0) * CFrame.new(0, 0, 1.7) * CFrame.Angles(-lean, 0, 0) * CFrame.new(0, 0, 2)
			table.insert(cuts, solid(Vector3.new(8, 8, 4), side))
		end
		store("T", solid(Vector3.new(4, 4, 4), CFrame.new()), cuts, "subtract", 0)
	end,
	O = function()
		store("O", solid(Vector3.new(4, 4, 4), CFrame.new(), Enum.PartType.Ball), { solid(Vector3.new(6, 4, 6), CFrame.new(0, -2, 0)) }, "subtract", 40)
	end,
	R = function()
		store("R", solid(Vector3.new(2, 4, 4), CFrame.new(), Enum.PartType.Cylinder), { solid(Vector3.new(4, 2.9, 2.9), CFrame.new(), Enum.PartType.Cylinder) }, "subtract", 40)
	end,
	H = function()
		local function bar(i)
			return solid(Vector3.new(2, 4, 4 / math.sqrt(3)), CFrame.Angles(i * math.pi / 3, 0, 0))
		end
		store("H", bar(0), { bar(1), bar(2) }, "union", 0)
	end,
}

local requested, waiting = {}, 0

-- Carves any pieces not made yet. Returns once they are done, or after `patience` seconds.
function ShapeKit.ensure(names: { [string]: any }, patience: number)
	local list = {}
	for name in names do
		if not requested[name] then
			requested[name] = true
			table.insert(list, name)
		end
	end
	local nextIndex = 0
	-- A few at a time, so a starting server stays responsive.
	for _ = 1, math.min(8, #list) do
		waiting += 1
		task.spawn(function()
			while nextIndex < #list do
				nextIndex += 1
				local name = list[nextIndex]
				if CARVE[name] then
					CARVE[name]()
				else
					bevelled(name)
				end
			end
			waiting -= 1
		end)
	end
	local start = os.clock()
	while waiting > 0 and os.clock() - start < patience do
		task.wait()
	end
end

-- Everything the robots need, before the first one is built.
function ShapeKit.prepareRobots()
	if ShapeKit.meshes then
		ShapeKit.ready = true
		return
	end
	local names = { T = true, O = true, R = true, H = true }
	for _, rows in PartVisuals do
		for _, row in rows do
			local key = row[1] == "B" and Shapes.bevelKey(Vector3.new(row[3], row[4], row[5]))
			if key then
				names[key] = true
			end
		end
	end
	ShapeKit.ensure(names, 20)
	ShapeKit.ready = true
end

-- Swaps finished scenery blocks for their bevelled versions.
function ShapeKit.polish(parts: { BasePart })
	if ShapeKit.meshes then
		return
	end
	local names, keyed = {}, {}
	for _, part in parts do
		local key = Shapes.bevelKey(part.Size)
		if key and part.Parent then
			names[key] = true
			table.insert(keyed, { part = part, key = key })
		end
	end
	ShapeKit.ensure(names, 60)
	for _, item in keyed do
		local carved = folder:FindFirstChild(item.key)
		local old = item.part
		if carved and old.Parent then
			local new = carved:Clone() :: any
			new.Name = old.Name
			new.Size, new.CFrame, new.Anchored = old.Size, old.CFrame, true
			new.Color, new.Material, new.Reflectance, new.Transparency = old.Color, old.Material, old.Reflectance, old.Transparency
			new.CanCollide, new.CanQuery, new.CanTouch, new.CastShadow = old.CanCollide, old.CanQuery, old.CanTouch, old.CastShadow
			for _, child in old:GetChildren() do
				child.Parent = new
			end
			new.Parent = old.Parent
			old:Destroy()
		end
	end
end

return ShapeKit
