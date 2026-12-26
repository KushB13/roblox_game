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
local RobotMenu = require(script.Parent.UI.RobotMenu)
local Tutorial = require(script.Parent.UI.Tutorial)
local Loading = require(script.Parent.UI.Loading)
local Graphics = require(script.Parent.Graphics)
local Showcase = require(script.Parent.Showcase)
local World = require(script.Parent.World)
local Skins = require(script.Parent.Skins)
local Scenery = require(script.Parent.Scenery)
local Music = require(script.Parent.Music)
local Forge = require(ReplicatedStorage.Shared.MeshForge)

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
playerGui.ScreenOrientation = Enum.ScreenOrientation.LandscapeSensor

Loading()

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
end)

-- Phones get lighter models: fewer sides, no tiny bolts.
Forge.fine = not game:GetService("UserInputService").TouchEnabled
Skins.onDressed = Effects.dressed
Skins.start()
RobotAnimator.start()
CameraController.start()
Effects.start()
CombatController.start()
Showcase.start()
World.start()
Scenery.start()
Menu.start()
Hud.start()
RobotMenu.start()
Tutorial.start()
Graphics.start()
Music.menuOpen = Menu.isOpen
Music.start()
RobotAnimator.onStep = Effects.step
CombatController.menuOpen = Menu.isOpen
CameraController.onFoot()

local function rootPart(): BasePart?
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- Robots are assigned as characters by the server, so point the camera at them ourselves.
local function follow(character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10)
	if humanoid and player.Character == character then
		workspace.CurrentCamera.CameraSubject = humanoid
		if not Showcase.active then
			workspace.CurrentCamera.CameraType = Enum.CameraType.Custom
		end
		if State.mode ~= "avatar" then
			CameraController.set(CameraController.firstPerson) -- zoom limits depend on the robot's size
		end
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
		if profile.daily.lastDay < workspace:GetServerTimeNow() // 86400 then
			State.notify("Your daily reward is waiting in the Menu.", true)
		end
	end
end
function handlers.notice(text)
	State.notify(text, true)
end
function handlers.openPage(page)
	Menu.open(page)
end

-- The player's body changed: on foot, driving in the hub, or in a battle.
function handlers.mode(info)
	State.mode = info.mode
	if info.mode ~= "battle" then
		Menu.close()
		RobotMenu.close()
		if info.mode == "avatar" then
			CameraController.onFoot()
		else
			CameraController.set(State.profile ~= nil and State.profile.settings.firstPerson)
		end
	end
	State.changed()
end
function handlers.robotMenu()
	RobotMenu.open()
end

function handlers.matchStart(info)
	Menu.close()
	RobotMenu.close()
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
	for _, e in events do
		if e.t == "hit" and not e.dot then
			World.cheer(0.8)
		end
	end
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
	World.cheer(8)
	Music.sting(if result.outcome == "win" then "win" else "loss")
	Hud.finish(result)
end
function handlers.returnToHub()
	State.battle = nil
	Hud.close()
	Effects.clear()
	State.changed()
end

(Net.get("Push") :: RemoteEvent).OnClientEvent:Connect(function(kind, data)
	local handler = handlers[kind]
	if handler then
		handler(data)
	end
end)
