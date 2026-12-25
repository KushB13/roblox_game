-- Procedural animation for every robot: walk cycle, breathing, aiming and attack swings.
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local RobotBuilder = require(game:GetService("ReplicatedStorage").Shared.RobotBuilder)

local RobotAnimator = {}
local attacks = {} -- [fighterId] = { at, kind }
local phases = {}

function RobotAnimator.attack(id: number, kind: string)
	attacks[id] = { at = os.clock(), kind = kind }
end

local function set(root: BasePart, name: string, angles: CFrame)
	local motor = root:FindFirstChild(name .. "Motor") :: Motor6D?
	if motor then
		motor.C0 = RobotBuilder.Joints[name] * angles
	end
end

local function pose(model: Model, dt: number)
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	if not root then
		return
	end
	local v = root.AssemblyLinearVelocity
	local speed = Vector3.new(v.X, 0, v.Z).Magnitude
	local stride = math.clamp(speed / 16, 0, 1.3)
	local phase = (phases[model] or 0) + dt * (2 + speed * 0.62)
	phases[model] = phase
	local swing = math.sin(phase) * 0.75 * stride
	local bob = math.abs(math.cos(phase)) * 0.16 * stride + math.sin(os.clock() * 2) * 0.03

	set(root, "LegR", CFrame.Angles(swing, 0, 0))
	set(root, "LegL", CFrame.Angles(-swing, 0, 0))
	set(root, "Torso", CFrame.new(0, bob, 0) * CFrame.Angles(-0.07 * stride, 0, swing * 0.05))
	set(root, "HeadJoint", CFrame.new(0, bob, 0) * CFrame.Angles(0, math.sin(os.clock() * 0.7) * 0.06, 0))

	local fighting = model:GetAttribute("InMatch")
	local rest = if fighting then 1.15 else 0
	-- The weapon arm stays raised outside battle too, so long blades clear the floor.
	local right, left = (if fighting then rest else 0.95) - swing * (if fighting then 0.15 else 0.3), rest * 0.6 + swing * (if fighting then 0.15 else 0.8)
	local roll = 0
	local attack = attacks[model:GetAttribute("FighterId")]
	if attack then
		local t = os.clock() - attack.at
		if attack.kind == "cone" and t < 0.32 then
			-- Wind up, then slam through.
			right = if t < 0.09 then 1.15 + t / 0.09 * 1.3 else 2.45 - (t - 0.09) / 0.23 * 1.7
			roll = 0.35
		elseif t < 0.22 then
			right = 1.55 + (0.22 - t) * 1.6 -- recoil
		end
	end
	set(root, "ArmR", CFrame.new(0, bob, 0) * CFrame.Angles(right, 0, 0) * CFrame.Angles(0, 0, -roll))
	set(root, "ArmL", CFrame.new(0, bob, 0) * CFrame.Angles(left, 0, 0))
end

function RobotAnimator.start()
	RunService.PreSimulation:Connect(function(dt)
		for _, model in CollectionService:GetTagged("ForgeRobot") do
			pose(model, dt)
		end
	end)
	CollectionService:GetInstanceRemovedSignal("ForgeRobot"):Connect(function(model)
		phases[model] = nil
	end)
end

return RobotAnimator
