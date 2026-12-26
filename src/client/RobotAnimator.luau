--[[
	Physical animation for every robot. Feet plant on the ground and stay there until the body has
	moved too far, then step; two-bone inverse kinematics bends the legs to reach them. The body
	hangs on springs, so it leans into turns, sags on landings, and rocks when it fires or is hit.
]]
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local RobotBuilder = require(game:GetService("ReplicatedStorage").Shared.RobotBuilder)

local RobotAnimator = { onStep = function(_model: Model, _strength: number, _foot: Vector3) end }

local attacks = {} -- [fighterId] = { at, kind }
local states = {} -- [model]

local V = Vector3.new
local angles, sin, clamp = CFrame.Angles, math.sin, math.clamp
local JOINTS = RobotBuilder.Joints
local HIP, KNEE = -JOINTS.LegR.Position.Y, -JOINTS.KneeR.Position.Y
local SHIN = RobotBuilder.FootOffset - HIP - KNEE
local NEAR, FAR = 110, 420

---------------------------------------------------------------- springs

local function spring(stiffness: number, damping: number)
	return { x = 0, v = 0, k = stiffness, c = damping }
end

local function pull(s, goal: number, dt: number): number
	s.v += ((goal - s.x) * s.k - s.v * s.c) * dt
	s.x += s.v * dt
	return s.x
end

local function stateOf(model: Model)
	local s = states[model]
	if not s then
		s = {
			air = 0, aim = 0, stride = 0, fall = 0, skipped = 0, seed = math.random() * 10,
			last = Vector3.zero, accel = Vector3.zero,
			height = spring(150, 13), pitch = spring(110, 11), roll = spring(110, 11), twist = spring(120, 13),
			feet = { { side = 1, t = 1 }, { side = -1, t = 1 } },
			motors = {},
		}
		states[model] = s
	end
	return s
end

local function stateFor(id: number)
	for model, s in states do
		if model:GetAttribute("FighterId") == id then
			return s, model
		end
	end
	return nil, nil
end

function RobotAnimator.attack(id: number, kind: string)
	attacks[id] = { at = os.clock(), kind = kind }
	local s = stateFor(id)
	if s then
		-- Guns kick the body back; swings throw it forward.
		s.pitch.v += if kind == "cone" then -1.4 elseif kind == "beam" then 2.6 else 1.1
		s.twist.v += if kind == "cone" then 1.6 else -0.9
	end
end

-- Rocks a robot away from a blow that came from `from`.
function RobotAnimator.hit(id: number, from: Vector3, strength: number)
	local s, model = stateFor(id)
	local root = model and model.PrimaryPart
	if s and root then
		local away = root.CFrame:VectorToObjectSpace(root.Position - from)
		away = V(away.X, 0, away.Z)
		if away.Magnitude > 0.1 then
			away = away.Unit * strength
			s.pitch.v += away.Z * 2.4
			s.roll.v -= away.X * 2.4
			s.height.v -= strength * 1.2
		end
	end
end

-- How far the body has sunk on its springs, for the first-person camera.
function RobotAnimator.bounce(model: Model): number
	local s = states[model]
	return if s then clamp(s.height.x, -0.95, 0.25) else 0
end

---------------------------------------------------------------- legs

local ground = RaycastParams.new()
ground.FilterType = Enum.RaycastFilterType.Exclude

local function floorUnder(point: Vector3, scale: number): Vector3
	local hit = workspace:Raycast(point + V(0, 1.6 * scale, 0), V(0, -3 * scale, 0), ground)
	return if hit then hit.Position else point
end

-- Hip and knee angles that put the foot at `goal`, measured from the hip at scale 1.
local function reach(goal: Vector3): (CFrame, CFrame)
	local length = clamp(goal.Magnitude, math.abs(KNEE - SHIN) + 0.05, KNEE + SHIN - 0.005)
	local roll = math.atan2(goal.X, -goal.Y)
	local pitch = math.atan2(-goal.Z, math.sqrt(goal.X * goal.X + goal.Y * goal.Y))
	local hip = math.acos(clamp((KNEE * KNEE + length * length - SHIN * SHIN) / (2 * KNEE * length), -1, 1))
	local knee = math.acos(clamp((KNEE * KNEE + SHIN * SHIN - length * length) / (2 * KNEE * SHIN), -1, 1))
	return angles(0, 0, roll) * angles(pitch + hip, 0, 0), angles(knee - math.pi, 0, 0)
end
RobotAnimator.reach = reach

