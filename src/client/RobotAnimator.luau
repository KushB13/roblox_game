-- Procedural animation for every robot: weighty walk, idle breathing, aiming, recoil and landings.
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local RobotBuilder = require(game:GetService("ReplicatedStorage").Shared.RobotBuilder)

local RobotAnimator = { onStep = function(_model: Model, _strength: number) end }
local attacks = {} -- [fighterId] = { at, kind }
local states = {} -- [model] = smoothed values

function RobotAnimator.attack(id: number, kind: string)
	attacks[id] = { at = os.clock(), kind = kind }
end

local angles, sin, cos, clamp = CFrame.Angles, math.sin, math.cos, math.clamp

local function pose(model: Model, dt: number)
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	if not root then
		return
	end
	local scale = model:GetAttribute("Scale") or 1
	local s = states[model]
	if not s then
		s = { phase = 0, stride = 0, lean = 0, roll = 0, air = 0, land = 0, vy = 0, aim = 0, seed = math.random() * 10 }
		states[model] = s
	end
	local function set(name: string, cf: CFrame)
		local motor = root:FindFirstChild(name .. "Motor") :: Motor6D?
		if motor then
			motor.C0 = CFrame.new(RobotBuilder.Joints[name].Position * scale) * cf
		end
	end

	local ease = 1 - math.exp(-dt * 10)
	local slow = 1 - math.exp(-dt * 5)
	local now = os.clock() + s.seed
	local v = root.CFrame:VectorToObjectSpace(root.AssemblyLinearVelocity) / scale
	local speed = Vector3.new(v.X, 0, v.Z).Magnitude
	local glides = model:GetAttribute("Glides") == true
	local airborne = math.abs(v.Y) > 5
	if s.air > 0.5 and not airborne then
		-- Just touched down: squash, then recover.
		s.land = clamp(math.abs(s.vy) / 40, 0.2, 1)
		RobotAnimator.onStep(model, 1.6)
	end
	s.vy = if airborne then v.Y else 0
	s.air += ((if airborne then 1 else 0) - s.air) * ease
	s.land *= math.exp(-dt * 7)
	s.stride += (clamp(speed / 15, 0, 1.15) - s.stride) * ease
	s.lean += (clamp(-v.Z / 26, -0.5, 0.6) - s.lean) * slow
	s.roll += (clamp(v.X / 40, -0.3, 0.3) - s.roll) * slow

	-- Legs swing opposite ways; the knee folds while its foot travels forward.
	local before = s.phase
	s.phase += dt * (if speed > 0.6 then 2.4 + speed * 0.44 else 0) / math.sqrt(scale) ^ 0.5
	local stride = if glides then 0 else s.stride * (1 - s.air)
	if stride > 0.25 and math.floor(before / math.pi) ~= math.floor(s.phase / math.pi) then
		RobotAnimator.onStep(model, stride)
	end
	local backwards = if v.Z > 1 then -1 else 1
	local function leg(side: string, phase: number)
		local swing = sin(phase) * 0.62 * stride * backwards
		local lift = math.max(0, cos(phase) * backwards) * 0.95 * stride
		local tuck = s.air * 0.5 + s.land * 0.55
		set("Leg" .. side, angles(swing + lift * 0.4 + tuck, 0, 0))
		set("Knee" .. side, angles(-lift - tuck * 1.7, 0, 0))
	end
	leg("R", s.phase)
	leg("L", s.phase + math.pi)

	local breathe = sin(now * 1.8)
	local hover = if glides then sin(now * 3) * 0.05 else 0
	local bob = (math.abs(cos(s.phase)) * 0.24 - 0.12) * stride + breathe * 0.035 + hover - s.land * 0.5
	local sway = sin(s.phase) * 0.06 * stride
	local up = CFrame.new(0, bob * scale, 0)
	set("Torso", up * angles(-s.lean * 0.3 - s.land * 0.18, sway * 1.3, sway - s.roll * 0.4))
	-- The head counters the body, and glances around when idle.
	local idle = 1 - clamp(speed / 4, 0, 1)
	local glance = sin(now * 0.55) * sin(now * 0.21) * 0.6 * idle
	set("HeadJoint", up * angles(s.lean * 0.12 + breathe * 0.015, glance - sway, 0))

	local fighting = model:GetAttribute("InMatch") == true
	s.aim += ((if fighting then 1 else 0) - s.aim) * slow
	local arm = sin(s.phase) * 0.5 * stride * (1 - s.aim * 0.8)
	local shoulderR, elbowR = 0.12 + s.aim * 0.5 - arm, 0.42 + s.aim * 0.42 + math.abs(arm) * 0.3
	local shoulderL, elbowL = 0.05 + s.aim * 0.35 + arm, 0.25 + s.aim * 0.75 + math.abs(arm) * 0.3
	local twist = 0
	local attack = attacks[model:GetAttribute("FighterId")]
	if attack then
		local t = os.clock() - attack.at
		if attack.kind == "cone" and t < 0.42 then
			-- Wind up over the shoulder, slam through, settle.
			local windup = clamp(t / 0.1, 0, 1)
			local slam = clamp((t - 0.1) / 0.12, 0, 1)
			local settle = clamp((t - 0.26) / 0.16, 0, 1)
			shoulderR += (windup * 1.7 - slam * 2) * (1 - settle)
			elbowR += (windup * 0.6 - slam * 0.9) * (1 - settle)
			twist = (windup * 0.35 - slam * 0.75) * (1 - settle)
		elseif t < 0.26 then
			local kick = (1 - t / 0.26) ^ 2
			shoulderR += kick * 0.45
			elbowR += kick * 0.35
			twist = -kick * 0.12
		end
	end
	shoulderR += s.air * 0.3
	shoulderL += s.air * 0.3
	set("ArmR", up * angles(shoulderR, twist, 0.06 + s.air * 0.25))
	set("ArmL", up * angles(shoulderL, twist, -0.06 - s.air * 0.25))
	set("ElbowR", angles(elbowR, 0, 0))
	set("ElbowL", angles(elbowL, 0, 0))
end

function RobotAnimator.start()
	RunService.PreSimulation:Connect(function(dt)
		local camera = workspace.CurrentCamera.CFrame.Position
		for _, model in CollectionService:GetTagged("ForgeRobot") do
			local root = model.PrimaryPart
			-- Parked robots far away do not need to breathe.
			if root and (root.Position - camera).Magnitude < 420 then
				pose(model, dt)
			end
		end
	end)
	CollectionService:GetInstanceRemovedSignal("ForgeRobot"):Connect(function(model)
		states[model] = nil
	end)
end

return RobotAnimator
