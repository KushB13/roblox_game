--[[
	First person (through the robot's eyes) and third person.
	Built on Roblox's own camera, so mouse, touch and gamepad look all keep working.
]]
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local RobotBuilder = require(game:GetService("ReplicatedStorage").Shared.RobotBuilder)
local RobotAnimator = require(script.Parent.RobotAnimator)
local State = require(script.Parent.State)

local player = Players.LocalPlayer
local CameraController = { firstPerson = false, onChanged = function() end }

local shake = 0
local kick, kickSpeed = 0, 0 -- a spring that throws the view up when a weapon fires
local applied = CFrame.new() -- what shaking added last frame
-- Roblox's camera already sits 2 studs above the root for this rig type.
local HEAD = 2

local function scaleOf(character: Model?): number
	return character and character:GetAttribute("Scale") or 1
end

function CameraController.shake(amount: number)
	if State.profile and State.profile.settings.shake then
		shake = math.min(shake + amount, 1)
	end
end

-- Recoil: the view jumps and settles.
function CameraController.kick(amount: number)
	if State.profile and State.profile.settings.shake then
		kickSpeed += amount
	end
end

-- Limits for walking around as a normal avatar.
function CameraController.onFoot()
	CameraController.firstPerson = false
	player.CameraMode = Enum.CameraMode.Classic
	player.CameraMaxZoomDistance = 60
	player.CameraMinZoomDistance = 14
	task.delay(0.1, function()
		if State.mode == "avatar" then
			player.CameraMinZoomDistance = 0.5
		end
	end)
	CameraController.onChanged(false)
end

function CameraController.set(firstPerson: boolean)
	local scale = scaleOf(player.Character)
	CameraController.firstPerson = firstPerson
	if firstPerson then
		player.CameraMode = Enum.CameraMode.LockFirstPerson
	else
		player.CameraMode = Enum.CameraMode.Classic
		player.CameraMaxZoomDistance = 26 * scale
		-- Raising the minimum pulls the camera back out; then allow zooming again.
		player.CameraMinZoomDistance = 15 * scale
		task.delay(0.1, function()
			if not CameraController.firstPerson and State.mode ~= "avatar" then
				player.CameraMinZoomDistance = 8 * scale
			end
		end)
	end
	if firstPerson then
		player.CameraMinZoomDistance = 0.5
	end
	CameraController.onChanged(firstPerson)
end

function CameraController.toggle()
	if State.mode == "avatar" then
		return
	end
	CameraController.set(not CameraController.firstPerson)
	if State.profile then
		State.profile.settings.firstPerson = CameraController.firstPerson
		task.spawn(State.act, "setSetting", { name = "firstPerson", value = CameraController.firstPerson })
	end
end

function CameraController.start()
	-- Roblox aims from the camera's current direction, so take last frame's shake out first.
	RunService:BindToRenderStep("ForgeSteady", Enum.RenderPriority.Camera.Value - 1, function()
		local camera = workspace.CurrentCamera
		if applied ~= CFrame.identity and camera.CameraType ~= Enum.CameraType.Scriptable then
			camera.CFrame *= applied:Inverse()
		end
		applied = CFrame.identity
	end)
	RunService:BindToRenderStep("ForgeCamera", Enum.RenderPriority.Camera.Value + 1, function(dt)
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not humanoid then
			return
		end
		shake = math.max(0, shake - dt * 1.9)
		dt = math.min(dt, 1 / 30)
		kickSpeed += (-kick * 260 - kickSpeed * 24) * dt
		kick += kickSpeed * dt
		-- Smooth noise reads as weight; random jumps read as a glitch.
		local force, now = shake * shake, os.clock() * 19
		local function wave(seed: number): number
			return math.noise(now, seed) * force
		end
		local camera = workspace.CurrentCamera
		if camera.CameraType ~= Enum.CameraType.Scriptable then
			applied = CFrame.Angles(wave(1) * 0.09 + kick, wave(7) * 0.09, wave(13) * 0.14)
			camera.CFrame *= applied
		end
		local jitter = Vector3.new(wave(19), wave(23), 0) * 1.1
		if State.mode == "avatar" then
			humanoid.CameraOffset = jitter
			return
		end
		local scale = scaleOf(character)
		humanoid.CameraOffset = (if CameraController.firstPerson then Vector3.new(0, RobotBuilder.EyeHeight * scale - HEAD, -0.5 * scale) else Vector3.new(0, 3.5 * scale - HEAD, 0)) + jitter
		if CameraController.firstPerson then
			humanoid.CameraOffset += Vector3.new(0, RobotAnimator.bounce(character :: Model) * 0.45 * scale, 0)
		end

		if CameraController.firstPerson then
			-- Keep the robot's own arms and weapon in view.
			for _, part in character:GetChildren() do
				if part:IsA("BasePart") then
					local slot = part:GetAttribute("Slot")
					if slot == "Arms" or slot == "Weapon" then
						part.LocalTransparencyModifier = 0
					end
				end
			end
		end
	end)
	State.onChange(function()
		if State.profile then
			UserInputService.MouseDeltaSensitivity = State.profile.settings.sensitivity
		end
	end)
end

return CameraController