local function walk(model: Model, s, root: BasePart, scale: number, velocity: Vector3, speed: number, dt: number, near: boolean)
	local flat = V(velocity.X, 0, velocity.Z)
	local span = (0.42 + 0.85 * s.stride) * scale -- how far a foot may trail or lead
	local time = clamp(0.36 - speed * 0.013, 0.14, 0.34) * scale ^ 0.35
	local heading = if flat.Magnitude > 0.5 then flat.Unit else Vector3.zero
	for i, foot in s.feet do
		local other = s.feet[3 - i]
		local home = root.Position + root.CFrame:VectorToWorldSpace(V(foot.side, -RobotBuilder.FootOffset, 0) * scale)
		if not foot.at or (foot.at - home).Magnitude > 7 * scale or s.air > 0.6 then
			foot.at, foot.from, foot.t, foot.floor = home, home, 1, home.Y
			continue
		end
		if foot.t >= 1 then
			local off = V(foot.at.X - home.X, 0, foot.at.Z - home.Z)
			local late = off:Dot(heading) < 0 and off.Magnitude > span
			local stray = off.Magnitude > (if speed < 1 then 0.3 * scale else span * 1.15)
			-- One foot carries the weight unless the robot is running flat out.
			if (late or stray) and (other.t >= 1 or (speed > 9 and other.t > 0.55)) then
				foot.t, foot.from = 0, foot.at
			end
		end
		if foot.t < 1 then
			foot.t = math.min(1, foot.t + dt / time)
			local goal = home + heading * span * 0.85 + flat * time * (1 - foot.t)
			if near and (foot.t >= 1 or not foot.floor) then
				foot.floor = clamp(floorUnder(goal, scale).Y, home.Y - 0.9 * scale, home.Y + 1.2 * scale)
			elseif not near then
				foot.floor = home.Y
			end
			local ease = foot.t * foot.t * (3 - 2 * foot.t)
			local point = foot.from:Lerp(V(goal.X, foot.floor or goal.Y, goal.Z), ease)
			foot.at = point + V(0, if foot.t < 1 then sin(foot.t * math.pi) * (0.28 + 0.5 * s.stride) * scale else 0, 0)
			if foot.t >= 1 then
				s.height.v -= 0.7 + s.stride * 1.3 -- the body drops onto the planted leg
				s.roll.v += foot.side * (0.25 + 0.35 * s.stride)
				RobotAnimator.onStep(model, 0.45 + s.stride * 0.65, foot.at)
			end
		end
	end
end

---------------------------------------------------------------- whole body

