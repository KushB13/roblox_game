--[[
	First person (through the robot's eyes) and third person.
	Built on Roblox's own camera, so mouse, touch and gamepad look all keep working.
]]
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local RobotBuilder = require(game:GetService("ReplicatedStorage").Shared.RobotBuilder)
local State = require(script.Parent.State)

local player = Players.LocalPlayer
local CameraController = { firstPerson = false, onChanged = function() end }

local shake = 0
-- Roblox's camera already sits 2 studs above the root for this rig type.
local EYES = Vector3.new(0, RobotBuilder.EyeHeight - 2, -0.5)

function CameraController.shake(amount: number)
	if State.profile and State.profile.settings.shake then
		shake = math.min(shake + amount, 1)
	end
end

function CameraController.set(firstPerson: boolean)
	CameraController.firstPerson = firstPerson
	if firstPerson then
		player.CameraMode = Enum.CameraMode.LockFirstPerson
	else
		player.CameraMode = Enum.CameraMode.Classic
		player.CameraMaxZoomDistance = 26
		-- Raising the minimum pulls the camera back out; then allow zooming again.
		player.CameraMinZoomDistance = 14
		task.delay(0.1, function()
			if not CameraController.firstPerson then
				player.CameraMinZoomDistance = 8
			end
		end)
	end
	if firstPerson then
		player.CameraMinZoomDistance = 0.5
	end
	CameraController.onChanged(firstPerson)
end

function CameraController.toggle()
	CameraController.set(not CameraController.firstPerson)
	if State.profile then
		State.profile.settings.firstPerson = CameraController.firstPerson
		task.spawn(State.act, "setSetting", { name = "firstPerson", value = CameraController.firstPerson })
	end
end

function CameraController.start()
	RunService:BindToRenderStep("ForgeCamera", Enum.RenderPriority.Camera.Value + 1, function(dt)
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not humanoid then
			return
		end
		shake = math.max(0, shake - dt * 2.6)
		local jitter = Vector3.new(math.random() - 0.5, math.random() - 0.5, 0) * shake * shake * 1.4
		humanoid.CameraOffset = (if CameraController.firstPerson then EYES else Vector3.new(0, 1.5, 0)) + jitter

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
