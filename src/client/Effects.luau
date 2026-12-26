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
local Blast = require(Shared.Blast)
local RobotBuilder = require(Shared.RobotBuilder)
local RobotAnimator = require(script.Parent.RobotAnimator)
local CameraController = require(script.Parent.CameraController)
local Sounds = require(script.Parent.Sounds)
local Pool = require(script.Parent.Pool)
local Physics = require(script.Parent.Physics)
local State = require(script.Parent.State)

local Effects = { onLocalHit = function(_amount: number) end, onHurt = function() end }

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

-- The weapon a fighter is holding, which decides how its shots look and sound.
local function weaponOf(id: number): string
	local model = Effects.modelOf(id)
	local look = model and RobotBuilder.readLook(model)
	return if look and look.slots.Weapon then look.slots.Weapon.id else "WrenchClub"
end

local function fast(): boolean
	return State.profile ~= nil and State.profile.settings.fast
end

-- Returns the part and a token; the part is only still ours while Pool.holds(part, token).
local function ghost(shape, size: Vector3, cf: CFrame, tint: Color3, material, transparency: number, life: number): (Part, number)
	local part, token = Pool.take(life)
	part.Shape = shape
	part.Size = size
	part.CFrame = cf
	part.Color = tint
	part.Material = material
	part.Transparency = transparency
	return part, token
end

local function tween(part: Instance, seconds: number, goal)
	TweenService:Create(part, TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), goal):Play()
end

---------------------------------------------------------------- particles

local TEXTURE = "rbxasset://textures/particles/"
local PUFFS = {
	smoke = { texture = "smoke_main.dds", size = { 1.2, 4.5 }, life = { 0.7, 1.5 }, speed = { 3, 9 }, drag = 3, rise = 4, fade = { 0.45, 1 }, glow = 0, tint = Color3.fromRGB(92, 92, 98) },
	dust = { texture = "smoke_main.dds", size = { 0.7, 3 }, life = { 0.4, 0.9 }, speed = { 3, 8 }, drag = 4, rise = 1, fade = { 0.55, 1 }, glow = 0, tint = Color3.fromRGB(214, 194, 160) },
	fire = { texture = "fire_main.dds", size = { 2.4, 0.4 }, life = { 0.2, 0.5 }, speed = { 6, 16 }, drag = 4, rise = 6, fade = { 0.1, 1 }, glow = 1, tint = Color3.fromRGB(255, 170, 70) },
	spark = { texture = "sparkles_main.dds", size = { 0.42, 0 }, life = { 0.25, 0.7 }, speed = { 16, 42 }, drag = 1.5, rise = -85, fade = { 0, 0.4 }, glow = 1, tint = Color3.fromRGB(255, 208, 120) },
}
local COPIES = 5
local puffs = {}

-- Emits a burst of real particles. Five copies of each emitter take turns.
local function puff(kind: string, pos: Vector3, count: number, scale: number?, tint: Color3?)
	local def = PUFFS[kind]
	local bank = puffs[kind]
	if not bank then
		bank = { next = 0 }
		puffs[kind] = bank
	end
	bank.next = bank.next % COPIES + 1
	local one = bank[bank.next]
	if not one then
		local spot = Instance.new("Attachment")
		spot.Name = "ForgePuff"
		local emitter = Instance.new("ParticleEmitter")
		emitter.Enabled = false
		emitter.Texture = TEXTURE .. def.texture
		emitter.Lifetime = NumberRange.new(def.life[1], def.life[2])
		emitter.Drag = def.drag
		emitter.Acceleration = Vector3.new(0, def.rise, 0)
		emitter.Transparency = NumberSequence.new(def.fade[1], def.fade[2])
		emitter.LightEmission = def.glow
		emitter.LightInfluence = 1 - def.glow
		emitter.SpreadAngle = Vector2.new(180, 180)
		emitter.Rotation = NumberRange.new(0, 360)
		emitter.RotSpeed = NumberRange.new(-60, 60)
		emitter.Parent = spot
		spot.Parent = workspace.Terrain
		one = { spot = spot, emitter = emitter }
		bank[bank.next] = one
	end
	local size = scale or 1
	one.spot.WorldPosition = pos
	one.emitter.Size = NumberSequence.new(def.size[1] * size, def.size[2] * size)
	one.emitter.Speed = NumberRange.new(def.speed[1] * size, def.speed[2] * size)
	one.emitter.Color = ColorSequence.new(tint or def.tint)
	one.emitter:Emit(if fast() then math.ceil(count / 2) else count)
