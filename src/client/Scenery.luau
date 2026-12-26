--[[
	Upgrades the world on this screen. The server places simple solid parts; this module swaps each
	one for a mesh baked here: bevelled panels for walls and floors, and detailed models for trees,
	crates, cars and so on. Identical pieces share one mesh, which the engine draws in one go.
]]
local CollectionService = game:GetService("CollectionService")
local Shared = game:GetService("ReplicatedStorage").Shared
local Forge = require(Shared.MeshForge)
local PropMeshes = require(Shared.PropMeshes)
local Baker = require(script.Parent.MeshBaker)

local Scenery = {}

local M = Enum.Material
local V = Vector3.new
local STAND = CFrame.Angles(0, 0, math.pi / 2)

---------------------------------------------------------------- plain shapes

local SMOOTH = { [M.SmoothPlastic] = true, [M.Metal] = true }

local BUILD = {
	B = function(k, size: Vector3, detail: boolean)
		Forge.box(k, "P", size, CFrame.new(), detail)
	end,
	T = function(k, size: Vector3)
		Forge.box(k, "P", size, CFrame.new(), false, { 0.7, 0.7 })
	end,
	O = function(k, size: Vector3)
		local rows = { { 0, 0 } }
		for i = 0, 8 do
			local a = i / 8 * math.pi / 2
			table.insert(rows, { math.sin(a), math.cos(a) * 0.5 })
		end
		Forge.lathe(k, "P", rows, CFrame.new(0, -size.Y / 2, 0) * STAND, { scale = V(size.Y, size.Z, size.X), sides = 24 })
	end,
	R = function(k, size: Vector3)
		local x, lip = 0.5, 0.012
		Forge.lathe(k, "P", { { -x, 0.3625 }, { -x, 0.5 - lip }, { -x + 0.08, 0.5 }, { x - 0.08, 0.5 }, { x, 0.5 - lip }, { x, 0.3625 }, { -x, 0.3625 } }, CFrame.new(), { scale = size, sides = if size.Y > 40 then 72 elseif size.Y > 12 then 48 else 28 })
	end,
	H = function(k, size: Vector3)
		Forge.hex(k, "P", size.X, math.min(size.Y, size.Z), CFrame.new())
	end,
}

local function round(n: number): number
	return math.floor(n * 20 + 0.5) / 20
end

local function reshape(part: Instance)
	if not part:IsA("Part") or not part:HasTag("Shape") then
		return
	end
	local code = part:GetAttribute("Shape")
	local size = V(round(part.Size.X), round(part.Size.Y), round(part.Size.Z))
	local least, most = math.min(size.X, size.Y, size.Z), math.max(size.X, size.Y, size.Z)
	-- Big smooth surfaces get machined panel lines, which need their own colours.
	local detail = Forge.fine and code == "B" and SMOOTH[part.Material] == true and least >= 0.9 and most >= 3 and most <= 46 and part.Transparency == 0
	local tint = part.Color
	local key = `{code}/{size.X},{size.Y},{size.Z}` .. (if detail then `/{tint:ToHex()}` else "")
	local entries = Baker.get(key, function()
		local k = Forge.kit()
		BUILD[code](k, size, detail)
		local pieces = {}
		for group, mesh in k.groups do
			local palette = { P = tint, K = tint:Lerp(Color3.new(0.1, 0.11, 0.14), 0.7), D = Color3.fromRGB(84, 90, 100), A = Color3.fromRGB(170, 176, 186) }
			table.insert(pieces, { group = group, mesh = mesh, tile = 8, colors = if detail then Forge.paint(mesh, palette, 0) else nil })
		end
		return pieces
	end)
	if not entries or not part.Parent or part:HasTag("Swapped") then
		return
	end
	part:AddTag("Swapped")
	for _, entry in entries do
		local mesh = entry.part:Clone()
		mesh.Name = "Piece"
		mesh.CFrame = part.CFrame * CFrame.new(entry.centre)
		mesh.Color = if detail then Color3.new(1, 1, 1) else tint
		mesh.Material = if entry.group == "M" then M.Metal else part.Material
		mesh.Reflectance, mesh.Transparency = part.Reflectance, part.Transparency
		mesh.CastShadow = part.CastShadow and most > 0.8
		mesh.Parent = part.Parent
	end
	if part.CanCollide or part.CanQuery or part:GetChildren()[1] then
		part.Transparency = 1 -- still solid, and signs and lights stay on it
		part.CastShadow = false
	else
		part:Destroy()
	end
