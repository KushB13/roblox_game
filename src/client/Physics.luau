--[[
	Real rigid bodies for show: armour shards, spent shells and the wreck of a beaten robot.
	They exist only on this screen and never touch the fight.
]]
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local RobotBuilder = require(game:GetService("ReplicatedStorage").Shared.RobotBuilder)
local Pool = require(script.Parent.Pool)
local Sounds = require(script.Parent.Sounds)
local State = require(script.Parent.State)

local Physics = {}

local GROUP = "Debris" -- registered by the server; ignores robots and other debris
local LIMIT = 70
local HEAVY = PhysicalProperties.new(3.2, 0.55, 0.28, 1, 1)
local bits = {} -- { part, until, clinks }
local spare = {}
local wrecks = {}

local function rand(a: number, b: number): number
	return a + math.random() * (b - a)
end

local function anyWay(): Vector3
	return Vector3.new(rand(-1, 1), rand(-0.2, 1), rand(-1, 1))
end

local function retire(bit)
	bit.part.Anchored = true
	bit.part.CanCollide = false
	bit.part.CFrame = CFrame.new(0, 4000, 0)
	table.insert(spare, bit)
end

-- Throws one solid chunk. The oldest is reused once there are plenty.
function Physics.chunk(pos: Vector3, velocity: Vector3, size: Vector3, tint: Color3, material: Enum.Material, life: number)
	local bit = table.remove(spare)
	if not bit and #bits >= LIMIT then
		bit = table.remove(bits, 1)
	end
	if not bit or not bit.part.Parent then
		local part = Instance.new("Part")
		part.Name = "Debris"
		part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		part.CanQuery, part.CanTouch = false, false
		part.CollisionGroup = GROUP
		part.CustomPhysicalProperties = HEAVY
		part.Parent = Pool.folder
		bit = { part = part }
	end
	local part = bit.part
	part.Size, part.Color, part.Material = size, tint, material
	part.CFrame = CFrame.new(pos) * CFrame.Angles(rand(0, 6), rand(0, 6), rand(0, 6))
	part.Transparency = 0
	part.CastShadow = size.Magnitude > 1
	part.CanCollide = true
	part.Anchored = false
	part.AssemblyLinearVelocity = velocity
	part.AssemblyAngularVelocity = anyWay() * 26
	bit.ends, bit.speed, bit.clinks = os.clock() + life, velocity.Y, 0
	table.insert(bits, bit)
end

-- A handful of armour splinters thrown out of a hit.
function Physics.shards(pos: Vector3, away: Vector3, count: number, tint: Color3, scale: number)
	if State.profile and State.profile.settings.fast then
		count = count // 2
	end
	for i = 1, count do
		local size = Vector3.new(rand(0.25, 0.8), rand(0.08, 0.16), rand(0.2, 0.55)) * scale
		local dark = i % 3 == 0
		Physics.chunk(pos, (away + anyWay() * 0.8) * rand(14, 34), size, if dark then Color3.fromRGB(72, 76, 84) else tint, if dark then Enum.Material.Metal else Enum.Material.SmoothPlastic, rand(2.5, 4.5))
	end
end

function Physics.shell(pos: Vector3, right: Vector3, scale: number)
	Physics.chunk(pos, right * rand(8, 13) + Vector3.new(0, rand(12, 18), 0), Vector3.new(0.22, 0.22, 0.6) * scale, Color3.fromRGB(214, 164, 66), Enum.Material.Metal, 2.5)
end

---------------------------------------------------------------- wrecks

-- Which body each limb falls with, and how big that body is at scale 1.
local LIMBS = {
	Torso = { "Torso", Vector3.new(2.9, 2.7, 2) }, HeadJoint = { "HeadJoint", Vector3.new(1.5, 1.4, 1.5) },
	ArmR = { "ArmR", Vector3.new(1.2, 1.6, 1.3) }, ElbowR = { "ElbowR", Vector3.new(1, 1.8, 1.1) },
	ArmL = { "ArmL", Vector3.new(1.2, 1.6, 1.3) }, ElbowL = { "ElbowL", Vector3.new(1, 1.8, 1.1) },
	LegR = { "LegR", Vector3.new(1, 1.5, 1.1) }, KneeR = { "KneeR", Vector3.new(1.1, 1.5, 1.7) },
	LegL = { "LegL", Vector3.new(1, 1.5, 1.1) }, KneeL = { "KneeL", Vector3.new(1.1, 1.5, 1.7) },
}
local BELOW = { ElbowR = true, ElbowL = true, LegR = true, LegL = true, KneeR = true, KneeL = true, ArmR = true, ArmL = true }

