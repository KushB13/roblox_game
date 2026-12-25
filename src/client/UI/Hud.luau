-- Battle HUD: health, energy, compounds, cooldowns, opponent, timer, countdown and results.
local UserInputService = game:GetService("UserInputService")
local Shared = game:GetService("ReplicatedStorage").Shared
local Compounds = require(Shared.Compounds)
local Parts = require(Shared.Parts)
local ElementProgress = require(Shared.ElementProgress)
local Kit = require(script.Parent.Kit)
local State = require(script.Parent.Parent.State)
local Sounds = require(script.Parent.Parent.Sounds)
local Effects = require(script.Parent.Parent.Effects)
local CameraController = require(script.Parent.Parent.CameraController)
local CombatController = require(script.Parent.Parent.CombatController)
local C = Kit.color

local STATUS_NAMES = {
	burn = "Burning", corrode = "Corroded", slow = "Slowed", root = "Rooted", jam = "Jammed", stagger = "Staggered", blind = "Blinded", mark = "Marked",
	shield = "Shield", haste = "Haste", regen = "Repairing", reflect = "Reflect", guard = "Guard", amp = "Overcharged", cloak = "Cloaked",
}
local BAD = { burn = true, corrode = true, slow = true, root = true, jam = true, stagger = true, blind = true, mark = true }

local Hud = {}