end

---------------------------------------------------------------- props

local FINISH = {
	P = { M.SmoothPlastic, 0.02 }, M = { M.Metal, 0.08 }, G = { M.Neon, 0 }, N = { M.Neon, 0 }, W = { M.Glass, 0.1 },
}
local SMALL = { flowers = true, fan = true }
local GLOW = Color3.fromRGB(255, 232, 178)

-- Finished meshes for one kind of prop, or nil when meshes are unavailable. Yields.
function Scenery.prop(kind: string, seed: number, tint: Color3?, tint2: Color3?)
	local shape = if PropMeshes.plants[kind] then seed else 1
	return Baker.get(`prop/{kind}/{shape}/{if tint then tint:ToHex() else ""}/{if tint2 then tint2:ToHex() else ""}`, function()
		local k = Forge.kit()
		PropMeshes[kind].build(k, shape)
		local palette = PropMeshes.palette(kind, tint, tint2)
		local pieces = {}
		for group, mesh in k.groups do
			-- Below zero, paint() leaves soft things such as leaves without bare metal edges.
			table.insert(pieces, { group = group, mesh = mesh, colors = if group == "G" then nil else Forge.paint(mesh, palette, if PropMeshes.plants[kind] or kind == "fan" then -0.2534 else 0.08) })
		end
		return pieces
	end)
end

function Scenery.finish(entry, scale: number): BasePart
	local part = entry.part:Clone()
	part.Size = entry.part.Size * scale
	part.Material, part.Reflectance = FINISH[entry.group][1], FINISH[entry.group][2]
	if entry.group == "G" then
		part.Color = GLOW
		part.CastShadow = false
	end
	return part
end

local function dressProp(model: Instance)
	local kind = model:GetAttribute("Kind")
	if not model:IsA("Model") or not PropMeshes[kind] then
		return
	end
	local entries = Scenery.prop(kind, model:GetAttribute("Seed") or 1, model:GetAttribute("Tint"))
	if not entries or not model.Parent or model:GetAttribute("Dressed") then
		return
	end
	model:SetAttribute("Dressed", true)
	local scale = model:GetAttribute("Scale") or 1
	local body = model:FindFirstChild("Body") :: BasePart? -- only loose props have one
	local base = if body then nil else model:GetPivot()

	local function hide(part: Instance)
		if part:IsA("BasePart") and not part:GetAttribute("Baked") then
			if part.CanCollide or part:GetChildren()[1] then
				part.Transparency = 1
				part.CastShadow = false
			else
				part:Destroy()
			end
		end
	end
	for _, part in model:GetDescendants() do
		hide(part)
	end
	for _, entry in entries do
		local part = Scenery.finish(entry, scale)
		part.Name = "Mesh"
		part:SetAttribute("Baked", true)
		part.CastShadow = part.CastShadow and not SMALL[kind]
		if body then
			local offset = (model:GetAttribute("Base") :: CFrame) * CFrame.new(entry.centre * scale)
			part.Anchored, part.Massless = false, true
			part.CFrame = body.CFrame * offset
			local weld = Instance.new("Weld")
			weld.Part0, weld.Part1, weld.C0 = body, part, offset
			weld.Parent = part
		else
			part.CFrame = (base :: CFrame) * CFrame.new(entry.centre * scale)
		end
		part.Parent = model
	end
	model.DescendantAdded:Connect(hide)
end

---------------------------------------------------------------- start

local function each(tag: string, run: (Instance) -> ())
	CollectionService:GetInstanceAddedSignal(tag):Connect(function(x)
		task.defer(run, x) -- its attributes and children arrive in the same step
	end)
	-- Nearest first, so what you can see improves first.
	local list = CollectionService:GetTagged(tag)
	local eye = workspace.CurrentCamera.CFrame.Position
	local far = {}
	for _, x in list do
		far[x] = ((x :: PVInstance):GetPivot().Position - eye).Magnitude
	end
	table.sort(list, function(a, b)
		return far[a] < far[b]
	end)
	for _, x in list do
		task.spawn(run, x)
	end
end

function Scenery.start()
	each("Prop", dressProp)
	each("Shape", reshape)
end

return Scenery
