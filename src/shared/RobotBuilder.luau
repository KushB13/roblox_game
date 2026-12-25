--[[
	Builds the physical robot from a build table. Used by the server for real robots
	and by the client for viewport previews.

	build = { equipped, paint, parts = { [id] = { level, condition } }, loadout, upgrades }

	Rig: an invisible HumanoidRootPart carries collision and the Humanoid. Each limb is an
	invisible joint part on a Motor6D; the visible shapes are welded to their joint.
]]
local Config = require(script.Parent.Config)
local Parts = require(script.Parent.Parts)
local Compounds = require(script.Parent.Compounds)
local Elements = require(script.Parent.Elements)
local PartVisuals = require(script.Parent.PartVisuals)

local RobotBuilder = {}

RobotBuilder.RootSize = Vector3.new(3.4, 3.2, 2.4)
RobotBuilder.HipHeight = 2.9
RobotBuilder.EyeHeight = 2.75 -- above the root, in line with every head's lens

local JOINTS = {
	Torso = CFrame.new(0, 0, 0),
	HeadJoint = CFrame.new(0, 1.8, 0),
	ArmR = CFrame.new(2.05, 0.95, 0),
	ArmL = CFrame.new(-2.05, 0.95, 0),
	LegR = CFrame.new(1, -1.5, 0),
	LegL = CFrame.new(-1, -1.5, 0),
}
RobotBuilder.Joints = JOINTS

local RUST = Color3.fromRGB(112, 62, 34)
local HAND = CFrame.new(0.35, -2.9, 0)

local function rgb(t): Color3
	return Color3.fromRGB(t[1], t[2], t[3])
end
RobotBuilder.rgb = rgb

local function makeShape(shape: string): BasePart
	if shape == "W" then
		return Instance.new("WedgePart")
	end
	local part = Instance.new("Part")
	part.Shape = if shape == "C" then Enum.PartType.Cylinder elseif shape == "S" then Enum.PartType.Ball else Enum.PartType.Block
	return part
end

local function quiet(part: BasePart)
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.Massless = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
end

local function weld(a: BasePart, b: BasePart)
	local w = Instance.new("WeldConstraint")
	w.Part0, w.Part1 = a, b
	w.Parent = b
end

local function addShapes(model: Model, joint: BasePart, slot: string, rows, base: CFrame, mirror: boolean, palette)
	for index, row in rows do
		local side = if mirror then -1 else 1
		local part = makeShape(row[1])
		quiet(part)
		part.Name = slot
		part.Size = Vector3.new(row[3], row[4], row[5])
		part.Color = palette[row[2]]
		part.Material = if row[2] == "G" then Enum.Material.Neon elseif row[2] == "A" then Enum.Material.SmoothPlastic else Enum.Material.Metal
		part.CFrame = joint.CFrame
			* base
			* CFrame.new(row[6] * side, row[7], row[8])
			* CFrame.Angles(math.rad(row[9] or 0), math.rad((row[10] or 0) * side), math.rad((row[11] or 0) * side))
		part:SetAttribute("Slot", slot)
		part:SetAttribute("Role", row[2])
		part:SetAttribute("BaseColor", part.Color)
		part:SetAttribute("Main", index == 1)
		part.Parent = model
		weld(joint, part)
	end
end

---------------------------------------------------------------- wear

