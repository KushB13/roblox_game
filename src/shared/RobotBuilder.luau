--[[
	Builds the skeleton of a robot. The server makes every rig; what players see is added on their
	own device by the client's Skins module, so the network only carries a short description.

	build = { equipped, paint, parts = { [id] = { level, condition } }, loadout, upgrades }

	Rig: an invisible HumanoidRootPart carries collision and the Humanoid. Each limb is an invisible
	joint part on a Motor6D. The "Look" attribute lists parts, levels, paint and compounds, and one
	"Wear_<slot>" attribute per slot holds its condition.
]]
local CollectionService = game:GetService("CollectionService")
local Config = require(script.Parent.Config)
local Parts = require(script.Parent.Parts)

local RobotBuilder = { SKIN = "ForgeSkin" }

RobotBuilder.RootSize = Vector3.new(3.4, 3.2, 2.4)
RobotBuilder.HipHeight = 2.9
RobotBuilder.FootOffset = 4.5 -- root centre to the floor, at scale 1
RobotBuilder.EyeHeight = 2.75 -- above the root, in line with every head's lens

-- Joints named in PARENT hang from another joint; the rest hang from the root.
local PARENT = { ElbowR = "ArmR", ElbowL = "ArmL", KneeR = "LegR", KneeL = "LegL" }
RobotBuilder.JointOrder = { "Torso", "HeadJoint", "ArmR", "ArmL", "LegR", "LegL", "ElbowR", "ElbowL", "KneeR", "KneeL" }
local JOINTS = {
	ElbowR = CFrame.new(0.35, -1.45, 0),
	ElbowL = CFrame.new(-0.35, -1.45, 0),
	KneeR = CFrame.new(0, -1.45, 0),
	KneeL = CFrame.new(0, -1.45, 0),
	Torso = CFrame.new(0, 0, 0),
	HeadJoint = CFrame.new(0, 1.8, 0),
	ArmR = CFrame.new(2.05, 0.95, 0),
	ArmL = CFrame.new(-2.05, 0.95, 0),
	LegR = CFrame.new(1, -1.5, 0),
	LegL = CFrame.new(-1, -1.5, 0),
}
RobotBuilder.Joints = JOINTS
RobotBuilder.Hand = Vector3.new(0.35, -2.9, 0) -- weapon grip, measured from the shoulder

local GLIDERS = { TreadBase = true, HoverSkids = true } -- legs that roll or float instead of stepping

local function rgb(t): Color3
	return Color3.fromRGB(t[1], t[2], t[3])
end
RobotBuilder.rgb = rgb

-- Colours for the roles used by PartVisuals and RobotMeshes.
function RobotBuilder.palette(primary: number, secondary: number, glowIndex: number, gold: boolean?)
	if gold then
		local bright, deep = Color3.fromRGB(246, 190, 74), Color3.fromRGB(158, 106, 36)
		return { P = bright, L = bright:Lerp(Color3.new(1, 1, 1), 0.2), Q = bright:Lerp(deep, 0.4), S = bright:Lerp(deep, 0.2), Y = bright, D = deep, A = bright, K = deep:Lerp(Color3.new(), 0.3), G = Color3.fromRGB(255, 226, 150), N = Color3.new(1, 1, 1), W = bright }
	end
	local glow = rgb(Config.Glows[glowIndex].color)
	local palette = {
		P = rgb(Config.Paints[primary].color),
		S = rgb(Config.Paints[secondary].color),
		G = glow,
		D = Color3.fromRGB(80, 86, 96),
		A = Color3.fromRGB(178, 184, 194),
		K = Color3.fromRGB(44, 46, 52),
		W = glow:Lerp(Color3.new(1, 1, 1), 0.6),
		Y = Color3.fromRGB(236, 170, 36),
		N = Color3.new(1, 1, 1),
	}
	palette.L = palette.P:Lerp(Color3.new(1, 1, 1), 0.2)
	palette.Q = palette.P:Lerp(Color3.new(0, 0, 0), 0.32)
	return palette
end

---------------------------------------------------------------- description of the outside

-- "Head:VisorBlock:2,Arms:...|1,4,2|SlagShot,Bulkhead"
local function encode(build): string
	local bits = {}
	for _, slot in Config.Slots do
		local id = build.equipped[slot] or Parts.starters[slot]
		local owned = build.parts[id]
		table.insert(bits, `{slot}:{id}:{if owned and slot ~= "Cosmetic" then owned.level else 0}`)
	end
	local cans = {}
	for slot = 1, 3 do
		cans[slot] = (build.loadout or {})[slot] or ""
	end
	return `{table.concat(bits, ",")}|{build.paint.primary},{build.paint.secondary},{build.paint.glow}|{table.concat(cans, ",")}`
