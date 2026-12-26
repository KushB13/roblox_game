local Kit = require(script.Parent.Parent.Kit)
local State = require(script.Parent.Parent.Parent.State)
local C = Kit.color

local TOGGLES = {
	{ "firstPerson", "First-person battles", "See the fight through your robot's eyes. Press V to switch at any time." },
	{ "shake", "Camera shake", "Shake the view on heavy hits." },
	{ "sound", "Sound effects", "Footsteps, weapons, impacts and menu sounds." },
	{ "music", "Music", "The island and battle soundtrack." },
	{ "fast", "Fast graphics", "Turns off shadows and blur and thins out effects. Use it if the game feels slow." },
}

return function(page: Frame, _ctx)
	local list = Kit.scroller({ Size = UDim2.fromScale(1, 1), Parent = page }, Kit.list(8))
	local function row(title: string, text: string, height: number): Frame
		local card = Kit.panel({ Size = UDim2.new(1, 0, 0, height), Parent = list }, { Kit.pad(14) })
		Kit.label(title, 17, C.text, { Font = Kit.bold, Size = UDim2.new(1, -220, 0, 22), Parent = card })
		Kit.label(text, 14, C.muted, { Position = UDim2.fromOffset(0, 24), Size = UDim2.new(1, -220, 1, -24), TextYAlignment = Enum.TextYAlignment.Top, Parent = card })
		return card
	end
	return function(p)
		Kit.clear(list)
		for _, t in TOGGLES do
			local on = p.settings[t[1]]
			Kit.button(if on then "On" else "Off", if on then "primary" else "plain", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.fromScale(1, 0.5), Size = UDim2.fromOffset(110, 44), Parent = row(t[2], t[3], 72) }, function()
				State.act("setSetting", { name = t[1], value = not on })
			end)
		end
		local card = row("Look sensitivity", `Mouse speed: {math.floor(p.settings.sensitivity * 100 + 0.5)}%`, 72)
		for i, step in { -0.1, 0.1 } do
			Kit.button(if step < 0 then "-" else "+", "plain", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, (i - 2) * 60, 0.5, 0), Size = UDim2.fromOffset(52, 44), TextSize = 22, Parent = card }, function()
				State.act("setSetting", { name = "sensitivity", value = p.settings.sensitivity + step })
			end)
		end
		Kit.button("Replay", "plain", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.fromScale(1, 0.5), Size = UDim2.fromOffset(110, 44), Parent = row("Tutorial", "Go through the first steps again.", 72) }, function()
			State.act("setSetting", { name = "tutorial", value = 1 })
		end)
		row("Controls: keyboard and mouse", "WASD to move, Space to jump, hold left mouse to attack. Q, E and R use compounds. V changes the camera. M opens this menu in the Forge.", 92)
		row("Controls: gamepad", "Left stick to move, right stick to look, RT to attack. X, Y and B use compounds. D-pad up changes the camera.", 92)
		row("Controls: touch", "Use the on-screen attack and compound buttons. Aim by turning the camera; shots lean toward a nearby target.", 92)
	end
end
