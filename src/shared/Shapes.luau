--[[
	Every visible shape in the game comes from here.

	Plain Roblox parts have razor-sharp edges, which is what makes builds look unfinished.
	The server carves a small kit of bevelled and shaped pieces when it starts (see ShapeKit)
	and stores them in ReplicatedStorage. This module hands out copies. If a piece is missing,
	the closest plain part is used instead, so nothing ever fails to appear.

	Codes: B block  C cylinder (long axis X)  S ball  W wedge  E egg (stretched ball)
	       T tapered block (narrow top)  O dome (flat side down)  R ring (hole along X)  H hexagon (axis X)
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shapes = {}

-- Bevelled blocks are carved at a few proportions, then stretched slightly to fit.
local STEPS = { 1, 1.4, 2, 2.8, 4, 5.7, 8, 11.3, 16 }
Shapes.Steps = STEPS

local function step(ratio: number): number?
	for index, value in STEPS do
		if ratio <= value * 1.19 then
			return index
		end
	end
	return nil
end

-- Name of the kit piece for a block of this size, or nil when a bevel would not be visible.
function Shapes.bevelKey(size: Vector3): string?
	local least = math.min(size.X, size.Y, size.Z)
	if least < 0.28 then
		return nil
	end
	local x, y, z = step(size.X / least), step(size.Y / least), step(size.Z / least)
	return if x and y and z then `B_{x}_{y}_{z}` else nil
end

local function template(name: string?): BasePart?
	local kit = ReplicatedStorage:FindFirstChild("ShapeKit")
	return name and kit and kit:FindFirstChild(name) :: BasePart?
end

local PLAIN = { C = Enum.PartType.Cylinder, S = Enum.PartType.Ball, R = Enum.PartType.Cylinder, H = Enum.PartType.Cylinder }

function Shapes.new(code: string, size: Vector3): BasePart
	local part: BasePart
	local carved = template(if code == "B" then Shapes.bevelKey(size) elseif code == "T" or code == "O" or code == "R" or code == "H" then code else nil)
	if carved then
		part = carved:Clone()
	elseif code == "W" then
		part = Instance.new("WedgePart")
	else
		local plain = Instance.new("Part")
		plain.Shape = PLAIN[code] or Enum.PartType.Block
		if code == "E" or code == "O" then
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = plain
		end
		part = plain
	end
	part.Size = size
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	return part
end

return Shapes
