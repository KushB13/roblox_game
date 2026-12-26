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
local Shapes = require(script.Parent.Shapes)

local RobotBuilder = {}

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

local RUST = Color3.fromRGB(112, 62, 34)
local HAND = CFrame.new(0.35, -2.9, 0)
local BEND = -1.5 -- arm and leg shapes centred below this follow the elbow or knee
local GLIDERS = { TreadBase = true, HoverSkids = true } -- legs that roll or float instead of stepping

local MATERIALS = {
	P = Enum.Material.SmoothPlastic, L = Enum.Material.SmoothPlastic, Q = Enum.Material.SmoothPlastic, S = Enum.Material.SmoothPlastic, Y = Enum.Material.SmoothPlastic,
	G = Enum.Material.Neon, N = Enum.Material.Neon, D = Enum.Material.Metal, A = Enum.Material.Metal, K = Enum.Material.Rubber, W = Enum.Material.Glass,
}
local SHINE = { P = 0.07, L = 0.07, Q = 0.05, S = 0.07, Y = 0.05, A = 0.16, D = 0.04 }

local function rgb(t): Color3
	return Color3.fromRGB(t[1], t[2], t[3])
end
RobotBuilder.rgb = rgb

local function quiet(part: BasePart)
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.Massless = true
end

local function weld(a: BasePart, b: BasePart)
	local w = Instance.new("WeldConstraint")
	w.Part0, w.Part1 = a, b
	w.Parent = b
end

-- `lower` is the elbow or knee joint, if this slot has one.
local function addShapes(model: Model, joint: BasePart, slot: string, rows, base: CFrame, mirror: boolean, palette, scale: number, lower: BasePart?)
	for index, row in rows do
		local side = if mirror then -1 else 1
		local part = Shapes.new(row[1], Vector3.new(row[3], row[4], row[5]) * scale)
		quiet(part)
		part.Name = slot
		part.Color = palette[row[2]]
		part.Material = MATERIALS[row[2]]
		part.Reflectance = SHINE[row[2]] or 0
		part.Transparency = if row[2] == "W" then 0.45 else 0
		-- Tiny trims would add shadow cost without a visible shadow.
		part.CastShadow = row[2] ~= "G" and row[2] ~= "N" and math.max(row[3], row[4], row[5]) > 0.7
		part.CFrame = joint.CFrame
			* base
			* CFrame.new(row[6] * side * scale, row[7] * scale, row[8] * scale)
			* CFrame.Angles(math.rad(row[9] or 0), math.rad((row[10] or 0) * side), math.rad((row[11] or 0) * side))
		part:SetAttribute("Slot", slot)
		part:SetAttribute("Role", row[2])
		part:SetAttribute("Shape", row[1])
		part:SetAttribute("BaseColor", part.Color)
		part:SetAttribute("Main", index == 1)
		part.Parent = model
		weld(if lower and row[7] < BEND then lower else joint, part)
	end
end

---------------------------------------------------------------- wear