end

-- A quick light, so blasts and shots light up the robots around them.
local function shine(pos: Vector3, tint: Color3, range: number, life: number)
	if fast() then
		return
	end
	local part = ghost(Enum.PartType.Ball, Vector3.one * 0.1, CFrame.new(pos), tint, M.SmoothPlastic, 1, life + 0.05)
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness, light.Shadows = tint, range, 5, false
	light.Parent = part
	tween(light, life, { Brightness = 0 })
end

local function nearness(pos: Vector3): number
	return math.clamp(1 - (pos - workspace.CurrentCamera.CFrame.Position).Magnitude / 120, 0, 1)
end

local FLAT = CFrame.Angles(0, 0, math.pi / 2)
local function disc(pos: Vector3, radius: number, tint: Color3, transparency: number, life: number): (Part, number)
	return ghost(Enum.PartType.Cylinder, Vector3.new(0.25, radius * 2, radius * 2), CFrame.new(pos) * FLAT, tint, M.Neon, transparency, life)
end

local function sparks(pos: Vector3, look, count: number)
	puff("spark", pos, count * 3, 1, look.a)
	for _ = 1, count // 3 do
		local dir = Vector3.new(math.random() - 0.5, math.random() * 0.8, math.random() - 0.5) * 9
		local bit = ghost(look.shape, Vector3.one * (0.25 + math.random() * 0.35), CFrame.new(pos), if math.random() < 0.5 then look.a else look.b, M.Neon, 0, 0.45)
		tween(bit, 0.4, { CFrame = CFrame.new(pos + dir) * CFrame.Angles(math.random() * 3, math.random() * 3, 0), Transparency = 1 })
	end
end

-- An explosion: flash, fireball, shock ring, smoke, light, flying rubble and a shove.
local function burst(pos: Vector3, radius: number, look)
	local core = ghost(Enum.PartType.Ball, Vector3.one * radius * 0.5, CFrame.new(pos), Color3.new(1, 1, 1), M.Neon, 0, 0.2)
	tween(core, 0.16, { Size = Vector3.one * radius * 1.1, Transparency = 1 })
	local ball = ghost(Enum.PartType.Ball, Vector3.one, CFrame.new(pos), look.a, M.ForceField, 0.1, 0.5)
	tween(ball, 0.45, { Size = Vector3.one * radius * 2, Transparency = 1 })
	local ring = disc(pos, 1, look.b, 0.25, 0.55)
	tween(ring, 0.5, { Size = Vector3.new(0.12, radius * 2.5, radius * 2.5), Transparency = 1 })
	local size = math.clamp(radius / 7, 0.6, 2)
	puff("fire", pos, 12, size, look.a:Lerp(PUFFS.fire.tint, 0.3))
	puff("smoke", pos, 9, size)
	puff("spark", pos, 24, size, look.b)
	shine(pos, look.a, radius * 3.5, 0.35)
	Physics.shards(pos, Vector3.yAxis * 0.7, 4, Color3.fromRGB(104, 98, 92), size * 0.9)
	CameraController.shake(0.45 * nearness(pos) ^ 2 * size)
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