-- The robot falls apart: every limb becomes its own rigid body, thrown out from the middle.
function Physics.wreck(model: Model)
	local root = model.PrimaryPart
	if wrecks[model] or not root then
		return
	end
	local scale = model:GetAttribute("Scale") or 1
	local folder = Instance.new("Folder")
	folder.Name = "Wreck"
	wrecks[model] = folder
	local bodies = {}
	for name, limb in LIMBS do
		local joint = model:FindFirstChild(name) :: BasePart?
		if joint then
			local body = Instance.new("Part")
			body.Name = name
			body.Size = limb[2] * scale
			body.Transparency = 1
			body.CanQuery, body.CanTouch, body.CastShadow = false, false, false
			body.CollisionGroup = GROUP
			body.CustomPhysicalProperties = HEAVY
			body.CFrame = joint.CFrame * CFrame.new(0, if BELOW[name] then -limb[2].Y / 2 * scale else 0, 0)
			body.Parent = folder
			bodies[joint] = body
		end
	end
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") and part:GetAttribute("Slot") then
			local weld = part:FindFirstChildOfClass("Weld")
			local body = weld and bodies[weld.Part0]
			if body then
				local copy = part:Clone()
				copy:ClearAllChildren()
				copy.LocalTransparencyModifier = 0
				copy.CanCollide, copy.Massless = false, true
				copy.CFrame = part.CFrame
				local hold = Instance.new("Weld")
				hold.Part0, hold.Part1 = body, copy
				hold.C0 = body.CFrame:ToObjectSpace(part.CFrame)
				hold.Parent = copy
				copy.Parent = folder
			end
			part.LocalTransparencyModifier = 1
			part.CastShadow = false
		end
	end
	folder.Parent = Pool.folder
	for _, body in bodies do
		local out = body.Position - root.Position
		local side = Vector3.new(out.X, 0, out.Z) + anyWay() * 0.6
		body.AssemblyLinearVelocity = root.AssemblyLinearVelocity * 0.4 + side * rand(6, 11) + Vector3.new(0, rand(12, 30), 0)
		body.AssemblyAngularVelocity = anyWay() * rand(4, 9)
	end
	model.Destroying:Once(function()
		Physics.unwreck(model)
	end)
end

function Physics.unwreck(model: Model)
	local folder = wrecks[model]
	wrecks[model] = nil
	if folder then
		folder:Destroy()
	end
end

function Physics.clear()
	for model in table.clone(wrecks) do
		Physics.unwreck(model)
	end
	for _, bit in bits do
		retire(bit)
	end
	table.clear(bits)
end

function Physics.start()
	RunService.Heartbeat:Connect(function()
		local now = os.clock()
		for i = #bits, 1, -1 do
			local bit = bits[i]
			if now >= bit.ends then
				table.remove(bits, i)
				retire(bit)
				continue
			end
			local part = bit.part
			part.Transparency = math.clamp(1 - (bit.ends - now) / 0.5, 0, 1)
			-- A sudden change in fall speed means it bounced.
			local fall = part.AssemblyLinearVelocity.Y
			if bit.clinks < 2 and bit.speed < -9 and fall > bit.speed + 7 then
				bit.clinks += 1
				Sounds.at("clink", part.Position, rand(0.9, 1.3) / math.max(part.Size.Magnitude, 0.6), 0.5)
			end
			bit.speed = fall
		end
	end)
	-- Crates and barrels sound like themselves when they are knocked about.
	local speeds = setmetatable({}, { __mode = "k" }) :: any
	local clock = 0
	RunService.Heartbeat:Connect(function(dt)
		clock += dt
		if clock < 0.05 then
			return
		end
		clock = 0
		local eye = workspace.CurrentCamera.CFrame.Position
		for _, body in CollectionService:GetTagged("Loose") do
			local v = (body :: BasePart).AssemblyLinearVelocity
			local change = (v - (speeds[body] or Vector3.zero)).Magnitude
			speeds[body] = v
			if change > 12 and ((body :: BasePart).Position - eye).Magnitude < 130 then
				Sounds.at("thud", (body :: BasePart).Position, rand(0.9, 1.15), math.clamp(change / 45, 0.2, 1))
			end
		end
	end)
	local function watch(model: Instance)
		model:GetAttributeChangedSignal("Wrecked"):Connect(function()
			if model:GetAttribute("Wrecked") then
				Physics.wreck(model :: Model)
				Physics.onWreck(model :: Model)
			end
		end)
	end
	CollectionService:GetInstanceAddedSignal(RobotBuilder.SKIN):Connect(watch)
	for _, model in CollectionService:GetTagged(RobotBuilder.SKIN) do
		watch(model)
	end
end

Physics.onWreck = function(_model: Model) end

return Physics