local function pose(model: Model, dt: number, near: boolean)
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	if not root then
		return
	end
	local scale = model:GetAttribute("Scale") or 1
	local s = stateOf(model)
	local function set(name: string, cf: CFrame, raise: number?)
		local motor = s.motors[name]
		if not motor or not motor.Parent then
			motor = root:FindFirstChild(name .. "Motor")
			s.motors[name] = motor
			if not motor then
				return
			end
		end
		motor.C0 = CFrame.new((JOINTS[name].Position + V(0, raise or 0, 0)) * scale) * cf
	end

	dt = math.min(dt, 0.1)
	local ease, slow = 1 - math.exp(-dt * 10), 1 - math.exp(-dt * 5)
	local now = os.clock() + s.seed
	local world = root.AssemblyLinearVelocity
	local v = root.CFrame:VectorToObjectSpace(world) / scale
	local speed = V(v.X, 0, v.Z).Magnitude
	local glides = model:GetAttribute("Glides") == true
	local airborne = math.abs(v.Y) > 5
	s.accel = s.accel:Lerp((v - s.last) / math.max(dt, 1 / 240), ease)
	s.last = v
	if s.air > 0.5 and not airborne then
		-- Touchdown: the springs take the whole fall.
		local force = clamp(math.abs(s.fall) / 40, 0.2, 1)
		s.height.v -= 9 * force
		s.pitch.v -= 1.6 * force
		RobotAnimator.onStep(model, 1.2 + force * 0.8, root.Position - V(0, RobotBuilder.FootOffset * scale, 0))
	end
	s.fall = if airborne then v.Y else 0
	s.air += ((if airborne then 1 else 0) - s.air) * ease
	s.stride += (clamp(speed / 15, 0, 1.15) - s.stride) * ease

	-- Two half steps keep stiff springs steady at low frame rates.
	local breathe = sin(now * 1.8)
	local crouch = -0.1 - 0.17 * s.stride + (if glides then sin(now * 3) * 0.05 else breathe * 0.03)
	local leanGoal = clamp(v.Z * 0.011 + s.accel.Z * 0.0035, -0.32, 0.26)
	local rollGoal = clamp(-v.X * 0.009 - s.accel.X * 0.003, -0.2, 0.2)
	for _ = 1, 3 do
		pull(s.height, crouch, dt / 3)
		pull(s.pitch, leanGoal, dt / 3)
		pull(s.roll, rollGoal, dt / 3)
		pull(s.twist, 0, dt / 3)
	end
	local bob = clamp(s.height.x, -0.95, 0.25)
	local pitch, roll, twist = clamp(s.pitch.x, -0.6, 0.6), clamp(s.roll.x, -0.4, 0.4), clamp(s.twist.x, -0.5, 0.5)

	local gait = 0
	if glides then
		set("LegR", angles(pitch * 0.25, 0, roll * 0.4), bob * 0.35)
		set("LegL", angles(pitch * 0.25, 0, roll * 0.4), bob * 0.35)
		set("KneeR", CFrame.new())
		set("KneeL", CFrame.new())
	else
		walk(model, s, root, scale, world, speed, dt, near)
		for i, name in { "R", "L" } do
			local foot = s.feet[i]
			local at = root.CFrame:PointToObjectSpace(foot.at) / scale
			-- In the air the legs tuck up under the body.
			at = at:Lerp(V(foot.side, -RobotBuilder.FootOffset + 0.75, 0.45 * foot.side + 0.2), s.air)
			gait += at.Z * foot.side
			local hip, knee = reach(at - V(foot.side, -HIP + bob, 0))
			set("Leg" .. name, hip, bob)
			set("Knee" .. name, knee)
		end
	end
	local swing = clamp(gait * 0.36, -0.7, 0.7)

	set("Torso", angles(pitch, twist * 0.6 + swing * 0.14, roll), bob)
	-- The head counters the body, and glances around when idle.
	local idle = 1 - clamp(speed / 4, 0, 1)
	local glance = sin(now * 0.55) * sin(now * 0.21) * 0.6 * idle
	set("HeadJoint", angles(-pitch * 0.55 + breathe * 0.015, glance - swing * 0.1, -roll * 0.6) + V(-sin(roll) * 1.8, 0, sin(pitch) * 1.8) * scale, bob)

	s.aim += ((if model:GetAttribute("InMatch") == true then 1 else 0) - s.aim) * slow
	local arm = swing * (1 - s.aim * 0.75)
	local shoulderR, elbowR = 0.12 + s.aim * 0.5 - arm, 0.42 + s.aim * 0.42 + math.abs(arm) * 0.3
	local shoulderL, elbowL = 0.05 + s.aim * 0.35 + arm, 0.25 + s.aim * 0.75 + math.abs(arm) * 0.3
	local turn = twist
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
			turn += (windup * 0.35 - slam * 0.75) * (1 - settle)
		elseif t < 0.26 then
			local kick = (1 - t / 0.26) ^ 2
			shoulderR += kick * 0.45
			elbowR += kick * 0.35
		end
	end
	-- Heavy arms lag behind the body's bounce.
	local loose = clamp(s.height.v * 0.05, -0.35, 0.35)
	shoulderR += s.air * 0.3 - pitch * 0.5
	shoulderL += s.air * 0.3 - pitch * 0.5
	local shift = V(-sin(roll) * 0.95, 0, sin(pitch) * 0.95) * scale
	set("ArmR", angles(shoulderR + pitch, turn, 0.06 + s.air * 0.25 - loose * 0.3 + roll) + shift, bob + 2 * sin(roll))
	set("ArmL", angles(shoulderL + pitch, turn, -0.06 - s.air * 0.25 + loose * 0.3 + roll) + shift, bob - 2 * sin(roll))
	set("ElbowR", angles(elbowR - loose, 0, 0))
	set("ElbowL", angles(elbowL - loose, 0, 0))
end

function RobotAnimator.start()
	local robots = workspace:FindFirstChild("Robots")
	ground.FilterDescendantsInstances = if robots then { robots } else {}
	RunService.PreSimulation:Connect(function(dt)
		local camera = workspace.CurrentCamera.CFrame.Position
		for _, model in CollectionService:GetTagged("ForgeRobot") do
			local root = model.PrimaryPart
			local away = if root then (root.Position - camera).Magnitude else FAR
			if away >= FAR or model:GetAttribute("Wrecked") then
				continue
			end
			-- Distant robots move in fewer, larger steps, which nobody can see from there.
			local s = stateOf(model)
			s.skipped += dt
			if away < NEAR or s.skipped > (if away < NEAR * 2 then 1 / 30 else 1 / 12) then
				pose(model, s.skipped, away < NEAR)
				s.skipped = 0
			end
		end
	end)
	CollectionService:GetInstanceRemovedSignal("ForgeRobot"):Connect(function(model)
		states[model] = nil
	end)
end

return RobotAnimator