-- Repaints one slot for its condition: rust, corroded plating, scratches, then sparks and smoke.
function RobotBuilder.applyCondition(model: Model, slot: string, condition: number)
	local worn = 1 - math.clamp(condition, 0, 100) / 100
	local scale = model:GetAttribute("Scale") or 1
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
		if role == "N" or role == "W" or role == "K" then
			continue
		elseif role == "G" then
			-- Damaged systems lose their glow.
			part.Color = color:Lerp(Color3.new(0.12, 0.12, 0.14), worn * 0.6)
		else
			part.Color = color:Lerp(RUST, worn * 0.7)
			part.Material = if condition < 45 then Enum.Material.CorrodedMetal else MATERIALS[role]
			part.Reflectance = if condition < 70 then 0 else SHINE[role] or 0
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
				local length = rng:NextNumber(0.3, 0.7) * math.min(part.Size.X, part.Size.Y) * (if part:GetAttribute("Shape") ~= "B" then 0.45 else 1)
				scratch.Size = Vector3.new(0.06 * scale, length, 0.06 * scale)
				scratch.Color = Color3.fromRGB(205, 200, 192)
				scratch.Material = Enum.Material.Metal
				local half = part.Size / 2
				local at = if onFront
					then Vector3.new(rng:NextNumber(-0.7, 0.7) * half.X, rng:NextNumber(-0.6, 0.6) * half.Y, -half.Z)
					else Vector3.new(half.X * (if rng:NextNumber() < 0.5 then -1 else 1), rng:NextNumber(-0.6, 0.6) * half.Y, rng:NextNumber(-0.6, 0.6) * half.Z)
				-- Pull the mark onto the surface of round parts, or it would float beside them.
				local shape = part:GetAttribute("Shape")
				if shape == "S" or shape == "O" then
					at = at.Unit * math.min(half.X, half.Y, half.Z)
				elseif shape == "C" or shape == "R" or shape == "H" then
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
				sparks.Size = NumberSequence.new(0.22 * scale, 0)
				sparks.Lifetime = NumberRange.new(0.25, 0.6)
				sparks.Speed = NumberRange.new(5 * scale, 11 * scale)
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
				smoke.Size = NumberSequence.new(0.6 * scale, 2 * scale)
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
	local scale = model:GetAttribute("Scale") or 1
	for _, child in root:GetChildren() do
		if child:IsA("Motor6D") or child:IsA("PointLight") then
			child:Destroy()
		end
	end

	local joints = {}
	for _, name in RobotBuilder.JointOrder do
		local offset = JOINTS[name]
		local anchor = if PARENT[name] then joints[PARENT[name]] else root
		offset = CFrame.new(offset.Position * scale)
		local joint = Instance.new("Part")
		quiet(joint)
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
	model:SetAttribute("Glides", GLIDERS[build.equipped.Legs] == true)

	local glow = rgb(Config.Glows[build.paint.glow].color)
	local palette = {
		P = rgb(Config.Paints[build.paint.primary].color),
		S = rgb(Config.Paints[build.paint.secondary].color),
		G = glow,
		D = Color3.fromRGB(58, 62, 72),
		A = Color3.fromRGB(204, 210, 220),
		K = Color3.fromRGB(34, 36, 42),
		W = glow:Lerp(Color3.new(1, 1, 1), 0.6),
		Y = Color3.fromRGB(255, 190, 44),
		N = Color3.new(1, 1, 1),
	}
	palette.L = palette.P:Lerp(Color3.new(1, 1, 1), 0.3)
	palette.Q = palette.P:Lerp(Color3.new(0, 0, 0), 0.32)
	local none = CFrame.new()
	for _, slot in Config.Slots do
		local id = build.equipped[slot] or Parts.starters[slot]
		local rows = PartVisuals[id]
		if slot == "Head" then
			addShapes(model, joints.HeadJoint, slot, rows, none, false, palette, scale)
		elseif slot == "Arms" then
			addShapes(model, joints.ArmR, slot, rows, none, false, palette, scale, joints.ElbowR)
			addShapes(model, joints.ArmL, slot, rows, none, true, palette, scale, joints.ElbowL)
		elseif slot == "Legs" then
			addShapes(model, joints.LegR, slot, rows, none, false, palette, scale, joints.KneeR)
			addShapes(model, joints.LegL, slot, rows, none, true, palette, scale, joints.KneeL)
		elseif slot == "Weapon" then
			local grip = CFrame.new((HAND.Position - JOINTS.ElbowR.Position) * scale)
			addShapes(model, joints.ElbowR, slot, rows, grip, false, palette, scale)
		else
			addShapes(model, joints.Torso, slot, rows, none, false, palette, scale)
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
							rivet.Size = Vector3.new(0.2, 0.2, 0.2) * scale
							rivet.Material = Enum.Material.Neon
							rivet.Color = glow
							rivet.CFrame = main.CFrame * CFrame.new((pip - (owned.level + 1) / 2) * 0.28 * scale, main.Size.Y * 0.36, -main.Size.Z / 2)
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
			local cap = Shapes.new("H", Vector3.new(1.25, 0.72, 0.72) * scale)
			quiet(cap)
			cap.Name = "CanisterCage"
			cap.Color, cap.Material = palette.D, Enum.Material.Metal
			cap.CFrame = joints.Torso.CFrame * CFrame.new((slot - 2) * 0.85 * scale, -0.95 * scale, 1.7 * scale) * CFrame.Angles(0, 0, math.pi / 2)
			cap.Parent = model
			weld(joints.Torso, cap)
			local can = Shapes.new("C", Vector3.new(0.8, 0.78, 0.78) * scale)
			quiet(can)
			can.Name = "Canister"
			can.Material = Enum.Material.Neon
			can.Color = rgb(Elements.byName[compound.recipe[1]].color):Lerp(rgb(Elements.byName[compound.recipe[2]].color), 0.5)
			can.CFrame = joints.Torso.CFrame * CFrame.new((slot - 2) * 0.85 * scale, -0.95 * scale, 1.7 * scale) * CFrame.Angles(0, 0, math.pi / 2)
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
	light.Range = (7 + total * 0.12) * scale
	light.Brightness = 0.6 + total * 0.02
	light.Parent = root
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

	RobotBuilder.dress(model, build)
	return model
end

return RobotBuilder