function Hud.start()
	local gui, onResize = Kit.screen("ForgeHud", 5)
	gui.Enabled = false
	local make = Kit.make

	---------------------------------------------------------------- vision overlays
	local blind = make("Frame", { BackgroundColor3 = Color3.fromRGB(6, 6, 10), BackgroundTransparency = 1, Size = UDim2.fromScale(2, 2), ZIndex = 0, Parent = gui })
	local hurt = make("Frame", { BackgroundColor3 = C.bad, BackgroundTransparency = 1, Size = UDim2.fromScale(2, 2), ZIndex = 0, Parent = gui })

	-- Cockpit brackets, shown only in first person
	local cockpit = make("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Visible = false, Parent = gui })
	for i = 0, 3 do
		local right, bottom = i % 2, i // 2
		local corner = make("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(right, bottom), Position = UDim2.new(right, if right == 1 then -26 else 26, bottom, if bottom == 1 then -26 else 26), Size = UDim2.fromOffset(110, 80), Parent = cockpit })
		make("Frame", { BackgroundColor3 = C.energy, BackgroundTransparency = 0.45, AnchorPoint = Vector2.new(0, bottom), Position = UDim2.fromScale(0, bottom), Size = UDim2.new(1, 0, 0, 3), Parent = corner })
		make("Frame", { BackgroundColor3 = C.energy, BackgroundTransparency = 0.45, AnchorPoint = Vector2.new(right, 0), Position = UDim2.fromScale(right, 0), Size = UDim2.new(0, 3, 1, 0), Parent = corner })
	end

	-- Crosshair and hit marker
	local cross = make("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(26, 26), Parent = gui })
	for _, r in { 0, 90 } do
		make("Frame", { BackgroundColor3 = C.text, BackgroundTransparency = 0.2, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(14, 2), Rotation = r, Parent = cross })
	end
	local marker = make("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(34, 34), Visible = false, Parent = gui })
	for _, r in { 45, -45 } do
		make("Frame", { BackgroundColor3 = C.forge, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(34, 3), Rotation = r, Parent = marker })
	end

	---------------------------------------------------------------- top: both robots and the clock
	local top = make("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 14), Size = UDim2.fromOffset(860, 96), Parent = gui })
	local function fighterPanel(side: number, tint: Color3)
		local align = if side == 0 then Enum.TextXAlignment.Left else Enum.TextXAlignment.Right
		local frame = make("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(side, 0), Position = UDim2.fromScale(side, 0), Size = UDim2.new(0.5, -62, 1, 0), Parent = top })
		local name = Kit.label("", 16, C.text, { Font = Kit.bold, TextXAlignment = align, TextStrokeTransparency = 0.6, Parent = frame })
		local _, set = Kit.bar(tint, { Position = UDim2.fromOffset(0, 26), Size = UDim2.new(1, 0, 0, 26), Parent = frame })
		local status = Kit.label("", 14, C.muted, { Position = UDim2.fromOffset(0, 54), TextXAlignment = align, TextStrokeTransparency = 0.6, RichText = true, Parent = frame })
		return name, set, status
	end
	local myName, setHp, myStatus = fighterPanel(0, C.good)
	local foeName, setFoe, foeStatus = fighterPanel(1, C.bad)
	local clockBox = Kit.panel({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromOffset(100, 54), Parent = top })
	local clock = Kit.label("", 26, C.text, { Font = Kit.bold, Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, Parent = clockBox })
	local hits = Kit.label("", 14, C.forge, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 56), Size = UDim2.fromOffset(120, 22), Font = Kit.bold, TextXAlignment = Enum.TextXAlignment.Center, TextStrokeTransparency = 0.6, Parent = top })

	---------------------------------------------------------------- bottom: energy, weapon and compounds
	local touch = UserInputService.TouchEnabled
	local dock = make("Frame", { BackgroundTransparency = 1, Parent = gui })
	local energyBar, setEnergy = Kit.bar(C.energy, { Size = UDim2.new(1, 0, 0, 20), Parent = dock })
	energyBar.Name = "Energy"
	local slots = {}
	local keys = { [0] = "Hold click", "Q", "E", "R" }
	for slot = 0, 3 do
		local button = Kit.button("", "plain", { Size = UDim2.fromOffset(if touch then 92 else 122, if touch then 76 else 66), BackgroundTransparency = 0.1, ClipsDescendants = true, Parent = dock })
		local name = Kit.label("", 14, C.text, { Font = Kit.bold, Position = UDim2.fromOffset(4, 4), Size = UDim2.new(1, -8, 1, -26), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 3, Parent = button })
		local note = Kit.label("", 14, C.muted, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, -3), Size = UDim2.new(1, 0, 0, 18), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 3, Parent = button })
		local cover = make("Frame", { BackgroundColor3 = C.ink, BackgroundTransparency = 0.25, AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0), ZIndex = 2, Parent = button })
		slots[slot] = { button = button, name = name, note = note, cover = cover, stroke = button:FindFirstChildOfClass("UIStroke") }
		if slot == 0 then
			button.InputBegan:Connect(function(input)
				if input.UserInputType == Enum.UserInputType.Touch then
					CombatController.setFiring(true)
				end
			end)
			button.InputEnded:Connect(function(input)
				if input.UserInputType == Enum.UserInputType.Touch then
					CombatController.setFiring(false)
				end
			end)
		else
			button.Activated:Connect(function()
				CombatController.use(slot)
			end)
		end
	end
	local viewButton = Kit.button("Camera", "plain", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 60), Size = UDim2.fromOffset(100, 40), TextSize = 14, BackgroundTransparency = 0.2, Parent = gui }, CameraController.toggle)
	viewButton.Visible = touch
	local quit = Kit.button("Forfeit", "plain", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 14), Size = UDim2.fromOffset(100, 40), TextSize = 14, BackgroundTransparency = 0.2, Parent = gui })
	local quitArmed = 0
	quit.Activated:Connect(function()
		-- Two taps, so nobody quits by accident.
		if os.clock() - quitArmed < 3 then
			State.act("forfeit")
		else
			quitArmed = os.clock()
			quit.Text = "Tap again"
			task.delay(3, function()
				quit.Text = "Forfeit"
			end)
		end
	end)

	if touch then
		-- Thumb arc to the left of the jump button.
		dock.AnchorPoint, dock.Position, dock.Size = Vector2.new(1, 1), UDim2.new(1, -150, 1, -16), UDim2.fromOffset(300, 200)
		energyBar.Position = UDim2.fromOffset(0, 0)
		slots[1].button.Position = UDim2.fromOffset(0, 116)
		slots[2].button.Position = UDim2.fromOffset(100, 116)
		slots[3].button.Position = UDim2.fromOffset(200, 116)
		slots[0].button.Position = UDim2.fromOffset(200, 30)
	else
		dock.AnchorPoint, dock.Position, dock.Size = Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -18), UDim2.fromOffset(518, 96)
		for slot = 0, 3 do
			slots[slot].button.Position = UDim2.fromOffset(slot * 132, 28)
		end
	end
	onResize(function(view: Vector2)
		top.Size = UDim2.fromOffset(math.min(860, view.X - 260), 96)
	end)

	---------------------------------------------------------------- big text and results
	local big = Kit.label("", 64, C.text, { Font = Kit.heading, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.34), Size = UDim2.new(1, 0, 0, 90), TextXAlignment = Enum.TextXAlignment.Center, TextStrokeTransparency = 0.4, ZIndex = 6, Parent = gui })
	local small = Kit.label("", 20, C.text, { Font = Kit.bold, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.34, 62), Size = UDim2.new(1, 0, 0, 30), TextXAlignment = Enum.TextXAlignment.Center, TextStrokeTransparency = 0.4, ZIndex = 6, Parent = gui })
	local results = make("TextButton", { Text = "", AutoButtonColor = false, Modal = true, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.52), Size = UDim2.fromOffset(500, 400), BackgroundColor3 = C.ink, BackgroundTransparency = 0.05, Visible = false, ZIndex = 8, Parent = gui }, { Kit.corner(12), Kit.stroke(C.line), Kit.pad(22) })
	local resultBody = make("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 8, Parent = results }, { Kit.list(8) })

	---------------------------------------------------------------- state updates

	function Hud.begin(info)
		gui.Enabled = true
		results.Visible = false
		quit.Visible, dock.Visible = true, true
		cross.Visible = CameraController.firstPerson or touch
		blind.BackgroundTransparency = 1
		myName.Text = "You"
		foeName.Text = `{info.foeName}  Lv {info.foeLevel}, power {info.foePower}`
		setHp(1)
		setFoe(1)
		setEnergy(1)
		myStatus.Text, foeStatus.Text, hits.Text = "", "", ""
		clock.Text = tostring(info.duration)
		slots[0].name.Text = Parts.byId[State.profile.equipped.Weapon].name
		slots[0].note.Text = if touch then "Hold" else keys[0]
		for slot = 1, 3 do
			local compound = Compounds.byId[info.loadout[slot]]
			local s = slots[slot]
			s.button.Visible = compound ~= nil
			s.compound = compound
			if compound then
				s.name.Text = compound.name
				local look = Effects.lookOf(compound.id)
				s.button.BackgroundColor3 = look.a:Lerp(C.panel, 0.65)
				s.stroke.Color = look.a
			end
		end
		big.Text, small.Text = info.arena, if info.practice then `Practice battle against {info.foeName}` else `Battle against {info.foeName}`
		task.spawn(function()
			task.wait(1)
			for n = info.countdown - 1, 1, -1 do
				if State.battle ~= info or info.live then
					return
				end
				big.Text = tostring(n)
				Sounds.play("click")
				task.wait(1)
			end
		end)
	end

	function Hud.fight()
		big.Text, small.Text = "FIGHT", ""
		Sounds.play("good", 0.7)
		task.delay(0.9, function()
			if big.Text == "FIGHT" then
				big.Text = ""
			end
		end)
	end

	local function statusLine(list): string
		local bits = {}
		for name in list do
			table.insert(bits, `<font color="{if BAD[name] then "#ff8c7a" else "#8ce6a2"}">{STATUS_NAMES[name] or name}</font>`)
		end
		table.sort(bits)
		return table.concat(bits, "   ")
	end

	function Hud.update(h)
		setHp(h.hp / h.maxHp, `{math.ceil(h.hp)} / {h.maxHp}`)
		setFoe(h.foeHp / h.foeMaxHp, `{math.ceil(h.foeHp)} / {h.foeMaxHp}`)
		setEnergy(h.energy / h.maxEnergy, `{math.floor(h.energy)} energy`)
		clock.Text = tostring(math.ceil(h.timeLeft))
		clock.TextColor3 = if h.timeLeft <= 15 then C.bad else C.text
		hits.Text = `{h.hits} hits`
		myStatus.Text, foeStatus.Text = statusLine(h.statuses), statusLine(h.foeStatuses)
		Kit.tween(blind, 0.15, { BackgroundTransparency = if h.statuses.blind then 0.18 else 1 })
		for slot = 0, 3 do
			local s = slots[slot]
			local left = h.cooldowns[slot + 1]
			local compound = s.compound
			if slot > 0 and compound then
				s.cover.Size = UDim2.fromScale(1, math.clamp(left / compound.cooldown, 0, 1))
				local short = h.energy < compound.energy
				s.note.Text = if left > 0 then string.format("%.1f", left) elseif h.statuses.jam then "Jammed" elseif short then `Needs {compound.energy}` elseif touch then `{compound.energy}` else `{keys[slot]}   {compound.energy}`
				s.note.TextColor3 = if left <= 0 and not short then C.text else C.muted
			end
		end
	end

	function Hud.finish(r)
		quit.Visible = false
		big.Text, small.Text = "", ""
		blind.BackgroundTransparency = 1
		results.Visible = true
		dock.Visible, cross.Visible = false, false
		Kit.clear(resultBody)
		local function line(text: string, size: number, tint: Color3, font)
			Kit.label(text, size, tint, { Font = font or Kit.body, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, size + 10), ZIndex = 9, LayoutOrder = #resultBody:GetChildren(), Parent = resultBody })
		end
		local won = r.outcome == "win"
		line(if won then "VICTORY" elseif r.outcome == "draw" then "DRAW" else "DEFEAT", 38, if won then C.forge elseif r.outcome == "draw" then C.text else C.bad, Kit.heading)
		line(r.reason or (if won then `{r.foeName} is scrap` elseif r.outcome == "draw" then "Both robots went down" else `{r.foeName} won this round`), 16, C.muted)
		line(`+{r.scrap} Scrap     +{r.xp} XP`, 22, C.text, Kit.bold)
		line(`{r.damage} damage dealt, {r.hits} hits counted toward elements`, 16, C.muted)
		for _, name in r.unlocked do
			line(`New element: {name}`, 20, C.energy, Kit.bold)
		end
		if #r.unlocked == 0 and State.profile.elementTarget ~= "" then
			local need = ElementProgress.needed(ElementProgress.count(State.profile.elements))
			line(`{State.profile.elementTarget}: {need} hits needed in total`, 16, C.energy)
		end
		if r.leveledUp then
			line(`Pilot level {r.level} reached`, 18, C.good, Kit.bold)
		end
		if r.drop then
			line(`Rare drop: {Parts.byId[r.drop].name}`, 18, C.forge, Kit.bold)
		end
		if r.reduced then
			line("Rewards are lower because you have fought this pilot several times today.", 14, C.muted)
		end
		line("Returning to the Forge...", 14, C.muted)
		Sounds.play(if won then "win" else "bad")
	end

	function Hud.close()
		gui.Enabled = false
		results.Visible = false
	end

	Effects.onLocalHit = function()
		marker.Visible = true
		task.delay(0.12, function()
			marker.Visible = false
		end)
	end
	Effects.onHurt = function()
		hurt.BackgroundTransparency = 0.72
		Kit.tween(hurt, 0.35, { BackgroundTransparency = 1 })
	end
	local function onCamera(firstPerson: boolean)
		cockpit.Visible = firstPerson
		cross.Visible = firstPerson or touch
	end
	CameraController.onChanged = onCamera
	onCamera(CameraController.firstPerson)
end

return Hud
