--[[
	Guided first steps. A small card tells you one thing to do; doing it moves on to the next.
	The step number is saved with your profile, so leaving half-way picks up where you stopped.
]]
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Kit = require(script.Parent.Kit)
local Menu = require(script.Parent.Menu)
local RobotMenu = require(script.Parent.RobotMenu)
local State = require(script.Parent.Parent.State)
local Sounds = require(script.Parent.Parent.Sounds)
local C = Kit.color

local Tutorial = {}

local function upgradesBought(): number
	return State.profile.stats.upgradesBought
end

local touch = UserInputService.TouchEnabled

-- done(memory) answers "has the player just done this?". memory is empty at the start of each step.
local STEPS = {
	{ title = "Meet your robot", text = "Follow the arrow to your hangar and press the giant robot.", done = function()
		return RobotMenu.opened or State.mode ~= "avatar"
	end },
	{ title = "Climb in", text = "Press your robot, then choose Play as robot.", done = function()
		return State.mode ~= "avatar"
	end },
	{ title = "Take it for a walk", text = if touch then "Use the left thumbstick. Knock over some crates. Camera switches the view." else "Use WASD. Knock over some crates. V switches the view.", progress = function(memory)
		local character = Players.LocalPlayer.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root and State.mode == "robot" then
			local at = Vector3.new(root.Position.X, 0, root.Position.Z)
			local moved = if memory.at then (at - memory.at).Magnitude else 0
			memory.at = at
			memory.far = (memory.far or 0) + (if moved < 20 then moved else 0)
		end
		return (memory.far or 0) / 90
	end },
	{ title = "Start a practice battle", text = "Open the Menu and choose Practice. You fight a computer pilot, so there is nothing to lose.", done = function()
		return State.battle ~= nil
	end },
	{ title = "Land three hits", text = if touch then "Get close and hold the weapon button. The other buttons are your compounds." else "Get close, aim, and hold the left mouse button. Q, E and R use compounds once you have some.", progress = function()
		local hud = State.battle and State.battle.hud
		return if hud then hud.hits / 3 else 0
	end },
	{ title = "Finish the fight", text = "Bring its health to zero before time runs out. Keep moving, and use walls to block shots.", done = function()
		return State.battle == nil
	end },
	{ title = "Make it stronger", text = "You earned Scrap. Press your robot, choose Improve robot, open Upgrades and buy one.", done = function(memory)
		memory.had = memory.had or upgradesBought()
		return upgradesBought() > memory.had
	end },
	{ title = "Look at the elements", text = "Your hits unlock elements, and two elements make a compound. Open the Element Lab in the Menu.", done = function()
		return Menu.page() == "Elements" or Menu.page() == "Crafting"
	end },
}
Tutorial.steps = STEPS

function Tutorial.start()
	local gui = Kit.screen("ForgeTutorial", 7)
	local card = Kit.panel({ Name = "Tutorial", Position = UDim2.fromOffset(16, 92), Size = UDim2.fromOffset(318, 164), BackgroundTransparency = 0.06, Visible = false, Parent = gui }, { Kit.pad(14) })
	Kit.hazard({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.fromOffset(72, 6), Parent = card })
	local count = Kit.label("", 14, C.forge, { Font = Kit.bold, Size = UDim2.new(1, -80, 0, 16), Parent = card })
	local title = Kit.label("", 22, C.text, { Font = Kit.heading, Position = UDim2.fromOffset(0, 20), Size = UDim2.new(1, 0, 0, 28), Parent = card })
	local text = Kit.label("", 15, C.muted, { Position = UDim2.fromOffset(0, 50), Size = UDim2.new(1, 0, 0, 56), TextYAlignment = Enum.TextYAlignment.Top, Parent = card })
	local _, setBar = Kit.bar(C.forge, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, -8), Size = UDim2.new(1, -92, 0, 10), Parent = card })
	Kit.button("Skip", "plain", { AnchorPoint = Vector2.new(1, 1), Position = UDim2.fromScale(1, 1), Size = UDim2.fromOffset(78, 30), TextSize = 14, Parent = card }, function()
		Tutorial.set(0)
	end)

	local step, shown, memory = 0, 0, {}

	-- Shows a step now and saves it in the background. 0 ends the tutorial.
	function Tutorial.set(n: number)
		step, memory = n, {}
		if State.profile then
			State.profile.settings.tutorial = n
			task.spawn(function()
				for _ = 1, 5 do
					if State.act("setSetting", { name = "tutorial", value = n }) or step ~= n then
						return
					end
					task.wait(1)
				end
			end)
		end
	end

	local clock = 0
	RunService.Heartbeat:Connect(function(dt)
		clock += dt
		if clock < 0.1 or not State.profile then
			return
		end
		clock = 0
		local saved = State.profile.settings.tutorial
		if saved ~= step and (saved == 1 or step == 0) then
			step, memory = saved, {} -- first load, or "Replay" in the settings
			if saved == 1 then
				RobotMenu.opened = false
			end
		end
		local def = STEPS[step]
		card.Visible = def ~= nil and not Menu.isOpen()
		if not def then
			shown = step
			return
		end
		if shown ~= step then
			shown = step
			count.Text = `STEP {step} OF {#STEPS}`
			title.Text, text.Text = def.title, def.text
		end
		local fraction = if def.progress then def.progress(memory) elseif def.done(memory) then 1 else 0
		setBar(if def.progress then fraction else (step - 1) / #STEPS)
		if fraction >= 1 then
			Sounds.play("power")
			if step == #STEPS then
				State.notify("Tutorial finished. The Rulebook in the menu has all the details.", true)
				Tutorial.set(0)
			else
				Tutorial.set(step + 1)
			end
		end
	end)
end

return Tutorial
