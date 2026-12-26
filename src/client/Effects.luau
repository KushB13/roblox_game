--[[
	Draws combat events sent by the server. Purely cosmetic: nothing here decides damage.
	Each compound gets its look from its recipe colours plus a shape and material picked
	from its catalog position, so no two look the same.
]]
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Shared = game:GetService("ReplicatedStorage").Shared
local Compounds = require(Shared.Compounds)
local Elements = require(Shared.Elements)
local RobotAnimator = require(script.Parent.RobotAnimator)
local CameraController = require(script.Parent.CameraController)
local Sounds = require(script.Parent.Sounds)
local State = require(script.Parent.State)

local Effects = { onLocalHit = function(_amount: number) end, onHurt = function() end }

local folder = Instance.new("Folder")
folder.Name = "Effects"
folder.Parent = workspace

local M = Enum.Material
local SHAPES = { Enum.PartType.Ball, Enum.PartType.Block, Enum.PartType.Cylinder }
local MATERIALS = { M.Neon, M.Glass, M.Neon, M.ForceField }
local shots, areas = {}, {}

local STEEL = { a = Color3.fromRGB(255, 214, 150), b = Color3.fromRGB(190, 198, 210), shape = Enum.PartType.Block, material = M.Neon }
local looks = {}
local function lookOf(key: string)
	if key == "weapon" or not Compounds.byId[key] then
		return STEEL
	end
	if not looks[key] then
		local compound = Compounds.byId[key]
		local function tint(i)
			return Color3.fromRGB(table.unpack(Elements.byName[compound.recipe[i]].color))
		end
		looks[key] = {
			a = tint(1), b = tint(2),
			shape = SHAPES[compound.order % #SHAPES + 1],
			material = MATERIALS[compound.order % #MATERIALS + 1],
		}
	end
	return looks[key]
end
Effects.lookOf = lookOf

function Effects.modelOf(id: number): Model?
	for _, model in CollectionService:GetTagged("ForgeRobot") do
		if model:GetAttribute("FighterId") == id then
			return model
		end
	end
	return nil
end

local function rootOf(id: number): BasePart?
	local model = Effects.modelOf(id)
	return model and model:FindFirstChild("HumanoidRootPart") :: BasePart
end

local function ghost(shape, size: Vector3, cf: CFrame, tint: Color3, material, transparency: number, life: number): Part
	local part = Instance.new("Part")
	part.Shape = shape
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	part.Size = size
	part.CFrame = cf
	part.Color = tint
	part.Material = material
	part.Transparency = transparency
	part.Parent = folder
	Debris:AddItem(part, life)
	return part
end

local function tween(part: Instance, seconds: number, goal)
	TweenService:Create(part, TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), goal):Play()
end

local FLAT = CFrame.Angles(0, 0, math.pi / 2)
local function disc(pos: Vector3, radius: number, tint: Color3, transparency: number, life: number): Part
	return ghost(Enum.PartType.Cylinder, Vector3.new(0.25, radius * 2, radius * 2), CFrame.new(pos) * FLAT, tint, M.Neon, transparency, life)
end

local function sparks(pos: Vector3, look, count: number)
	for _ = 1, count do
		local dir = Vector3.new(math.random() - 0.5, math.random() * 0.8, math.random() - 0.5) * 9
		local bit = ghost(look.shape, Vector3.one * (0.25 + math.random() * 0.35), CFrame.new(pos), if math.random() < 0.5 then look.a else look.b, M.Neon, 0, 0.45)
		tween(bit, 0.4, { CFrame = CFrame.new(pos + dir) * CFrame.Angles(math.random() * 3, math.random() * 3, 0), Transparency = 1 })
	end
end

local function burst(pos: Vector3, radius: number, look)
	local ball = ghost(Enum.PartType.Ball, Vector3.one, CFrame.new(pos), look.a, M.ForceField, 0.1, 0.45)
	tween(ball, 0.4, { Size = Vector3.one * radius * 2, Transparency = 1 })
	local ring = disc(pos, 1, look.b, 0.35, 0.45)
	tween(ring, 0.4, { Size = Vector3.new(0.25, radius * 2, radius * 2), Transparency = 1 })
	sparks(pos, look, 7)
end

local function floorAt(pos: Vector3): Vector3
	local floorY = State.battle and State.battle.floorY
	return if floorY then Vector3.new(pos.X, floorY + 0.25, pos.Z) else pos
end

local function damageNumber(pos: Vector3, amount: number, mine: boolean, dot: boolean)
	if amount < 1 then
		return
	end
	local anchor = ghost(Enum.PartType.Block, Vector3.one * 0.1, CFrame.new(pos + Vector3.new(math.random() * 2 - 1, 3, math.random() * 2 - 1)), Color3.new(), M.SmoothPlastic, 1, 0.8)
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(90, 40)
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextSize = if dot then 16 else math.clamp(18 + amount * 0.35, 20, 38)
	label.TextColor3 = if mine then Color3.fromRGB(255, 226, 120) else Color3.fromRGB(255, 96, 96)
	label.TextStrokeTransparency = 0.4
	label.Text = tostring(amount)
	label.Parent = gui
	gui.Parent = anchor
	tween(anchor, 0.7, { CFrame = anchor.CFrame + Vector3.new(0, 3.5, 0) })
	tween(label, 0.75, { TextTransparency = 1, TextStrokeTransparency = 1 })
end

-- Dust and ground cracks under a robot's foot.
function Effects.step(model: Model, strength: number)
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local scale = model:GetAttribute("Scale") or 1
	local away = (root.Position - workspace.CurrentCamera.CFrame.Position).Magnitude
	if away > 150 then
		return
	end
	local floor = root.Position - Vector3.new(0, 4.3 * scale, 0)
	local dust = Color3.fromRGB(226, 208, 176)
	for _ = 1, if strength > 1.3 then 9 else 4 do
		local dir = Vector3.new(math.random() - 0.5, 0.12 + math.random() * 0.2, math.random() - 0.5) * 5 * scale * strength
		local size = (0.5 + math.random() * 0.5) * scale
		local puff = ghost(Enum.PartType.Ball, Vector3.one * size, CFrame.new(floor + dir * 0.25), dust, M.SmoothPlastic, 0.45, 0.65)
		tween(puff, 0.6, { CFrame = CFrame.new(floor + dir), Size = Vector3.one * size * 2.4, Transparency = 1 })
	end
	local mine = model:GetAttribute("FighterId") == Players.LocalPlayer.UserId
	local near = math.clamp(1 - away / 150, 0, 1) ^ 2
	CameraController.shake((if mine then 0.22 else 0.3 * near) * math.min(scale, 2) * 0.6 * strength)
	Sounds.play("step", 1.35 / math.sqrt(scale), (if mine then 0.8 else near) * math.min(strength, 1.2))
end

-- White flash over a robot that was just hit.
local function flash(model: Model?)
	if model and not model:FindFirstChild("HitFlash") then
		local glow = Instance.new("Highlight")
		glow.Name = "HitFlash"
		glow.FillColor, glow.FillTransparency, glow.OutlineTransparency = Color3.new(1, 1, 1), 0.35, 1
		glow.DepthMode = Enum.HighlightDepthMode.Occluded
		glow.Parent = model
		tween(glow, 0.16, { FillTransparency = 1 })
		Debris:AddItem(glow, 0.18)
	end
end

---------------------------------------------------------------- event handlers

local on = {}
local myId = Players.LocalPlayer.UserId

function on.cast(e)
	if e.who ~= myId or e.slot ~= 0 then
		RobotAnimator.attack(e.who, e.kind)
	end
	if e.slot ~= 0 then
		Sounds.play("cast")
		local root = rootOf(e.who)
		if root then
			local look = lookOf(e.key)
			local shell = ghost(Enum.PartType.Ball, Vector3.one * 4, root.CFrame, look.a, M.ForceField, 0.2, 0.4)
			tween(shell, 0.35, { Size = Vector3.one * 9, Transparency = 1 })
		end
	end
end

function on.cone(e)
	local look = lookOf(e.key)
	local yaw = math.atan2(-e.dir.X, -e.dir.Z)
	local base = CFrame.new(e.pos) * CFrame.Angles(0, yaw, 0)
	if e.key == "weapon" then
		Sounds.play("swing")
	end
	for i = -2, 2 do
		local cf = base * CFrame.Angles(0, math.rad(e.angle / 5 * i), 0)
		local streak = ghost(Enum.PartType.Block, Vector3.new(0.7, 0.3, 2), cf * CFrame.new(0, 0, -3), if i % 2 == 0 then look.a else look.b, M.Neon, 0.35, 0.3)
		tween(streak, 0.25, { CFrame = cf * CFrame.new(0, 0, -e.range * 0.75), Size = Vector3.new(e.range * 0.16, 0.12, e.range * 0.5), Transparency = 1 })
	end
end

function on.shot(e)
	local look = lookOf(e.key)
	local size = math.max(0.5, e.radius)
	local part = ghost(look.shape, Vector3.new(size, size, if e.key == "weapon" then 2.2 else size * 1.4), CFrame.lookAt(e.pos, e.pos + e.vel), look.a, look.material, 0, e.life + 1)
	if e.radius >= 4 then
		part.Transparency = 0.55
	end
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Position, a1.Position = Vector3.new(0, size * 0.4, 0), Vector3.new(0, -size * 0.4, 0)
	a0.Parent, a1.Parent = part, part
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = a0, a1
	trail.Color = ColorSequence.new(look.a, look.b)
	trail.Transparency = NumberSequence.new(0.2, 1)
	trail.Lifetime = 0.3
	trail.LightEmission = 0.8
	trail.Parent = part
	shots[e.id] = { part = part, vel = e.vel, homing = e.homing, who = e.who }
	if e.key == "weapon" then
		Sounds.play("shot")
	end
end

function on.shotEnd(e)
	local shot = shots[e.id]
	shots[e.id] = nil
	if shot then
		local color = shot.part.Color
		shot.part:Destroy()
		local look = { a = color, b = Color3.new(1, 1, 1), shape = Enum.PartType.Block }
		if e.splash then
			burst(e.pos, e.splash, look)
			Sounds.play("boom", 1.3)
		else
			sparks(e.pos, look, 4)
		end
	end
end

function on.charge(e)
	local root = rootOf(e.who)
	if root then
		local look = lookOf(e.key)
		-- A thin guide line warns the target where the beam will land.
		local from = root.Position
		local guide = ghost(Enum.PartType.Block, Vector3.new(0.2, 0.2, e.range), CFrame.lookAt(from, from + e.dir) * CFrame.new(0, 0, -e.range / 2), look.b, M.Neon, 0.6, e.seconds)
		tween(guide, e.seconds, { Transparency = 0.1 })
	end
end

function on.beam(e)
	local look = lookOf(e.key)
	local length = (e.to - e.pos).Magnitude
	if length < 0.1 then
		return
	end
	local cf = CFrame.lookAt(e.pos, e.to) * CFrame.new(0, 0, -length / 2)
	local core = ghost(Enum.PartType.Block, Vector3.new(e.width * 0.5, e.width * 0.5, length), cf, look.b, M.Neon, 0, 0.35)
	local glow = ghost(Enum.PartType.Block, Vector3.new(e.width * 1.4, e.width * 1.4, length), cf, look.a, M.Neon, 0.6, 0.45)
	tween(core, 0.3, { Size = Vector3.new(0.05, 0.05, length), Transparency = 1 })
	tween(glow, 0.4, { Size = Vector3.new(0.1, 0.1, length), Transparency = 1 })
	sparks(e.to, look, 6)
	Sounds.play("shot", 0.6)
end

function on.nova(e)
	burst(floorAt(e.pos), e.radius, lookOf(e.key))
	Sounds.play("boom", 1.1)
end

function on.warn(e)
	local look = lookOf(e.key)
	local at = floorAt(e.pos)
	disc(at, e.radius, look.a, 0.75, e.seconds)
	local fill = disc(at + Vector3.new(0, 0.1, 0), 0.5, look.b, 0.5, e.seconds)
	TweenService:Create(fill, TweenInfo.new(e.seconds, Enum.EasingStyle.Linear), { Size = Vector3.new(0.25, e.radius * 2, e.radius * 2) }):Play()
end

function on.strike(e)
	local look = lookOf(e.key)
	local at = floorAt(e.pos)
	local column = ghost(Enum.PartType.Cylinder, Vector3.new(60, e.radius * 0.7, e.radius * 0.7), CFrame.new(at + Vector3.new(0, 30, 0)) * FLAT, look.a, M.Neon, 0.25, 0.45)
	tween(column, 0.4, { Size = Vector3.new(60, 0.2, 0.2), Transparency = 1 })
	burst(at, e.radius, look)
	Sounds.play("boom")
	CameraController.shake(0.35)
end

local function addArea(e, transparency: number)
	local look = lookOf(e.key)
	local base = disc(floorAt(e.pos), e.radius, look.a, transparency, e.life + 0.5)
	local bits = {}
	for i = 1, 5 do
		bits[i] = ghost(look.shape, Vector3.one * 0.9, base.CFrame, if i % 2 == 0 then look.a else look.b, M.Neon, 0.2, e.life + 0.5)
	end
	areas[e.id] = { base = base, bits = bits, radius = e.radius, follow = e.t == "aura" and e.who or nil, born = os.clock() }
end
function on.zone(e)
	addArea(e, 0.72)
end
function on.aura(e)
	addArea(e, 0.85)
end
function on.trap(e)
	-- Your own trap is clear to you; enemies only get a faint shimmer.
	local part = disc(floorAt(e.pos), 3, lookOf(e.key).a, if e.who == myId then 0.45 else 0.88, e.life + 0.5)
	areas[e.id] = { base = part, bits = {}, radius = 3, born = os.clock() }
end
function on.areaEnd(e)
	local area = areas[e.id]
	areas[e.id] = nil
	if area then
		area.base:Destroy()
		for _, bit in area.bits do
			bit:Destroy()
		end
	end
end

function on.blink(e)
	local look = lookOf(e.key)
	burst(e.pos, 5, look)
	burst(e.to, 5, look)
end

function on.dash(e)
	local root = rootOf(e.who)
	if root then
		sparks(root.Position - Vector3.new(0, 3, 0), lookOf(e.key), 10)
	end
end

function on.hit(e)
	damageNumber(e.pos, e.amount, e.by == myId, e.dot)
	if not e.dot then
		sparks(e.pos, STEEL, 5)
		if e.who ~= myId or not CameraController.firstPerson then
			flash(Effects.modelOf(e.who))
		end
		if e.who == myId then
			CameraController.shake(math.clamp(e.amount / 60, 0.12, 0.7))
			Effects.onHurt()
			Sounds.play("hit", 0.8)
		elseif e.by == myId then
			Effects.onLocalHit(e.amount)
			Sounds.play("hit")
		end
	end
end

local STATUS_COLORS = {
	shield = Color3.fromRGB(110, 190, 255), reflect = Color3.fromRGB(230, 230, 255), guard = Color3.fromRGB(255, 210, 120),
	regen = Color3.fromRGB(120, 255, 150), root = Color3.fromRGB(140, 220, 255), burn = Color3.fromRGB(255, 120, 50), amp = Color3.fromRGB(255, 90, 90),
}
function on.status(e)
	local model = Effects.modelOf(e.who)
	local root = model and model:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	local old = root:FindFirstChild("Status_" .. e.name)
	if old then
		old:Destroy()
	end
	local tint = STATUS_COLORS[e.name]
	if not tint or e.seconds <= 0 or (e.who == myId and CameraController.firstPerson) then
		return
	end
	local shell = Instance.new("Part")
	shell.Name = "Status_" .. e.name
	shell.Shape = Enum.PartType.Ball
	shell.Size = Vector3.one * (if e.name == "burn" then 6 else 9.5)
	shell.Color = tint
	shell.Material = M.ForceField
	shell.Transparency = 0.35
	shell.CanCollide, shell.CanQuery, shell.CanTouch, shell.Massless, shell.CastShadow = false, false, false, true, false
	shell.CFrame = root.CFrame
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1 = root, shell
	weld.Parent = shell
	shell.Parent = root
	Debris:AddItem(shell, e.seconds)
end

function Effects.play(events)
	for _, e in events do
		local handler = on[e.t]
		if handler then
			-- A visual glitch must never break the ones after it.
			local ok, err = pcall(handler, e)
			if not ok then
				warn("[Effects]", e.t, err)
			end
		end
	end
end

function Effects.clear()
	folder:ClearAllChildren()
	table.clear(shots)
	table.clear(areas)
end

local function updateCloak(model: Model)
	local cloaked = model:GetAttribute("Cloaked") == true
	local hidden = if not cloaked then 0 elseif model:GetAttribute("FighterId") == myId then 0.55 else 0.94
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") and part.Name ~= "HumanoidRootPart" then
			part.LocalTransparencyModifier = hidden
		end
	end
end

-- Newly attached parts must match a robot that is already cloaked.
function Effects.dressed(model: Model)
	if model:GetAttribute("Cloaked") then
		updateCloak(model)
	end
end

function Effects.start()
	RunService.RenderStepped:Connect(function(dt)
		for id, shot in shots do
			if not shot.part.Parent then
				shots[id] = nil
				continue
			end
			if shot.homing and State.battle then
				local target = rootOf(if shot.who == myId then State.battle.foeId else myId)
				if target then
					local speed = shot.vel.Magnitude
					local want = (target.Position + Vector3.new(0, 0.8, 0) - shot.part.Position)
					if want.Magnitude > 0.1 then
						shot.vel = shot.vel:Lerp(want.Unit * speed, math.clamp(shot.homing * dt, 0, 1)).Unit * speed
					end
				end
			end
			local pos = shot.part.Position + shot.vel * dt
			shot.part.CFrame = CFrame.lookAt(pos, pos + shot.vel)
		end
		for _, area in areas do
			if area.follow then
				local root = rootOf(area.follow)
				if root then
					area.base.CFrame = CFrame.new(floorAt(root.Position)) * FLAT
				end
			end
			local age = os.clock() - area.born
			for i, bit in area.bits do
				local angle = age * 3 + i / #area.bits * math.pi * 2
				local reach = area.radius * (0.55 + 0.4 * math.sin(age * 1.7 + i))
				bit.CFrame = CFrame.new(area.base.Position + Vector3.new(math.cos(angle) * reach, 1.5 + math.sin(age * 4 + i), math.sin(angle) * reach)) * CFrame.Angles(age * 2, age * 3, 0)
			end
		end
	end)
	local function watch(model: Instance)
		model:GetAttributeChangedSignal("Cloaked"):Connect(function()
			updateCloak(model :: Model)
		end)
	end
	CollectionService:GetInstanceAddedSignal("ForgeRobot"):Connect(watch)
	for _, model in CollectionService:GetTagged("ForgeRobot") do
		watch(model)
	end
end

return Effects
