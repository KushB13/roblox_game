-- Client entry point: starts every controller and routes messages from the server.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")

local Net = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Net"))
local State = require(script.Parent.State)
local RobotAnimator = require(script.Parent.RobotAnimator)
local CameraController = require(script.Parent.CameraController)
local Effects = require(script.Parent.Effects)
local CombatController = require(script.Parent.CombatController)
local Menu = require(script.Parent.UI.Menu)
local Hud = require(script.Parent.UI.Hud)

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
playerGui.ScreenOrientation = Enum.ScreenOrientation.LandscapeSensor

-- Resetting would destroy the robot mid-battle; Forfeit covers that need. SetCore can fail
-- while the core scripts are still loading, so keep trying for a while.
task.spawn(function()
	for _ = 1, 20 do
		if pcall(function()
			StarterGui:SetCore("ResetButtonCallback", false)
		end) then
			return
		end
		task.wait(0.5)
	end
end)
pcall(function()
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.EmotesMenu, false)
end)

RobotAnimator.start()
CameraController.start()
Effects.start()
CombatController.start()
Menu.start()
Hud.start()
CombatController.menuOpen = Menu.isOpen
CameraController.set(false)

local function rootPart(): BasePart?
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- Robots are assigned as characters by the server, so point the camera at them ourselves.
local function follow(character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10)
	if humanoid and player.Character == character then
		workspace.CurrentCamera.CameraSubject = humanoid
		workspace.CurrentCamera.CameraType = Enum.CameraType.Custom
	end
end
player.CharacterAdded:Connect(follow)
if player.Character then
	task.spawn(follow, player.Character)
end

local handlers = {}

function handlers.profile(profile)
	local first = State.profile == nil
	State.profile = profile
	State.changed()
	if first then
		Menu.open("Play")
	end
end
function handlers.notice(text)
	State.notify(text, true)
end
function handlers.openPage(page)
	Menu.open(page)
end

function handlers.matchStart(info)
	Menu.close()
	State.queued = false
	State.battle = info
	State.changed()
	CombatController.begin()
	CameraController.set(State.profile.settings.firstPerson)
	Hud.begin(info)
end
function handlers.fight()
	if State.battle then
		State.battle.live = true
		Hud.fight()
	end
end
function handlers.hud(data)
	if State.battle then
		State.battle.hud = data
		Hud.update(data)
	end
end
function handlers.fx(events)
	Effects.play(events)
end
function handlers.impulse(velocity)
	local root = rootPart()
	if root then
		root.AssemblyLinearVelocity += velocity
		-- Leave the ground, or walking friction would swallow the push.
		local humanoid = (player.Character :: Model):FindFirstChildOfClass("Humanoid")
		if humanoid and velocity.Magnitude > 25 then
			humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
		end
	end
end
function handlers.teleport(cf)
	local root = rootPart()
	if root then
		(player.Character :: Model):PivotTo(cf)
		root.AssemblyLinearVelocity = Vector3.zero
		local camera = workspace.CurrentCamera
		camera.CFrame = CFrame.lookAt(camera.CFrame.Position, camera.CFrame.Position + cf.LookVector)
	end
end
function handlers.matchEnd(result)
	if State.battle then
		State.battle.live = false
	end
	CombatController.stop()
	Hud.finish(result)
end
function handlers.returnToHub()
	State.battle = nil
	Hud.close()
	Effects.clear()
	CameraController.set(false)
	State.changed()
	Menu.open("Play")
end

(Net.get("Push") :: RemoteEvent).OnClientEvent:Connect(function(kind, data)
	local handler = handlers[kind]
	if handler then
		handler(data)
	end
end)
