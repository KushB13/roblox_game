-- Hero camera: frames the player's own robot in its hangar while a menu is open beside it.
-- Dragging turns the robot on its turntable (on this screen only).
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Showcase = { active = false }

local model: Model? = nil
local home = CFrame.new()
local spin, spinSpeed, free = 0, 0, 0.5
local blend = 0

-- The player's robot standing in its hangar, if it is there.
function Showcase.robot(): Model?
	for _, robot in CollectionService:GetTagged("ForgeRobot") do
		if robot:GetAttribute("OwnerId") == Players.LocalPlayer.UserId and robot.PrimaryPart then
			return robot
		end
	end
	return nil
end

-- freeFraction: how much of the screen, from the left, is not covered by the menu.
function Showcase.open(freeFraction: number): boolean
	local robot = Showcase.robot()
	if not robot then
		return false
	end
	free = freeFraction
	if not Showcase.active then
		model, home = robot, (robot.PrimaryPart :: BasePart).CFrame
		spin, spinSpeed, blend = 0, 0, 0
		Showcase.active = true
		workspace.CurrentCamera.CameraType = Enum.CameraType.Scriptable
	end
	return true
end

function Showcase.drag(pixels: number)
	spin += pixels * 0.012
	spinSpeed = pixels * 0.35
end

function Showcase.close()
	if not Showcase.active then
		return
	end
	Showcase.active = false
	if model and model.PrimaryPart then
		model.PrimaryPart.CFrame = home
	end
	model = nil
	local camera = workspace.CurrentCamera
	camera.CameraType = Enum.CameraType.Custom
	camera.FieldOfView = 70
end

function Showcase.start()
	RunService:BindToRenderStep("ForgeShowcase", Enum.RenderPriority.Camera.Value + 2, function(dt)
		if not Showcase.active then
			return
		end
		local root = model and model.PrimaryPart
		if not root then
			Showcase.close()
			return
		end
		spin += spinSpeed * dt
		spinSpeed *= math.exp(-dt * 4)
		root.CFrame = home * CFrame.Angles(0, spin, 0)

		local camera = workspace.CurrentCamera
		local view = camera.ViewportSize
		local scale = (model :: Model):GetAttribute("Scale") or 1
		local fov, distance = 38, 19.5 * scale
		-- Slide the camera sideways so the robot sits in the middle of the uncovered area.
		local halfWidth = math.tan(math.rad(fov / 2)) * distance * view.X / math.max(view.Y, 1)
		local drift = math.sin(os.clock() * 0.35) * 0.05
		local middle = home * CFrame.new(0, 0.1 * scale, 0)
		local eye = middle * CFrame.Angles(0, 0.32 + drift, 0) * CFrame.new(0, 1.2 * scale, -distance)
		local goal = CFrame.lookAt(eye.Position, middle.Position) * CFrame.new((1 - free) * halfWidth, 0, 0)
		blend = math.min(1, blend + dt * 1.6)
		local ease = 1 - math.exp(-dt * (4 + blend * 10))
		camera.CFrame = if blend >= 1 then goal else camera.CFrame:Lerp(goal, ease)
		camera.FieldOfView += (fov - camera.FieldOfView) * ease
	end)
end

return Showcase