-- A foot lands: dust, a thump that comes from the foot, and a tremor if you are close.
function Effects.step(model: Model, strength: number, foot: Vector3)
	local away = (foot - workspace.CurrentCamera.CFrame.Position).Magnitude
	if away > 150 then
		return
	end
	local scale = model:GetAttribute("Scale") or 1
	local heavy = strength > 1.15
	puff("dust", foot + Vector3.new(0, 0.3, 0), if heavy then 14 else 4, scale * (0.45 + strength * 0.35))
	if heavy then
		local ring = disc(foot + Vector3.new(0, 0.12, 0), 1.5 * scale, PUFFS.dust.tint, 0.6, 0.4)
		ring.Material = M.SmoothPlastic
		tween(ring, 0.35, { Size = Vector3.new(0.06, 11 * scale, 11 * scale), Transparency = 1 })
	end
	local mine = model:GetAttribute("FighterId") == Players.LocalPlayer.UserId
	local near = math.clamp(1 - away / 150, 0, 1) ^ 2
	CameraController.shake((if mine then 0.13 else 0.2 * near) * math.min(scale, 2) * strength)
	local pitch = 1.3 / math.sqrt(scale)
	if mine then
		Sounds.play(if heavy then "land" else "step", pitch, math.min(strength, 1.2) * 0.7)
		Sounds.play("servo", pitch, 1)
	else
		Sounds.at(if heavy then "land" else "step", foot, pitch, math.min(strength, 1.2))
	end
end

-- The moment a robot is destroyed. Its pieces are handled by Physics.
function Effects.wreck(model: Model)
	local root = model.PrimaryPart
	if root then
		burst(root.Position, 11, { a = Color3.fromRGB(255, 176, 74), b = Color3.fromRGB(255, 236, 190), shape = Enum.PartType.Block })
		puff("smoke", root.Position, 26, 2.2)
		Physics.shards(root.Position, Vector3.yAxis, 14, Color3.fromRGB(120, 126, 138), 1.2)
		Sounds.at("wreck", root.Position)
		CameraController.shake(0.8)
	end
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
		local root = rootOf(e.who)
		if root then
			local look = lookOf(e.key)
			local shell = ghost(Enum.PartType.Ball, Vector3.one * 4, root.CFrame, look.a, M.ForceField, 0.2, 0.4)
			tween(shell, 0.35, { Size = Vector3.one * 9, Transparency = 1 })
			puff("spark", root.Position, 14, 0.8, look.b)
			shine(root.Position, look.a, 22, 0.3)
			Sounds.at("cast", root.Position)
		end
	end
end

-- Where the barrel ends, or nil when that robot cannot be seen.
local function muzzle(id: number, dir: Vector3): (Vector3?, number, BasePart?)
	local model = Effects.modelOf(id)
	local arm = model and model:FindFirstChild("ElbowR") :: BasePart?
	if not model or not arm then
		return nil, 1, nil
	end
	local scale = model:GetAttribute("Scale") or 1
	return arm.CFrame * (Vector3.new(0, -1.5, 0) * scale) + dir * 2.4 * scale, scale, arm
end

local SWINGS = {
	WrenchClub = { a = Color3.fromRGB(255, 226, 170), b = Color3.fromRGB(226, 232, 244), kick = 0.5 },
	BuzzCutter = { a = Color3.fromRGB(255, 176, 60), b = Color3.fromRGB(255, 244, 200), kick = 0.25, sparks = 16 },
	QuakeMaul = { a = Color3.fromRGB(255, 120, 60), b = Color3.fromRGB(255, 214, 120), kick = 1.1, quake = true },
}