end

-- Reads the description back: { slots = { [slot] = { id, level } }, primary, secondary, glow, cans }
function RobotBuilder.readLook(model: Instance)
	local text = model:GetAttribute("Look")
	if type(text) ~= "string" then
		return nil
	end
	local sections = string.split(text, "|")
	local look = { slots = {}, cans = string.split(sections[3], ",") } :: any
	for _, bit in string.split(sections[1], ",") do
		local slot, id, level = table.unpack(string.split(bit, ":"))
		look.slots[slot] = { id = id, level = tonumber(level) or 0 }
	end
	local paint = string.split(sections[2], ",")
	look.primary, look.secondary, look.glow = tonumber(paint[1]), tonumber(paint[2]), tonumber(paint[3])
	return look
end

-- Condition of one slot, 0 to 100. Clients redraw rust, scratches, sparks and smoke from it.
function RobotBuilder.applyCondition(model: Model, slot: string, condition: number)
	model:SetAttribute("Wear_" .. slot, math.floor(math.clamp(condition, 0, 100) + 0.5))
end

---------------------------------------------------------------- rig

local function addJoints(model: Model)
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	local scale = model:GetAttribute("Scale") or 1
	local joints = {}
	for _, name in RobotBuilder.JointOrder do
		local anchor = if PARENT[name] then joints[PARENT[name]] else root
		local offset = CFrame.new(JOINTS[name].Position * scale)
		local joint = Instance.new("Part")
		joint.CanCollide, joint.CanTouch, joint.CanQuery, joint.Massless, joint.CastShadow = false, false, false, true, false
		joint.Name = name
		joint.Size = Vector3.new(0.4, 0.4, 0.4)
		joint.Transparency = 1
		joint.CFrame = anchor.CFrame * offset
		joint.Parent = model
		local motor = Instance.new("Motor6D")
		motor.Name = name .. "Motor"
		motor.Part0, motor.Part1 = anchor, joint
		motor.C0 = offset
		motor.Parent = root
		joints[name] = joint
	end
	local light = Instance.new("PointLight")
	light.Name = "CoreLight"
	light.Parent = root
end

-- Updates how an existing robot looks, without replacing the character.
function RobotBuilder.dress(model: Model, build)
	for _, slot in Config.Slots do
		local owned = build.parts[build.equipped[slot] or Parts.starters[slot]]
		RobotBuilder.applyCondition(model, slot, if owned and slot ~= "Cosmetic" then owned.condition else 100)
	end
	model:SetAttribute("Glides", GLIDERS[build.equipped.Legs] == true)
	model:SetAttribute("Look", encode(build))

	-- The core's light grows with total upgrades.
	local total = 0
	for _, level in build.upgrades or {} do
		total += level
	end
	local scale = model:GetAttribute("Scale") or 1
	local light = (model:FindFirstChild("HumanoidRootPart") :: Instance):FindFirstChild("CoreLight") :: PointLight
	light.Color = rgb(Config.Glows[build.paint.glow].color)
	light.Range = (7 + total * 0.12) * scale
	light.Brightness = 0.6 + total * 0.02
end

function RobotBuilder.create(build, name: string, scale: number?): Model
	local size = scale or 1
	local model = Instance.new("Model")
	model:SetAttribute("Scale", size)
	model.Name = name
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = RobotBuilder.RootSize * size
	root.Transparency = 1
	root.CanCollide = true
	root.CollisionGroup = "Robots"
	root.TopSurface = Enum.SurfaceType.Smooth
	root.BottomSurface = Enum.SurfaceType.Smooth
	root.CFrame = CFrame.new()
	root.Parent = model
	model.PrimaryPart = root

	local humanoid = Instance.new("Humanoid")
	humanoid.RigType = Enum.HumanoidRigType.R15
	humanoid.AutomaticScalingEnabled = false
	humanoid.RequiresNeck = false
	humanoid.BreakJointsOnDeath = false
	humanoid.HipHeight = RobotBuilder.HipHeight * size
	humanoid.UseJumpPower = true
	humanoid.JumpPower = 46 * math.sqrt(size)
	humanoid.MaxSlopeAngle = 60
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.Parent = model

	addJoints(model)
	RobotBuilder.dress(model, build)
	CollectionService:AddTag(model, RobotBuilder.SKIN)
	return model
end

return RobotBuilder
