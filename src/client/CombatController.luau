-- Reads input during a battle and tells the server "slot N, aimed here".
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Net = require(ReplicatedStorage.Shared.Net)
local Parts = require(ReplicatedStorage.Shared.Parts)
local State = require(script.Parent.State)
local CameraController = require(script.Parent.CameraController)
local RobotAnimator = require(script.Parent.RobotAnimator)
local Effects = require(script.Parent.Effects)

local player = Players.LocalPlayer
local CombatController = { hud = nil :: any, menuOpen = function() return false end }

local firing = false
local nextSwing = 0
local faceUntil = 0
local usingGamepad = false

local KEYS = {
	[Enum.KeyCode.Q] = 1, [Enum.KeyCode.E] = 2, [Enum.KeyCode.R] = 3,
	[Enum.KeyCode.One] = 1, [Enum.KeyCode.Two] = 2, [Enum.KeyCode.Three] = 3,
	[Enum.KeyCode.ButtonX] = 1, [Enum.KeyCode.ButtonY] = 2, [Enum.KeyCode.ButtonB] = 3,
}

local function aimPoint(): Vector3
	local camera = workspace.CurrentCamera
	local screen = camera.ViewportSize / 2
	local centred = CameraController.firstPerson or usingGamepad or UserInputService.TouchEnabled
	if not centred then
		local mouse = UserInputService:GetMouseLocation()
		screen = Vector2.new(mouse.X, mouse.Y)
	end
	local ray = camera:ViewportPointToRay(screen.X, screen.Y)
	local origin, direction = ray.Origin, ray.Direction.Unit

	-- Gentle aim assist: a ray that nearly touches the enemy snaps to them. Wider without a mouse.
	local foe = State.battle and Effects.modelOf(State.battle.foeId)
	local foeRoot = foe and foe:FindFirstChild("HumanoidRootPart") :: BasePart?
	if foeRoot and not (foe :: Model):GetAttribute("Cloaked") then
		local to = foeRoot.Position - origin
		local along = to:Dot(direction)
		if along > 0 then
			local miss = (to - direction * along).Magnitude
			local tolerance = if usingGamepad or UserInputService.TouchEnabled then 3 + along * 0.13 else 2.6
			if miss < tolerance then
				return foeRoot.Position + Vector3.new(0, 0.5, 0)
			end
		end
	end

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { player.Character :: Instance }
	local hit = workspace:Raycast(origin, direction * 300, params)
	return if hit then hit.Position else origin + direction * 200
end

function CombatController.use(slot: number)
	if not State.battle or not State.battle.live or CombatController.menuOpen() then
		return
	end
	local aim = aimPoint()
	faceUntil = os.clock() + 0.45
	CombatController.lastAim = aim;
	(Net.get("Cast") :: RemoteEvent):FireServer(slot, aim)
	if slot == 0 then
		RobotAnimator.attack(player.UserId, State.battle.weaponKind)
	end
end

function CombatController.setFiring(on: boolean)
	firing = on
end

function CombatController.begin()
	local weapon = Parts.byId[State.profile.equipped.Weapon].weapon
	State.battle.weaponKind = weapon.kind
	State.battle.weaponCooldown = weapon.cooldown
end

function CombatController.stop()
	firing = false
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.AutoRotate = true
	end
end

function CombatController.start()
	UserInputService.InputBegan:Connect(function(input, processed)
		if input.UserInputType == Enum.UserInputType.Gamepad1 then
			usingGamepad = true
		elseif input.UserInputType == Enum.UserInputType.Keyboard or input.UserInputType == Enum.UserInputType.MouseButton1 then
			usingGamepad = false
		end
		if processed then
			return
		end
		if input.KeyCode == Enum.KeyCode.V or input.KeyCode == Enum.KeyCode.DPadUp then
			CameraController.toggle()
		elseif not State.battle then
			return
		elseif KEYS[input.KeyCode] then
			CombatController.use(KEYS[input.KeyCode])
		elseif input.UserInputType == Enum.UserInputType.MouseButton1 or input.KeyCode == Enum.KeyCode.ButtonR2 then
			firing = true
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.KeyCode == Enum.KeyCode.ButtonR2 then
			firing = false
		end
	end)

	RunService.RenderStepped:Connect(function()
		local battle = State.battle
		if not battle or not battle.live then
			return
		end
		local now = os.clock()
		if firing and now >= nextSwing then
			-- The server owns the real cooldown; this only avoids spamming it.
			local wait = if battle.hud then battle.hud.cooldowns[1] else 0
			if wait <= 0.12 then
				nextSwing = now + math.max(0.12, battle.weaponCooldown * 0.7)
				CombatController.use(0)
			end
		end
		-- In third person, turn the robot toward its target while attacking.
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if root and humanoid then
			local turning = not CameraController.firstPerson and now < faceUntil and CombatController.lastAim ~= nil
			humanoid.AutoRotate = not turning
			if turning then
				local aim = CombatController.lastAim
				local flat = Vector3.new(aim.X, root.Position.Y, aim.Z)
				if (flat - root.Position).Magnitude > 1 then
					root.CFrame = root.CFrame:Lerp(CFrame.lookAt(root.Position, flat), 0.35)
				end
			end
		end
	end)
end

return CombatController