function on.cone(e)
	local look = lookOf(e.key)
	local yaw = math.atan2(-e.dir.X, -e.dir.Z)
	local base = CFrame.new(e.pos) * CFrame.Angles(0, yaw, 0)
	local count = 4
	if e.key == "weapon" then
		local name = weaponOf(e.who)
		local swing = SWINGS[name] or SWINGS.WrenchClub
		look = { a = swing.a, b = swing.b, shape = Enum.PartType.Block }
		Sounds.at(if SWINGS[name] then name else "swing", e.pos)
		if e.who == myId then
			CameraController.kick(-swing.kick)
		end
		local ahead = e.pos + e.dir * e.range * 0.7
		if swing.sparks then
			puff("spark", ahead, swing.sparks, 0.9, swing.a)
			shine(ahead, swing.a, 14, 0.12)
		end
		if swing.quake then
			-- The maul lands: a shock ring, thrown dirt and a jolt.
			local at = floorAt(ahead)
			local ring = disc(at, 2, swing.a, 0.2, 0.5)
			tween(ring, 0.45, { Size = Vector3.new(0.15, e.range * 2, e.range * 2), Transparency = 1 })
			puff("dust", at, 20, 1.6)
			Physics.shards(at, Vector3.yAxis, 7, Color3.fromRGB(122, 104, 84), 1.3)
			CameraController.shake(0.5 * nearness(at))
		end
	end
	-- A curved blade of light that sweeps outward.
	for i = -count, count do
		local angle = math.rad(e.angle / 2 * i / count)
		local cf = base * CFrame.Angles(0, angle, 0)
		local wide = 2 * math.sin(math.rad(e.angle / 4 / count)) * e.range * 1.15
		local streak = ghost(Enum.PartType.Block, Vector3.new(wide * 0.45, 0.2, 1.8), cf * CFrame.new(0, 0, -e.range * 0.4), if i % 2 == 0 then look.a else look.b, M.Neon, 0.2 + math.abs(i) * 0.08, 0.3)
		tween(streak, 0.2 + (i + count) * 0.012, { CFrame = cf * CFrame.new(0, 0, -e.range * 0.85), Size = Vector3.new(wide, 0.05, 0.5), Transparency = 1 })
	end
end

local ROUNDS = {
	BoltCaster = { size = Vector3.new(0.34, 0.34, 2.8), a = Color3.fromRGB(120, 232, 255), b = Color3.fromRGB(40, 130, 255), kick = 0.35, light = 12 },
	ScatterGun = { size = Vector3.new(0.3, 0.3, 1.1), a = Color3.fromRGB(255, 214, 110), b = Color3.fromRGB(255, 130, 40), kick = 0.3, smoke = 3 },
}

function on.shot(e)
	local look = lookOf(e.key)
	local size = math.max(0.5, e.radius)
	local shape, body = look.shape, Vector3.new(size, size, size * 1.4)
	local from, offset = e.pos, Vector3.zero
	if e.key == "weapon" then
		local name = weaponOf(e.who)
		local round = ROUNDS[name] or ROUNDS.BoltCaster
		look = { a = round.a, b = round.b, material = M.Neon }
		shape, body = Enum.PartType.Block, round.size
		local dir = e.vel.Unit
		local tip, scale, arm = muzzle(e.who, dir)
		if tip then
			-- Drawn from the barrel, then eased onto the true path.
			offset = tip - e.pos
			from = tip
			local flare = ghost(Enum.PartType.Ball, Vector3.one * 1.6 * scale, CFrame.new(tip), round.a, M.Neon, 0.1, 0.1)
			tween(flare, 0.08, { Size = Vector3.one * 0.3, Transparency = 1 })
			puff("fire", tip, 5, 0.45, round.a)
			puff("smoke", tip, round.smoke or 1, 0.4)
			shine(tip, round.a, 16, 0.1)
			if arm then
				Physics.shell(arm.Position, arm.CFrame.RightVector, scale)
			end
		end
		Sounds.at(if ROUNDS[name] then name else "BoltCaster", from)
		if e.who == myId then
			CameraController.kick(round.kick)
			CameraController.shake(0.06)
		end
	end
	local part, token = ghost(shape, body, CFrame.lookAt(from, from + e.vel), look.a, look.material, 0, e.life + 1)
	if e.radius >= 4 then
		part.Transparency = 0.55
	end
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Position, a1.Position = Vector3.new(0, body.Y * 0.4, 0), Vector3.new(0, -body.Y * 0.4, 0)
	a0.Parent, a1.Parent = part, part
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = a0, a1
	trail.Color = ColorSequence.new(look.a, look.b)
	trail.Transparency = NumberSequence.new(0.2, 1)
	trail.WidthScale = NumberSequence.new(1, 0)
	trail.Lifetime = 0.3
	trail.LightEmission = 0.8
	trail.FaceCamera = true
	trail.Parent = part
	if not fast() and e.radius >= 1.2 then
		local light = Instance.new("PointLight")
		light.Color, light.Range, light.Brightness = look.a, 12 + size * 3, 2
		light.Parent = part
	end
	shots[e.id] = { part = part, token = token, pos = e.pos, offset = offset, vel = e.vel, homing = e.homing, who = e.who }