-- Repaints one slot for its condition: rust, corroded plating, scratches, then sparks and smoke.
function RobotBuilder.applyCondition(model: Model, slot: string, condition: number)
	local worn = 1 - math.clamp(condition, 0, 100) / 100
	for _, part in model:GetChildren() do
		if part:GetAttribute("WearOf") == slot then
			part:Destroy()
		end
	end
	for _, part in model:GetChildren() do
		if not part:IsA("BasePart") or part:GetAttribute("Slot") ~= slot then
			continue
		end
		local role = part:GetAttribute("Role")
		local color = part:GetAttribute("BaseColor")
		if role == "G" then
			-- Damaged systems lose their glow.
			part.Color = color:Lerp(Color3.new(0.12, 0.12, 0.14), worn * 0.6)
		else
			part.Color = color:Lerp(RUST, worn * 0.7)
			part.Material = if condition < 45 then Enum.Material.CorrodedMetal elseif role == "A" then Enum.Material.SmoothPlastic else Enum.Material.Metal
		end
		if part:GetAttribute("Main") then
			for _, child in part:GetChildren() do
				if child:IsA("ParticleEmitter") then
					child:Destroy()
				end
			end
			-- Scratches: thin bright gouges on the front and sides. Seeded, so they stay put.
			local rng = Random.new(#slot * 97 + math.floor(part.Size.X * 100))
			for _ = 1, math.floor(worn * 7) do
				local onFront = rng:NextNumber() < 0.6
				local scratch = Instance.new("Part")
				quiet(scratch)
				scratch.Name = "Scratch"
				scratch:SetAttribute("WearOf", slot)
				local length = rng:NextNumber(0.3, 0.7) * math.min(part.Size.X, part.Size.Y) * (if part:IsA("Part") and part.Shape ~= Enum.PartType.Block then 0.5 else 1)
				scratch.Size = Vector3.new(0.06, length, 0.06)
				scratch.Color = Color3.fromRGB(205, 200, 192)
				scratch.Material = Enum.Material.Metal
				local half = part.Size / 2
				local at = if onFront
					then Vector3.new(rng:NextNumber(-0.7, 0.7) * half.X, rng:NextNumber(-0.6, 0.6) * half.Y, -half.Z)
					else Vector3.new(half.X * (if rng:NextNumber() < 0.5 then -1 else 1), rng:NextNumber(-0.6, 0.6) * half.Y, rng:NextNumber(-0.6, 0.6) * half.Z)
				-- Pull the mark onto the surface of round parts, or it would float beside them.
				local shape = if part:IsA("Part") then part.Shape else Enum.PartType.Block
				if shape == Enum.PartType.Ball then
					at = at.Unit * math.min(half.X, half.Y, half.Z)
				elseif shape == Enum.PartType.Cylinder then
					local around = Vector3.new(0, at.Y, at.Z)
					around = if around.Magnitude > 0.01 then around.Unit else Vector3.zAxis
					at = Vector3.new(math.clamp(at.X, -half.X, half.X), 0, 0) + around * math.min(half.Y, half.Z)
				end
				scratch.CFrame = part.CFrame * CFrame.new(at) * CFrame.Angles(0, 0, math.rad(rng:NextNumber(20, 70)))
				scratch.Parent = model
				weld(part, scratch)
			end
			if condition < 35 then
				local sparks = Instance.new("ParticleEmitter")
				sparks.Name = "Sparks"
				sparks.Texture = "rbxasset://textures/particles/sparkles_main.dds"
				sparks.Color = ColorSequence.new(Color3.fromRGB(255, 220, 130), Color3.fromRGB(255, 120, 40))
				sparks.Size = NumberSequence.new(0.22, 0)
				sparks.Lifetime = NumberRange.new(0.25, 0.6)
				sparks.Speed = NumberRange.new(5, 11)
				sparks.SpreadAngle = Vector2.new(180, 180)
				sparks.Acceleration = Vector3.new(0, -35, 0)
				sparks.LightEmission = 1
				sparks.Rate = if condition < 15 then 9 else 4
				sparks.Parent = part
			end
			if condition < 18 then
				local smoke = Instance.new("ParticleEmitter")
				smoke.Name = "Smoke"
				smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
				smoke.Color = ColorSequence.new(Color3.fromRGB(70, 70, 74))
				smoke.Size = NumberSequence.new(0.6, 2)
				smoke.Transparency = NumberSequence.new(0.55, 1)
				smoke.Lifetime = NumberRange.new(0.8, 1.4)
				smoke.Speed = NumberRange.new(2, 4)
				smoke.Rate = 5
				smoke.Parent = part
			end
		end
	end
end

---------------------------------------------------------------- building

local function clearVisuals(model: Model)
	for _, child in model:GetChildren() do
		if child:IsA("BasePart") and child.Name ~= "HumanoidRootPart" then
			child:Destroy()
		end
	end
end

-- (Re)creates everything visible on an existing rig without replacing the character.
function RobotBuilder.dress(model: Model, build)
	clearVisuals(model)
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	for _, child in root:GetChildren() do
		if child:IsA("Motor6D") or child:IsA("PointLight") then
			child:Destroy()
		end
	end

	local joints = {}
	for name, offset in JOINTS do
		local joint = Instance.new("Part")
		quiet(joint)
		joint.Name = name
		joint.Size = Vector3.new(0.4, 0.4, 0.4)
		joint.Transparency = 1
		joint.CFrame = root.CFrame * offset
		joint.Parent = model
		local motor = Instance.new("Motor6D")
		motor.Name = name .. "Motor"
		motor.Part0, motor.Part1 = root, joint
		motor.C0 = offset
		motor.Parent = root
		joints[name] = joint
	end

	local glow = rgb(Config.Glows[build.paint.glow].color)
	local palette = {
		P = rgb(Config.Paints[build.paint.primary].color),
		S = rgb(Config.Paints[build.paint.secondary].color),
		G = glow,
		D = Color3.fromRGB(48, 50, 56),
		A = Color3.fromRGB(206, 208, 212),
	}
	local none = CFrame.new()
	for _, slot in Config.Slots do
		local id = build.equipped[slot] or Parts.starters[slot]
		local rows = PartVisuals[id]
		if slot == "Head" then
			addShapes(model, joints.HeadJoint, slot, rows, none, false, palette)
		elseif slot == "Arms" then
			addShapes(model, joints.ArmR, slot, rows, none, false, palette)
			addShapes(model, joints.ArmL, slot, rows, none, true, palette)
		elseif slot == "Legs" then
			addShapes(model, joints.LegR, slot, rows, none, false, palette)
			addShapes(model, joints.LegL, slot, rows, none, true, palette)
		elseif slot == "Weapon" then
			addShapes(model, joints.ArmR, slot, rows, HAND, false, palette)
		else
			addShapes(model, joints.Torso, slot, rows, none, false, palette)
		end

		local owned = build.parts[id]
		if owned and slot ~= "Cosmetic" then
			RobotBuilder.applyCondition(model, slot, owned.condition)
			-- One glowing rivet per part level.
			if owned.level > 0 then
				for _, main in model:GetChildren() do
					if main:GetAttribute("Slot") == slot and main:GetAttribute("Main") then
						for pip = 1, owned.level do
							local rivet = Instance.new("Part")
							quiet(rivet)
							rivet.Name = "LevelPip"
							rivet.Shape = Enum.PartType.Ball
							rivet.Size = Vector3.new(0.2, 0.2, 0.2)
							rivet.Material = Enum.Material.Neon
							rivet.Color = glow
							rivet.CFrame = main.CFrame * CFrame.new((pip - (owned.level + 1) / 2) * 0.28, main.Size.Y * 0.36, -main.Size.Z / 2)
							rivet.Parent = model
							weld(main, rivet)
						end
					end
				end
			end
		end
	end

	-- Installed compounds ride on the back as coloured canisters.
	for slot, id in build.loadout or {} do
		local compound = Compounds.byId[id]
		if compound then
			local can = Instance.new("Part")
			quiet(can)
			can.Name = "Canister"
			can.Shape = Enum.PartType.Cylinder
			can.Size = Vector3.new(1, 0.5, 0.5)
			can.Material = Enum.Material.Neon
			can.Color = rgb(Elements.byName[compound.recipe[1]].color):Lerp(rgb(Elements.byName[compound.recipe[2]].color), 0.5)
			can.CFrame = joints.Torso.CFrame * CFrame.new((slot - 2) * 0.8, -1, 1.7) * CFrame.Angles(0, 0, math.pi / 2)
			can.Parent = model
			weld(joints.Torso, can)
		end
	end

	-- The core's light grows with total upgrades.
	local total = 0
	for _, level in build.upgrades or {} do
		total += level
	end
	local light = Instance.new("PointLight")
	light.Color = glow
	light.Range = 7 + total * 0.12
	light.Brightness = 0.6 + total * 0.02
	light.Parent = root
end

function RobotBuilder.create(build, name: string): Model
	local model = Instance.new("Model")
	model.Name = name
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = RobotBuilder.RootSize
	root.Transparency = 1
	root.CanCollide = true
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
	humanoid.HipHeight = RobotBuilder.HipHeight
	humanoid.UseJumpPower = true
	humanoid.JumpPower = 46
	humanoid.MaxSlopeAngle = 60
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.Parent = model

	RobotBuilder.dress(model, build)
	return model
end

return RobotBuilder