end

function on.shotEnd(e)
	local shot = shots[e.id]
	shots[e.id] = nil
	if shot and Pool.holds(shot.part, shot.token) then
		local color = shot.part.Color
		Pool.free(shot.part)
		local look = { a = color, b = Color3.new(1, 1, 1), shape = Enum.PartType.Block }
		if e.splash then
			burst(e.pos, e.splash, look)
			Sounds.at("boom", e.pos, 1.3)
		else
			sparks(e.pos, look, 5)
			puff("smoke", e.pos, 2, 0.5)
			shine(e.pos, color, 12, 0.12)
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
		Sounds.at("charge", from)
	end
end

function on.beam(e)
	local look = lookOf(e.key)
	local length = (e.to - e.pos).Magnitude
	if length < 0.1 then
		return
	end
	local from, dir = e.pos, (e.to - e.pos).Unit
	if e.key == "weapon" then
		look = { a = Color3.fromRGB(96, 190, 255), b = Color3.fromRGB(236, 250, 255), shape = Enum.PartType.Block }
		from = muzzle(e.who, dir) or from
		if e.who == myId then
			CameraController.kick(1.6)
			CameraController.shake(0.3)
		end
		Physics.shell(from - dir * 2, dir:Cross(Vector3.yAxis), 1.8)
	end
	length = (e.to - from).Magnitude
	if length < 0.1 then
		return
	end
	local line = CFrame.lookAt(from, e.to)
	local cf = line * CFrame.new(0, 0, -length / 2)
	local core = ghost(Enum.PartType.Block, Vector3.new(e.width * 0.4, e.width * 0.4, length), cf, look.b, M.Neon, 0, 0.35)
	local glow = ghost(Enum.PartType.Block, Vector3.new(e.width * 1.2, e.width * 1.2, length), cf, look.a, M.Neon, 0.6, 0.45)
	tween(core, 0.3, { Size = Vector3.new(0.05, 0.05, length), Transparency = 1 })
	tween(glow, 0.4, { Size = Vector3.new(0.1, 0.1, length), Transparency = 1 })
	-- Rings of force left hanging along the path
	for i = 1, math.min(9, length // 9) do
		local ring = ghost(Enum.PartType.Cylinder, Vector3.new(0.12, 0.6, 0.6), line * CFrame.new(0, 0, -i * 9) * CFrame.Angles(0, math.pi / 2, 0), look.a, M.ForceField, 0.1, 0.6)
		tween(ring, 0.3 + i * 0.03, { Size = Vector3.new(0.05, e.width * 4, e.width * 4), Transparency = 1 })
	end
	puff("fire", from, 8, 0.8, look.a)
	shine(from, look.a, 24, 0.2)
	shine(e.to, look.a, 24, 0.3)
	sparks(e.to, look, 9)
	puff("smoke", e.to, 5, 0.9)
	Sounds.at(if e.key == "weapon" then "RailDriver" else "beam", from)
end

function on.nova(e)
	burst(floorAt(e.pos), e.radius, lookOf(e.key))
	Sounds.at("boom", e.pos, 1.1)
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
	Sounds.at("boom", at)
	CameraController.shake(0.35 * nearness(at))
end

local function addArea(e, transparency: number)
	local look = lookOf(e.key)
	local base, token = disc(floorAt(e.pos), e.radius, look.a, transparency, e.life + 0.5)
	local bits, tokens = {}, {}
	for i = 1, 5 do
		bits[i], tokens[i] = ghost(look.shape, Vector3.one * 0.9, base.CFrame, if i % 2 == 0 then look.a else look.b, M.Neon, 0.2, e.life + 0.5)
	end
	areas[e.id] = { base = base, token = token, bits = bits, tokens = tokens, radius = e.radius, follow = e.t == "aura" and e.who or nil, born = os.clock() }
end
function on.zone(e)
	addArea(e, 0.72)
end
function on.aura(e)
	addArea(e, 0.85)
end
function on.trap(e)
	-- Your own trap is clear to you; enemies only get a faint shimmer.
	local part, token = disc(floorAt(e.pos), 3, lookOf(e.key).a, if e.who == myId then 0.45 else 0.88, e.life + 0.5)
	areas[e.id] = { base = part, token = token, bits = {}, tokens = {}, radius = 3, born = os.clock() }
end
function on.areaEnd(e)
	local area = areas[e.id]
	areas[e.id] = nil
	if area then
		if Pool.holds(area.base, area.token) then
			Pool.free(area.base)
		end
		for i, bit in area.bits do
			if Pool.holds(bit, area.tokens[i]) then
				Pool.free(bit)
			end
		end
	end
end

function on.blink(e)
	local look = lookOf(e.key)
	burst(e.pos, 5, look)
	burst(e.to, 5, look)
	Sounds.at("blink", e.to)
end

function on.dash(e)
	local root = rootOf(e.who)
	if root then
		sparks(root.Position - Vector3.new(0, 3, 0), lookOf(e.key), 10)
		puff("dust", root.Position - Vector3.new(0, 3.5, 0), 14, 1.3)
		Sounds.at("blink", root.Position, 0.6)
	end
end

function on.hit(e)
	damageNumber(e.pos, e.amount, e.by == myId, e.dot)
	if not e.dot then
		sparks(e.pos, STEEL, 6)
		shine(e.pos, STEEL.a, 12, 0.12)
		local model = Effects.modelOf(e.who)
		local look = model and RobotBuilder.readLook(model)
		local attacker = rootOf(e.by)
		local from = if attacker then attacker.Position else e.pos + Vector3.yAxis
		local away = e.pos - from
		away = if away.Magnitude > 0.1 then away.Unit else Vector3.yAxis
		-- Bigger hits tear off more plating, in that robot's own colour.
		local tint = if look then RobotBuilder.palette(look.primary, look.secondary, look.glow).P else STEEL.b
		Physics.shards(e.pos, away * 0.5 + Vector3.yAxis * 0.5, math.clamp(math.floor(e.amount / 9), 1, 8), tint, 0.9)
		RobotAnimator.hit(e.who, from, math.clamp(e.amount / 28, 0.25, 1.8))
		if e.who ~= myId or not CameraController.firstPerson then
			flash(model)
		end
		if e.who == myId then
			CameraController.shake(math.clamp(e.amount / 60, 0.12, 0.7))
			CameraController.kick(math.clamp(e.amount / 60, 0.1, 0.8))
			Effects.onHurt()
			Sounds.play("hurt", 1, math.clamp(e.amount / 40, 0.5, 1.1))
		elseif e.by == myId then
			Effects.onLocalHit(e.amount)
			Sounds.at("hit", e.pos, 1, math.clamp(e.amount / 30, 0.6, 1.3))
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
		Blast.fromEvent(e)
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
	Pool.clear()
	Physics.clear()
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
	Pool.start()
	Physics.onWreck = Effects.wreck
	Physics.start()
	RunService.RenderStepped:Connect(function(dt)
		for id, shot in shots do
			if not Pool.holds(shot.part, shot.token) then
				shots[id] = nil
				continue
			end
			if shot.homing and State.battle then
				local target = rootOf(if shot.who == myId then State.battle.foeId else myId)
				if target then
					local speed = shot.vel.Magnitude
					local want = (target.Position + Vector3.new(0, 0.8, 0) - shot.pos)
					if want.Magnitude > 0.1 then
						shot.vel = shot.vel:Lerp(want.Unit * speed, math.clamp(shot.homing * dt, 0, 1)).Unit * speed
					end
				end
			end
			shot.pos += shot.vel * dt
			shot.offset *= math.exp(-dt * 14)
			local pos = shot.pos + shot.offset
			shot.part.CFrame = CFrame.lookAt(pos, pos + shot.vel)
		end
		for _, area in areas do
			if not Pool.holds(area.base, area.token) then
				continue
			end
			if area.follow then
				local root = rootOf(area.follow)
				if root then
					area.base.CFrame = CFrame.new(floorAt(root.Position)) * FLAT
				end
			end
			local age = os.clock() - area.born
			for i, bit in area.bits do
				if not Pool.holds(bit, area.tokens[i]) then
					continue
				end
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
