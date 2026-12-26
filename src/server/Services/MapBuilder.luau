--[[
	Builds the whole world from code: a sunny island with a plaza, shops and one hangar per
	player, and the stadium arenas. World scale: avatars are 5 studs tall, hub robots about 24.
	Arenas are built in miniature around scale 1 robots, so they look just as big there.
]]
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Shapes = require(Shared.Shapes)
local ShapeKit = require(script.Parent.ShapeKit)

local MapBuilder = { polishable = {} :: { BasePart } }

local M = Enum.Material
local rgb = Color3.fromRGB
local C = {
	white = rgb(246, 246, 240), stone = rgb(206, 202, 192), stoneDark = rgb(158, 156, 152), concrete = rgb(188, 192, 198),
	steel = rgb(150, 160, 176), dark = rgb(58, 64, 80), navy = rgb(42, 50, 78), rubber = rgb(38, 40, 46),
	red = rgb(236, 74, 66), orange = rgb(255, 140, 44), yellow = rgb(255, 200, 52), green = rgb(98, 204, 92), blue = rgb(64, 158, 255), purple = rgb(158, 98, 246), pink = rgb(255, 122, 178), teal = rgb(46, 204, 196),
	wood = rgb(176, 118, 70), woodDark = rgb(126, 82, 50), leaf = rgb(92, 190, 74), leafLight = rgb(134, 220, 92), leafDark = rgb(58, 150, 66), gold = rgb(255, 196, 62), glass = rgb(176, 226, 250), cloth = rgb(250, 244, 230),
}

---------------------------------------------------------------- building helpers

local CARVED = { B = true, T = true, O = true, R = true, H = true }

-- Shape codes are explained in Shapes. Extra keys are part properties; `solid = false` makes decoration.
local function add(parent, code: string, size: Vector3, cf: CFrame, tint: Color3, material, extra)
	local part = Shapes.new(code, size) :: any
	part.Name = "Piece"
	part.Anchored = true
	part.CFrame = cf
	part.Color = tint
	part.Material = material or M.SmoothPlastic
	local solid = true
	for key, value in extra or {} do
		if key == "solid" then
			solid = value
		else
			part[key] = value
		end
	end
	if not solid then
		part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
	end
	part.Parent = parent
	if ShapeKit.meshes then
		-- Each player's device swaps this for a bevelled mesh of exactly this size (see Scenery).
		if CARVED[code] and part.Transparency < 1 and (code ~= "B" or math.min(size.X, size.Y, size.Z) >= 0.28) then
			part:SetAttribute("Shape", code)
			CollectionService:AddTag(part, "Shape")
		end
	elseif code == "B" and part:IsA("Part") and material ~= M.Neon and part.Transparency == 0 then
		table.insert(MapBuilder.polishable, part)
	end
	return part
end

local V = Vector3.new
local function at(x: number, y: number, z: number): CFrame
	return CFrame.new(x, y, z)
end
local function turn(x: number, y: number, z: number): CFrame
	return CFrame.Angles(math.rad(x), math.rad(y), math.rad(z))
end
local UP = turn(0, 0, 90) -- stands a cylinder upright
local DECOR = { solid = false }

-- Upright cylinder: radius and height, centred on cf.
local function tube(parent, radius: number, height: number, cf: CFrame, tint: Color3, material, extra)
	return add(parent, "C", V(height, radius * 2, radius * 2), cf * UP, tint, material, extra)
end
local function hoop(parent, radius: number, height: number, cf: CFrame, tint: Color3, material, extra)
	return add(parent, "R", V(height, radius * 2, radius * 2), cf * UP, tint, material, extra or DECOR)
end

local function light(part: BasePart, tint: Color3, range: number, brightness: number)
	local l = Instance.new("PointLight")
	l.Color, l.Range, l.Brightness, l.Shadows = tint, range, brightness, false
	l.Parent = part
end

local function emitter(part: Instance, texture: string, props)
	local e = Instance.new("ParticleEmitter") :: any
	e.Texture = "rbxasset://textures/particles/" .. texture
	for key, value in props do
		e[key] = value
	end
	e.Parent = part
	return e
end

local function sign(part: BasePart, text: string, tint: Color3, outline: Color3?): TextLabel
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 32
	gui.LightInfluence = 0.25
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(0.94, 0.84)
	label.Position = UDim2.fromScale(0.03, 0.08)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = tint
	label.Text = text
	local stroke = Instance.new("UIStroke")
	stroke.Color = outline or C.navy
	stroke.Thickness = 5
	stroke.Parent = label
	label.Parent = gui
	gui.Parent = part
	return label
end

-- A framed sign board facing -Z of cf.
local function board(parent, w: number, h: number, cf: CFrame, text: string, face: Color3, ink: Color3?)
	add(parent, "B", V(w + 1.2, h + 1.2, 1), cf * at(0, 0, 0.3), C.navy, nil, DECOR)
	local plate = add(parent, "B", V(w, h, 1), cf, face, nil, DECOR)
	return sign(plate, text, ink or C.white)
end

--[[
	A detailed prop. Plain parts are placed here so the server has something solid; each player's
	device then swaps in the model of the same name from PropMeshes (see the client's Scenery).
]]
local function prop(parent, kind: string, cf: CFrame, scale: number, tint: Color3?, fill: (Instance) -> ()): Model
	local m = Instance.new("Model")
	m.Name = kind
	m:SetAttribute("Kind", kind)
	m:SetAttribute("Scale", scale)
	m:SetAttribute("Tint", tint)
	m:SetAttribute("Seed", math.floor(math.abs(cf.X * 7 + cf.Z * 3)) % 4 + 1)
	fill(m)
	for _, part in m:GetDescendants() do
		CollectionService:RemoveTag(part, "Shape")
	end
	m.WorldPivot = cf
	m.Parent = parent
	CollectionService:AddTag(m, "Prop")
	return m
end

--[[
	A prop with real physics: robots, avatars and blasts can knock it about. It lives in its own
	folder, so shots and aim ignore it. `size` is the collision block at scale 1.
]]
local function loose(parent, kind: string, cf: CFrame, scale: number, tint: Color3?, round: boolean, size: Vector3, density: number)
	local home = parent:FindFirstChild("Loose")
	if not home then
		home = Instance.new("Folder")
		home.Name = "Loose"
		home.Parent = parent
	end
	local m = Instance.new("Model")
	m.Name = kind
	m:SetAttribute("Kind", kind)
	m:SetAttribute("Scale", scale)
	m:SetAttribute("Tint", tint)
	m:SetAttribute("Seed", 1)
	local body = Instance.new("Part")
	body.Name = "Body"
	body.Shape = if round then Enum.PartType.Cylinder else Enum.PartType.Block
	body.TopSurface, body.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	local frame = cf * at(0, (if round then size.X else size.Y) * scale / 2 + 0.05, 0) * (if round then UP else CFrame.new())
	body.Size = size * scale
	body.CFrame = frame
	body.Color = tint or C.steel
	body.Material = M.Metal
	body.CanQuery = false
	body.CustomPhysicalProperties = PhysicalProperties.new(density, 0.5, 0.25, 1, 1)
	body.Parent = m
	m.PrimaryPart = body
	m:SetAttribute("Base", frame:Inverse() * cf)
	m.Parent = home
	CollectionService:AddTag(m, "Prop")
	CollectionService:AddTag(body, "Loose")
	return m
end

---------------------------------------------------------------- nature

local function tree(parent, cf: CFrame, size: number, rng: Random, kind: string)
	local s = size
	local folder = Instance.new("Model")
	if kind == "pine" then
		tube(folder, 0.9 * s, 5 * s, cf * at(0, 2.5 * s, 0), C.woodDark, M.Wood)
		for i = 0, 3 do
			local w = (10 - i * 2.2) * s
			add(folder, "T", V(w, 4.2 * s, w), cf * at(0, (5.6 + i * 2.7) * s, 0) * turn(0, i * 31, 0), C.leafDark:Lerp(C.leaf, i / 4), M.SmoothPlastic, DECOR)
		end
		add(folder, "T", V(1.6, 2.6, 1.6) * s, cf * at(0, 16.4 * s, 0) * turn(0, 20, 0), C.leaf, M.SmoothPlastic, DECOR)
	else
		local palette = if kind == "blossom" then { C.pink, rgb(255, 164, 204), rgb(255, 198, 224) } else { C.leaf, C.leafLight, C.leafDark }
		tube(folder, 0.95 * s, 8 * s, cf * at(0, 4 * s, 0) * turn(3, 0, 0), C.wood, M.Wood)
		add(folder, "T", V(3.4, 2, 3.4) * s, cf * at(0, 0.9 * s, 0), C.woodDark, M.Wood, DECOR)
		tube(folder, 0.45 * s, 4 * s, cf * at(1.5 * s, 7 * s, 0) * turn(0, 0, -42), C.wood, M.Wood, DECOR)
		add(folder, "E", V(10, 7.5, 10) * s, cf * at(0, 11 * s, 0), palette[1], M.SmoothPlastic, DECOR)
		for i = 0, 4 do
			local a = i / 5 * math.pi * 2 + rng:NextNumber(0, 1)
			local r = rng:NextNumber(5, 7) * s
			add(folder, "E", V(r, r * 0.82, r), cf * at(math.cos(a) * 4 * s, (9.6 + (i % 2) * 2) * s, math.sin(a) * 4 * s), palette[i % 3 + 1], M.SmoothPlastic, DECOR)
		end
		add(folder, "E", V(6, 4.6, 6) * s, cf * at(0.6 * s, 14.6 * s, 0), palette[2], M.SmoothPlastic, DECOR)
	end
	folder.Name = "Tree"
	folder:SetAttribute("Kind", kind)
	folder:SetAttribute("Scale", s)
	folder:SetAttribute("Seed", rng:NextInteger(1, 3))
	for _, part in folder:GetDescendants() do
		CollectionService:RemoveTag(part, "Shape")
	end
	folder.WorldPivot = cf
	folder.Parent = parent
	CollectionService:AddTag(folder, "Prop")
end

local function bush(outer, cf: CFrame, s: number, flowers: Color3?)
	prop(outer, "bush", cf, s, flowers or C.white, function(parent)
		add(parent, "E", V(5, 3.8, 4.4) * s, cf * at(0, 1.1 * s, 0), C.leaf, nil, DECOR)
		add(parent, "E", V(3.6, 3, 3.4) * s, cf * at(2 * s, 0.9 * s, 0.6 * s), C.leafLight, nil, DECOR)
		add(parent, "E", V(3.4, 2.6, 3.2) * s, cf * at(-2 * s, 0.8 * s, 0.4 * s), C.leafDark, nil, DECOR)
		if flowers then
			for i = 0, 4 do
				local a = i / 5 * math.pi * 2
				add(parent, "S", V(0.7, 0.7, 0.7) * s, cf * at(math.cos(a) * 1.9 * s, 2.3 * s, math.sin(a) * 1.6 * s), flowers, nil, DECOR)
			end
		end
	end)
end

local function flower(outer, cf: CFrame, tint: Color3)
	prop(outer, "flowers", cf, 1, tint, function(parent)
		tube(parent, 0.09, 1.6, cf * at(0, 0.8, 0), C.leafDark, nil, DECOR)
		for i = 0, 3 do
			add(parent, "E", V(0.9, 0.3, 0.5), cf * at(0, 1.6, 0) * turn(0, i * 90 + 45, 0) * at(0.4, 0, 0), tint, nil, DECOR)
		end
		add(parent, "S", V(0.45, 0.45, 0.45), cf * at(0, 1.68, 0), C.yellow, nil, DECOR)
	end)
end

local function rocks(outer, cf: CFrame, s: number)
	prop(outer, "rocks", cf, s, nil, function(parent)
		add(parent, "T", V(6, 4, 5) * s, cf * at(0, 1.6 * s, 0) * turn(4, 20, 6), C.stoneDark, M.Slate)
		add(parent, "T", V(3.6, 2.6, 3.4) * s, cf * at(3.4 * s, 1 * s, 1 * s) * turn(-6, 60, 4), C.stone, M.Slate)
	end)
end

local function lamp(outer, cf: CFrame)
	prop(outer, "lamp", cf, 1, nil, function(parent)
		add(parent, "T", V(1.8, 1.2, 1.8), cf * at(0, 0.6, 0), C.navy)
		tube(parent, 0.28, 11, cf * at(0, 6, 0), C.navy)
		hoop(parent, 0.55, 0.4, cf * at(0, 3, 0), C.gold, M.Metal)
		add(parent, "O", V(3, 1.6, 3), cf * at(0, 12.9, 0), C.navy, nil, DECOR)
		local bulb = add(parent, "S", V(1.9, 1.9, 1.9), cf * at(0, 12, 0), rgb(255, 232, 178), M.Neon, DECOR)
		light(bulb, rgb(255, 222, 160), 18, 0.5)
	end)
end

local function bench(outer, cf: CFrame)
	prop(outer, "bench", cf, 1, nil, function(parent)
		for i = -1, 1 do
			add(parent, "B", V(6.4, 0.34, 0.7), cf * at(0, 1.7, i * 0.85), C.wood, M.WoodPlanks)
		end
		for i = 0, 1 do
			add(parent, "B", V(6.4, 0.7, 0.3), cf * at(0, 2.6 + i * 0.95, 1.4) * turn(12, 0, 0), C.wood, M.WoodPlanks)
		end
		for _, s in { -1, 1 } do
			add(parent, "B", V(0.5, 1.6, 2.6), cf * at(s * 2.6, 0.8, 0), C.navy, M.Metal)
			add(parent, "B", V(0.4, 2.6, 0.4), cf * at(s * 2.6, 2.7, 1.62) * turn(12, 0, 0), C.navy, M.Metal)
		end
	end)
end

---------------------------------------------------------------- props

local function crate(parent, cf: CFrame, s: number, tint: Color3?)
	loose(parent, "crate", cf, s, tint or C.wood, false, V(3.8, 3.7, 3.8), 0.35)
end
local function barrel(parent, cf: CFrame, tint: Color3, s: number?)
	loose(parent, "barrel", cf, s or 1, tint, true, V(4, 2.8, 2.8), 0.4)
end
local function cone(parent, cf: CFrame, s: number)
	loose(parent, "cone", cf, s, nil, false, V(2.1, 2.7, 2.1), 0.2)
end
local function tyre(parent, cf: CFrame, s: number)
	loose(parent, "tyre", cf, s, nil, true, V(1.3, 4.2, 4.2), 0.5)
end
local function toolChest(outer, cf: CFrame)
	prop(outer, "toolChest", cf, 1, nil, function(parent)
		add(parent, "B", V(7, 5, 3), cf * at(0, 3.1, 0), C.red)
		for i = 0, 3 do
			add(parent, "B", V(6.4, 0.9, 0.3), cf * at(0, 1.5 + i * 1.08, -1.5), rgb(255, 104, 92), nil, DECOR)
			add(parent, "B", V(3, 0.3, 0.3), cf * at(0, 1.6 + i * 1.08, -1.75), C.concrete, M.Metal, DECOR)
		end
		add(parent, "B", V(7.3, 0.5, 3.3), cf * at(0, 5.8, 0), C.dark, M.Metal)
		for _, x in { -2.8, 2.8 } do
			add(parent, "C", V(0.6, 1.1, 1.1), cf * at(x, 0.55, 0), C.rubber, M.Rubber, DECOR)
		end
	end)
end
local function monitor(outer, cf: CFrame, text: string, glow: Color3)
	prop(outer, "monitor", cf, 1, nil, function(parent)
		tube(parent, 0.4, 5, cf * at(0, 2.5, 0.4), C.dark, M.Metal)
		add(parent, "T", V(3, 0.6, 3), cf * at(0, 0.3, 0.4), C.dark, M.Metal)
		add(parent, "B", V(7, 4.6, 0.7), cf * at(0, 6.4, 0), C.navy)
		local screen = add(parent, "B", V(6.3, 3.9, 0.2), cf * at(0, 6.4, -0.38), rgb(20, 30, 50), nil, DECOR)
		sign(screen, text, glow, rgb(10, 16, 30))
	end)
end

---------------------------------------------------------------- lighting

function MapBuilder.lighting()
	local L = Lighting :: any
	-- Newer switches first; an older Studio simply keeps its defaults.
	for name, value in { LightingStyle = "Realistic", PrioritizeLightingQuality = true } do
		pcall(function()
			L[name] = if name == "LightingStyle" then (Enum :: any).LightingStyle[value] else value
		end)
	end
	-- Late afternoon: long soft shadows and a warm key light against a cool sky.
	L.ClockTime = 15.6
	L.GeographicLatitude = 34
	L.Brightness = 3
	L.ExposureCompensation = 0.05
	L.Ambient = rgb(84, 92, 112)
	L.OutdoorAmbient = rgb(118, 130, 156)
	L.ColorShift_Top = rgb(255, 228, 186)
	L.EnvironmentDiffuseScale = 1
	L.EnvironmentSpecularScale = 1
	L.ShadowSoftness = 0.18
	local function effect(class: string, props)
		local x = Instance.new(class :: any) :: any
		for key, value in props do
			x[key] = value
		end
		x.Name = "Forge" .. class
		x.Parent = Lighting
	end
	effect("Atmosphere", { Density = 0.3, Offset = 0.12, Color = rgb(206, 222, 244), Decay = rgb(126, 150, 196), Glare = 0.35, Haze = 1.4 })
	effect("BloomEffect", { Intensity = 0.7, Size = 30, Threshold = 1.5 })
	effect("SunRaysEffect", { Intensity = 0.09, Spread = 0.8 })
	effect("ColorCorrectionEffect", { Brightness = 0.01, Contrast = 0.14, Saturation = 0.12, TintColor = rgb(255, 250, 242) })
	-- Blurs only the far horizon, like a real lens. The client turns it off for fast graphics.
	effect("DepthOfFieldEffect", { FarIntensity = 0.16, NearIntensity = 0, FocusDistance = 90, InFocusRadius = 170 })
	local clouds = Instance.new("Clouds")
	clouds.Cover = 0.56
	clouds.Density = 0.62
	clouds.Color = rgb(255, 250, 244)
	clouds.Parent = workspace.Terrain
end

---------------------------------------------------------------- island

local BAYS, BAY_RADIUS, PLAZA = 8, 156, 62
MapBuilder.BayCount = BAYS

-- Where hangar n sits, facing the plaza. Extra players get a second, outer ring.
function MapBuilder.bayFrame(n: number): CFrame
	-- Ten directions: the arena gate takes the first and the leaderboards the sixth.
	local ring = if n <= BAYS then 0 else 1 + (n - BAYS - 1) // 10
	local direction = if ring == 0 then (if n <= 4 then n else n + 1) else (n - BAYS - 1) % 10 + 0.5
	local angle = direction / 10 * math.pi * 2
	return CFrame.Angles(0, -angle, 0) * CFrame.new(0, 0, -(BAY_RADIUS + ring * 96)) * CFrame.Angles(0, math.pi, 0)
end

local function terrain()
	local T = workspace.Terrain
	T:SetMaterialColor(M.Grass, rgb(104, 186, 74))
	T:SetMaterialColor(M.LeafyGrass, rgb(88, 168, 66))
	T:SetMaterialColor(M.Sand, rgb(244, 222, 164))
	T:SetMaterialColor(M.Rock, rgb(146, 142, 140))
	T:SetMaterialColor(M.Pavement, rgb(196, 192, 184))
	T.WaterColor = rgb(34, 168, 206)
	T.WaterTransparency = 0.55
	T.WaterReflectance = 0.6
	T.WaterWaveSize = 0.18
	T.WaterWaveSpeed = 9
	T:FillBlock(at(0, -22, 0), V(1500, 24, 1500), M.Water)
	T:FillBlock(at(0, -44, 0), V(1500, 20, 1500), M.Sand)
	T:FillCylinder(at(0, -24, 0), 32, 330, M.Sand)
	T:FillCylinder(at(0, -20, 0), 40, 300, M.Grass)
	-- Rolling hills around the rim, kept clear of the hangars.
	local rng = Random.new(11)
	for i = 1, 26 do
		local a = i / 26 * math.pi * 2
		local r = rng:NextNumber(262, 284)
		local size = rng:NextNumber(26, 44)
		T:FillBall(V(math.cos(a) * r, -size * 0.52, math.sin(a) * r), size, if i % 3 == 0 then M.LeafyGrass else M.Grass)
	end
	-- Distant rocky islands give the horizon some depth.
	for i = 1, 11 do
		local a = i / 11 * math.pi * 2 + 0.3
		local r = rng:NextNumber(470, 610)
		local size = rng:NextNumber(36, 70)
		local pos = V(math.cos(a) * r, -14, math.sin(a) * r)
		T:FillBall(pos, size, M.Rock)
		T:FillBall(pos + V(size * 0.5, size * 0.3, 0), size * 0.7, M.Rock)
		T:FillBall(pos + V(0, size * 0.5, size * 0.1), size * 0.66, M.Grass)
	end
	-- Solid ground under paving, so grass blades do not poke through.
	T:FillCylinder(at(0, -4, 0), 8, PLAZA + 2, M.Pavement)
	for n = 1, BAYS do
		local cf = MapBuilder.bayFrame(n)
		T:FillBlock(cf * at(0, -4, 0), V(72, 8, 68), M.Pavement)
		T:FillBlock(cf * at(0, -4, -64), V(16, 8, 66), M.Pavement)
	end
end

---------------------------------------------------------------- shops

local STATIONS = {
	{ page = "Upgrades", title = "UPGRADES", tint = C.green, angle = 54, icon = "bolt" },
	{ page = "Garage", title = "PARTS SHOP", tint = C.blue, angle = 90, icon = "gear" },
	{ page = "Repair", title = "REPAIR", tint = C.orange, angle = 126, icon = "wrench" },
	{ page = "Crafting", title = "COMPOUND FORGE", tint = C.red, angle = 234, icon = "forge" },
	{ page = "Elements", title = "ELEMENT LAB", tint = C.purple, angle = 270, icon = "flask" },
	{ page = "Play", title = "REWARDS", tint = C.pink, angle = 306, icon = "gift" },
}

local ICONS = {}
function ICONS.gear(m, cf)
	add(m, "R", V(1.2, 6, 6), cf * turn(0, 90, 0), C.gold, M.Metal, DECOR)
	add(m, "C", V(0.8, 4.6, 4.6), cf * turn(0, 90, 0), C.steel, M.Metal, DECOR)
	for i = 0, 7 do
		add(m, "B", V(1.5, 1.5, 1.2), cf * turn(0, 0, i * 45) * at(0, 3.3, 0), C.gold, M.Metal, DECOR)
	end
end
function ICONS.bolt(m, cf)
	add(m, "W", V(1.2, 4, 2.4), cf * at(-0.5, 1.7, 0) * turn(0, 90, 0), C.yellow, nil, DECOR)
	add(m, "W", V(1.2, 4, 2.4), cf * at(0.5, -1.7, 0) * turn(180, 90, 0), C.yellow, nil, DECOR)
end
function ICONS.wrench(m, cf)
	local c = cf * turn(0, 0, 40)
	add(m, "B", V(1.3, 5, 0.9), c, C.steel, M.Metal, DECOR)
	for _, y in { -3, 3 } do
		add(m, "B", V(3, 1.2, 1), c * at(0, y, 0), C.steel, M.Metal, DECOR)
		for _, x in { -1, 1 } do
			add(m, "B", V(1, 1.8, 1), c * at(x, y + math.sign(y) * 1.1, 0), C.steel, M.Metal, DECOR)
		end
	end
end
function ICONS.forge(m, cf)
	add(m, "T", V(5, 3.6, 5), cf * at(0, -0.8, 0) * turn(180, 0, 0), C.dark, M.Metal, DECOR)
	local melt = tube(m, 2.1, 0.5, cf * at(0, 1, 0), rgb(255, 128, 36), M.Neon, DECOR)
	light(melt, rgb(255, 140, 60), 24, 1.6)
	emitter(melt, "fire_main.dds", { Color = ColorSequence.new(rgb(255, 180, 70), rgb(255, 70, 30)), Size = NumberSequence.new(3, 0.4), Lifetime = NumberRange.new(0.6, 1.1), Speed = NumberRange.new(4, 7), Rate = 16, EmissionDirection = Enum.NormalId.Right, LightEmission = 0.8, Transparency = NumberSequence.new(0.3, 1) })
end
function ICONS.flask(m, cf)
	add(m, "S", V(4.8, 4.8, 4.8), cf * at(0, -0.8, 0), C.glass, M.Glass, { solid = false, Transparency = 0.45 })
	add(m, "S", V(3.8, 3.8, 3.8), cf * at(0, -1.1, 0), rgb(186, 110, 255), M.Neon, DECOR)
	tube(m, 0.9, 3, cf * at(0, 2.6, 0), C.glass, M.Glass, { solid = false, Transparency = 0.4 })
	hoop(m, 1.3, 0.5, cf * at(0, 4.1, 0), C.gold, M.Metal)
	emitter(tube(m, 0.3, 0.3, cf * at(0, 4.4, 0), C.purple, M.Neon, DECOR), "sparkles_main.dds", { Color = ColorSequence.new(rgb(214, 160, 255)), Size = NumberSequence.new(0.8, 0), Lifetime = NumberRange.new(1, 2), Speed = NumberRange.new(2, 4), Rate = 8, EmissionDirection = Enum.NormalId.Right, SpreadAngle = Vector2.new(30, 30), LightEmission = 1 })
end
function ICONS.gift(m, cf)
	add(m, "B", V(4.6, 3.8, 4.6), cf * at(0, -0.6, 0), C.pink, nil, DECOR)
	add(m, "B", V(5.1, 1.1, 5.1), cf * at(0, 1.7, 0), rgb(255, 158, 200), nil, DECOR)
	add(m, "B", V(1, 5, 5.2), cf * at(0, -0.1, 0), C.yellow, nil, DECOR)
	for _, s in { -1, 1 } do
		add(m, "R", V(0.8, 2.2, 1.6), cf * at(s, 3, 0) * turn(0, 90, s * 35), C.yellow, nil, DECOR)
	end
end

local function stall(parent, station, onStation)
	local cf = CFrame.Angles(0, -math.rad(station.angle), 0) * at(0, 0.6, -46) * turn(0, 180, 0)
	local m = Instance.new("Model")
	m.Name = station.page .. "Station"
	local pale = station.tint:Lerp(Color3.new(1, 1, 1), 0.45)
	add(m, "B", V(20, 1, 15), cf * at(0, 0.3, 1), C.stone, M.Concrete)
	add(m, "B", V(19, 0.5, 14), cf * at(0, 1, 1), C.wood, M.WoodPlanks)
	-- Counter
	add(m, "B", V(15, 3.4, 2.6), cf * at(0, 2.8, -3.6), pale)
	add(m, "B", V(16, 0.7, 3.6), cf * at(0, 4.8, -3.7), C.wood, M.WoodPlanks)
	for i = -2, 2 do
		add(m, "B", V(2.2, 2.4, 0.4), cf * at(i * 2.8, 2.7, -4.9), station.tint, nil, DECOR)
	end
	-- Posts, back wall and shelves
	for _, x in { -8.4, 8.4 } do
		for _, z in { -4.4, 6 } do
			add(m, "B", V(1, 12, 1), cf * at(x, 7, z), C.white)
			add(m, "B", V(1.5, 1.2, 1.5), cf * at(x, 1.7, z), station.tint, nil, DECOR)
		end
	end
	add(m, "B", V(16, 10, 0.8), cf * at(0, 6, 6.2), pale)
	for _, y in { 4.4, 7.6 } do
		add(m, "B", V(14, 0.5, 2.2), cf * at(0, y, 4.9), C.wood, M.WoodPlanks, DECOR)
		for i = -2, 2 do
			local tint = ({ C.red, C.yellow, C.teal, C.blue, C.purple })[(i + y // 1) % 5 + 1]
			add(m, ({ "B", "S", "H" })[(i + y // 1) % 3 + 1], V(1.5, 1.5, 1.5), cf * at(i * 2.7, y + 1, 4.8) * turn(0, 90, 0), tint, nil, DECOR)
		end
	end
	-- Striped awning with a scalloped edge
	for i = 0, 8 do
		local tint = if i % 2 == 0 then station.tint else C.cloth
		add(m, "B", V(2.2, 0.5, 14.4), cf * at((i - 4) * 2.2, 14, 0) * turn(-14, 0, 0), tint, M.Fabric, DECOR)
		add(m, "C", V(0.5, 2.2, 2.2), cf * at((i - 4) * 2.2, 12.1, -7) * turn(0, 90, 0), tint, M.Fabric, DECOR)
	end
	board(m, 15, 3.6, cf * at(0, 18.2, -4.4), station.title, station.tint)
	for _, x in { -6, 6 } do
		tube(m, 0.3, 4, cf * at(x, 15.6, -3.8), C.navy, nil, DECOR)
	end
	-- The icon turns on each player's screen, so its blocks must stay as they are.
	local icon = Instance.new("Model")
	icon.Name = "Icon"
	local before = #MapBuilder.polishable
	ICONS[station.icon](icon, cf * at(0, 24, -4))
	while #MapBuilder.polishable > before do
		table.remove(MapBuilder.polishable)
	end
	icon.WorldPivot = cf * at(0, 24, -4)
	icon.Parent = m
	CollectionService:AddTag(icon, "Spin")
	local bulb = add(m, "E", V(1.4, 1, 1.4), cf * at(0, 12.4, 1), rgb(255, 236, 190), M.Neon, DECOR)
	light(bulb, rgb(255, 226, 170), 20, 0.9)
	crate(m, cf * at(11.8, 0, -1) * turn(0, 14, 0), 0.8)
	barrel(m, cf * at(-12, 0, 0), station.tint)

	local spot = add(m, "B", V(1, 1, 1), cf * at(0, 5, -5), C.white, nil, { solid = false, Transparency = 1 })
	local prompt = Instance.new("ProximityPrompt")
	prompt.ObjectText = station.title
	prompt.ActionText = "Open"
	prompt.MaxActivationDistance = 14
	prompt.RequiresLineOfSight = false
	prompt.Triggered:Connect(function(player)
		onStation(player, station.page)
	end)
	prompt.Parent = spot
	m.Parent = parent
end

local function arenaGate(parent, onStation)
	local cf = at(0, 0, -96) * turn(0, 180, 0)
	local m = Instance.new("Model")
	m.Name = "ArenaStation"
	for i = 0, 2 do
		add(m, "B", V(50 - i * 5, 1.2, 26 - i * 5), cf * at(0, 0.6 + i * 1.2, 0), if i % 2 == 0 then C.stone else C.stoneDark, M.Concrete)
	end
	for _, s in { -1, 1 } do
		add(m, "B", V(8, 32, 9), cf * at(s * 17, 19, 1), C.navy)
		add(m, "B", V(9.4, 3, 10.4), cf * at(s * 17, 5, 1), C.red)
		add(m, "B", V(9.4, 2, 10.4), cf * at(s * 17, 30, 1), C.gold, M.Metal, DECOR)
		add(m, "T", V(9, 7, 10), cf * at(s * 17, 38.4, 1), C.red, nil, DECOR)
		add(m, "B", V(2, 18, 0.6), cf * at(s * 17, 17.5, -3.6), C.red, M.Neon, DECOR)
		add(m, "B", V(5, 14, 0.4), cf * at(s * 25, 17, 0), C.red, M.Fabric, DECOR)
		add(m, "B", V(5.6, 0.7, 0.8), cf * at(s * 25, 24, 0), C.gold, M.Metal, DECOR)
		add(m, "H", V(0.6, 3.4, 3.4), cf * at(s * 25, 18, -0.4) * turn(0, 90, 0), C.gold, M.Metal, DECOR)
		-- Crossed giant swords over the arch
		add(m, "B", V(1.8, 20, 0.7), cf * at(s * 4.6, 45, -1) * turn(0, 0, s * -38), C.concrete, M.Metal, DECOR)
		add(m, "B", V(5, 1.2, 1.2), cf * at(s * 10.2, 38, -1) * turn(0, 0, s * -38), C.gold, M.Metal, DECOR)
		local flame = tube(m, 2, 1.6, cf * at(s * 17, 42.4, 1), rgb(255, 150, 50), M.Neon, DECOR)
		emitter(flame, "fire_main.dds", { Color = ColorSequence.new(rgb(255, 196, 80), rgb(255, 70, 30)), Size = NumberSequence.new(5, 0.6), Lifetime = NumberRange.new(0.7, 1.3), Speed = NumberRange.new(6, 10), Rate = 22, EmissionDirection = Enum.NormalId.Right, LightEmission = 0.8, Transparency = NumberSequence.new(0.2, 1) })
	end
	add(m, "B", V(44, 7, 8), cf * at(0, 34, 1), C.navy)
	board(m, 32, 5, cf * at(0, 34, -3.4), "BATTLE ARENA", C.red, C.white)
	-- The swirling portal
	add(m, "R", V(1.4, 27, 27), cf * at(0, 17, 1) * turn(0, 90, 0), C.gold, M.Metal, DECOR)
	local portal = add(m, "C", V(0.5, 23, 23), cf * at(0, 17, 1) * turn(0, 90, 0), rgb(255, 92, 70), M.ForceField, { solid = false, Transparency = 0.1 })
	add(m, "C", V(0.3, 20, 20), cf * at(0, 17, 1.4) * turn(0, 90, 0), rgb(255, 140, 80), M.Neon, { solid = false, Transparency = 0.55 })
	light(portal, rgb(255, 120, 80), 40, 2)
	emitter(portal, "sparkles_main.dds", { Color = ColorSequence.new(rgb(255, 220, 130), rgb(255, 90, 60)), Size = NumberSequence.new(1.2, 0), Lifetime = NumberRange.new(1, 2), Speed = NumberRange.new(3, 7), Rate = 24, SpreadAngle = Vector2.new(180, 180), LightEmission = 1 })
	local spot = add(m, "B", V(1, 1, 1), cf * at(0, 7, -5), C.white, nil, { solid = false, Transparency = 1 })
	local prompt = Instance.new("ProximityPrompt")
	prompt.ObjectText, prompt.ActionText = "BATTLE ARENA", "Enter"
	prompt.MaxActivationDistance = 20
	prompt.RequiresLineOfSight = false
	prompt.Triggered:Connect(function(player)
		onStation(player, "Arena")
	end)
	prompt.Parent = spot
	m.Parent = parent
end

---------------------------------------------------------------- hub

-- onStation(player, pageName) runs when someone uses a shop. Returns the leaderboard labels.
function MapBuilder.hub(onStation)
	local hub = Instance.new("Folder")
	hub.Name = "Hub"
	hub.Parent = workspace
	terrain()

	-- Plaza paving in rings
	tube(hub, PLAZA, 0.6, at(0, 0.1, 0), C.stone, M.Cobblestone)
	hoop(hub, PLAZA + 1.4, 1.4, at(0, 0.3, 0), C.white, M.Concrete)
	tube(hub, 33, 0.66, at(0, 0.12, 0), rgb(226, 206, 170), M.Pavement)
	hoop(hub, 34, 0.74, at(0, 0.12, 0), C.orange, M.Concrete)
	for i = 0, 15 do
		add(hub, "B", V(1.6, 0.7, 26), CFrame.Angles(0, (i + 0.5) / 16 * math.pi * 2, 0) * at(0, 0.11, -47), rgb(226, 220, 206), M.Concrete)
	end

	-- Fountain, with a golden robot placed on top by the server entry script
	tube(hub, 17, 2.4, at(0, 1.2, 0), C.white, M.Concrete)
	hoop(hub, 17.8, 1, at(0, 2.5, 0), C.stone, M.Concrete)
	tube(hub, 15.6, 0.4, at(0, 2.5, 0), rgb(70, 196, 236), M.Glass, { Transparency = 0.25 })
	tube(hub, 8, 6, at(0, 3, 0), C.stone, M.Concrete)
	hoop(hub, 8.8, 1, at(0, 5.7, 0), C.gold, M.Metal)
	tube(hub, 7, 1.4, at(0, 6.6, 0), C.white, M.Concrete)
	for i = 0, 7 do
		local cf = CFrame.Angles(0, i / 8 * math.pi * 2, 0) * at(0, 2.8, -12)
		local jet = tube(hub, 0.5, 0.8, cf, C.gold, M.Metal, DECOR)
		emitter(jet, "smoke_main.dds", { Color = ColorSequence.new(rgb(214, 244, 255)), Size = NumberSequence.new(0.5, 1.5), Lifetime = NumberRange.new(0.9, 1.1), Speed = NumberRange.new(17, 19), Rate = 28, Acceleration = V(0, -36, 0), EmissionDirection = Enum.NormalId.Right, SpreadAngle = Vector2.new(4, 4), LightEmission = 0.5, Transparency = NumberSequence.new(0.45, 1) })
	end
	MapBuilder.StatueFrame = at(0, 7.3, 0)

	for _, station in STATIONS do
		stall(hub, station, onStation)
	end
	arenaGate(hub, onStation)

	-- Leaderboards across from the arena
	local boards = {}
	for i = 1, 3 do
		local cf = at((i - 2) * 25, 0, 88 - math.abs(i - 2) * 6) * turn(0, (i - 2) * -14, 0)
		for _, x in { -9, 9 } do
			add(hub, "B", V(1.6, 24, 1.6), cf * at(x, 12, 0.6), C.navy)
			add(hub, "S", V(2.4, 2.4, 2.4), cf * at(x, 24.6, 0.6), C.gold, M.Metal, DECOR)
		end
		boards[i] = board(hub, 18, 17, cf * at(0, 13, 0), "Loading...", rgb(34, 44, 74))
		add(hub, "B", V(20, 2.4, 1.6), cf * at(0, 23, 0), ({ C.gold, C.purple, C.red })[i], nil, DECOR)
	end

	-- Paths out to the hangars and the arena
	for n = 1, BAYS do
		local cf = MapBuilder.bayFrame(n)
		add(hub, "B", V(14, 0.6, 64), cf * at(0, 0.1, -62), rgb(226, 206, 170), M.Pavement)
		for _, s in { -1, 1 } do
			add(hub, "B", V(1, 1, 58), cf * at(s * 7.5, 0.3, -60), C.white, M.Concrete)
			lamp(hub, cf * at(s * 10.5, 0, -40))
			bush(hub, cf * at(s * 13, 0, -52), 0.9, ({ C.pink, C.yellow, C.red, C.purple })[n % 4 + 1])
			for i = 0, 3 do
				flower(hub, cf * at(s * (9.5 + i % 2), 0, -46 + -i * 3), ({ C.pink, C.white, C.yellow, C.purple })[(n + i) % 4 + 1])
			end
		end
	end
	for i = 0, 7 do
		bench(hub, CFrame.Angles(0, (i + 0.5) / 8 * math.pi * 2, 0) * at(0, 0.4, 24) * turn(0, 0, 0))
	end

	-- Trees, rocks and bushes, kept away from paths and hangars
	local rng = Random.new(7)
	local placed = 0
	for _ = 1, 900 do
		if placed >= 78 then
			break
		end
		local a, r = rng:NextNumber(0, math.pi * 2), rng:NextNumber(82, 252)
		local pos = V(math.cos(a) * r, 0, math.sin(a) * r)
		local clear = (pos - V(0, 0, -100)).Magnitude > 46 and (pos - V(0, 0, 90)).Magnitude > 48
		for n = 1, BAYS do
			local p = MapBuilder.bayFrame(n):PointToObjectSpace(pos)
			if (math.abs(p.X) < 42 and math.abs(p.Z) < 42) or (math.abs(p.X) < 18 and p.Z < 0) then
				clear = false
			end
		end
		if clear then
			placed += 1
			local cf = CFrame.new(pos) * CFrame.Angles(0, rng:NextNumber(0, 6), 0)
			if placed % 7 == 0 then
				rocks(hub, cf, rng:NextNumber(0.8, 1.7))
			elseif placed % 5 == 0 then
				bush(hub, cf, rng:NextNumber(1, 1.7), ({ C.pink, C.yellow, C.white })[placed % 3 + 1])
			else
				tree(hub, cf, rng:NextNumber(0.95, 1.7), rng, ({ "oak", "pine", "oak", "blossom" })[placed % 4 + 1])
			end
		end
	end
	return boards
end

---------------------------------------------------------------- hangars

--[[
	Builds hangar n. Returns:
	  robotFrame  floor position for the robot's feet, facing the plaza
	  spawn       SpawnLocation in front of it
	  touch       invisible box around the robot, for clicks and the prompt
	  setOwner(name?, tint)
]]
function MapBuilder.bay(n: number)
	local cf = MapBuilder.bayFrame(n)
	local m = Instance.new("Model")
	m.Name = "Bay_" .. n
	local tint = ({ C.blue, C.red, C.green, C.purple, C.orange, C.teal, C.pink, C.yellow })[(n - 1) % 8 + 1]
	local pale = tint:Lerp(Color3.new(1, 1, 1), 0.55)

	if n > BAYS then
		-- Extra hangars stand further out: clear the hills and trees first.
		workspace.Terrain:FillBlock(cf * at(0, 30, -8), V(76, 60, 84), M.Air)
		workspace.Terrain:FillBlock(cf * at(0, -4, -8), V(76, 8, 84), M.Pavement)
		for _, thing in (workspace:FindFirstChild("Hub") :: Instance):GetChildren() do
			if thing.Name == "Tree" and ((thing :: Model):GetPivot().Position - cf.Position).Magnitude < 62 then
				thing:Destroy()
			end
		end
	end

	-- Floor
	add(m, "B", V(68, 1, 62), cf * at(0, 0.1, 0), C.concrete, M.Concrete)
	add(m, "B", V(64, 0.3, 58), cf * at(0, 0.6, 0), rgb(214, 218, 224), M.SmoothPlastic, { Reflectance = 0.06 })
	for i = -9, 9 do
		add(m, "B", V(1.9, 0.12, 3.4), cf * at(i * 3.4, 0.74, -27), if i % 2 == 0 then C.yellow else C.dark, nil, DECOR)
	end
	for _, x in { -21, 21 } do
		add(m, "B", V(0.8, 0.12, 48), cf * at(x, 0.74, 0), tint, nil, DECOR)
	end
	-- Turntable
	tube(m, 15, 1.2, cf * at(0, 1, 2), C.dark, M.Metal)
	hoop(m, 15.8, 0.9, cf * at(0, 1.1, 2), C.steel, M.Metal)
	hoop(m, 14, 0.4, cf * at(0, 1.5, 2), tint, M.Neon)
	tube(m, 9.4, 0.3, cf * at(0, 1.56, 2), C.steel, M.DiamondPlate)
	for i = 0, 7 do
		add(m, "B", V(1.1, 0.5, 2.2), cf * at(0, 1.55, 2) * CFrame.Angles(0, i / 8 * math.pi * 2, 0) * at(0, 0, -11.7), C.yellow, nil, DECOR)
	end

	-- Shell: back wall, sides, ribs and a glazed roof
	add(m, "B", V(62, 38, 2), cf * at(0, 19, 27), pale)
	add(m, "B", V(62, 9, 2.4), cf * at(0, 4.6, 26.9), tint)
	for i = -2, 2 do
		add(m, "B", V(9, 20, 0.8), cf * at(i * 11.4, 22, 25.8), C.white, nil, DECOR)
		add(m, "B", V(7.6, 18.6, 0.4), cf * at(i * 11.4, 22, 25.3), C.glass, M.Glass, { solid = false, Transparency = 0.25, Reflectance = 0.2 })
		add(m, "B", V(0.5, 18.6, 0.6), cf * at(i * 11.4, 22, 25.1), C.white, nil, DECOR)
		add(m, "B", V(7.6, 0.5, 0.6), cf * at(i * 11.4, 22, 25.1), C.white, nil, DECOR)
	end
	for _, s in { -1, 1 } do
		add(m, "B", V(2, 38, 34), cf * at(s * 31, 19, 10), pale)
		add(m, "B", V(2.4, 9, 34.4), cf * at(s * 30.9, 4.6, 10), tint)
		for i = 0, 3 do
			add(m, "B", V(3, 39, 3), cf * at(s * 31, 19.5, -8 + i * 11.6), C.white)
			add(m, "B", V(3.8, 3, 3.8), cf * at(s * 31, 1.8, -8 + i * 11.6), C.dark, M.Metal, DECOR)
		end
		-- Roof slopes with skylights
		add(m, "B", V(33, 1.4, 40), cf * at(s * 15.6, 42.4, 9) * turn(0, 0, s * -13), tint)
		add(m, "B", V(20, 1.6, 9), cf * at(s * 15.6, 42.5, 17) * turn(0, 0, s * -13), C.glass, M.Glass, { solid = false, Transparency = 0.3 })
		for i = 0, 3 do
			add(m, "B", V(33.6, 1, 1.4), cf * at(s * 15.6, 41.4, -8 + i * 11.6) * turn(0, 0, s * -13), C.white, M.Metal, DECOR)
		end
		-- Work lights aimed at the robot
		local head = add(m, "T", V(5, 3, 5), cf * at(s * 19, 36.6, -7) * turn(-26, 0, s * 22), C.dark, M.Metal, DECOR)
		local face = add(m, "B", V(4, 0.3, 4), head.CFrame * at(0, -1.6, 0), rgb(255, 246, 222), M.Neon, DECOR)
		local spot = Instance.new("SpotLight")
		spot.Face = Enum.NormalId.Bottom
		spot.Angle, spot.Range, spot.Brightness, spot.Color = 80, 52, 2.4, rgb(255, 240, 214)
		spot.Parent = face
		-- Gantry towers with yellow rails
		for _, z in { -2, 8 } do
			for _, x in { 18, 24 } do
				add(m, "B", V(0.9, 27, 0.9), cf * at(s * x, 14, z + 2), C.steel, M.Metal)
			end
		end
		for _, y in { 10, 19, 27 } do
			add(m, "B", V(7.4, 0.7, 12), cf * at(s * 21, y, 5), C.dark, M.DiamondPlate)
			for _, h in { 1.5, 3 } do
				add(m, "B", V(0.4, 0.4, 12), cf * at(s * 24.4, y + h, 5), C.yellow, nil, DECOR)
				add(m, "B", V(7.4, 0.4, 0.4), cf * at(s * 21, y + h, -0.8), C.yellow, nil, DECOR)
			end
		end
		for i = 0, 1 do
			add(m, "B", V(0.5, 12.6, 0.5), cf * at(s * 24, 5.6 + i * 9, 5) * turn(if i == 0 then 48 else -48, 0, 0), C.steel, M.Metal, DECOR)
		end
		-- Hoses hanging from the gantry
		for i = 0, 2 do
			tube(m, 0.35, 8, cf * at(s * (17.6 - i * 0.2), 22 - i, 3 + i * 2) * turn(0, 0, s * 12), ({ C.red, C.rubber, C.blue })[i + 1], M.Rubber, DECOR)
		end
	end
	add(m, "B", V(4, 2, 42), cf * at(0, 46, 9), C.white)
	-- Overhead crane
	add(m, "B", V(58, 2, 2.4), cf * at(0, 37.6, 13), C.yellow, M.Metal)
	add(m, "B", V(5, 2.6, 4), cf * at(8, 36.4, 13), C.dark, M.Metal, DECOR)
	tube(m, 0.2, 7, cf * at(8, 32, 13), C.rubber, M.Metal, DECOR)
	add(m, "H", V(1, 2.6, 2.6), cf * at(8, 28.4, 13), C.yellow, M.Metal, DECOR)
	add(m, "R", V(0.7, 2.8, 2.8), cf * at(8, 26.2, 13), C.steel, M.Metal, DECOR)

	-- Name sign over the door
	add(m, "B", V(60, 1.6, 2), cf * at(0, 38.4, -10), C.white)
	local label = board(m, 38, 7.4, cf * at(0, 44, -11), "OPEN HANGAR", tint)
	for i = -4, 4 do
		add(m, "S", V(1.3, 1.3, 1.3), cf * at(i * 4.6, 48.6, -11.4), rgb(255, 238, 170), M.Neon, DECOR)
	end

	-- Workshop clutter
	toolChest(m, cf * at(-24, 0.7, -14) * turn(0, 90, 0))
	monitor(m, cf * at(22, 0.7, -13) * turn(0, -58, 0), "ALL SYSTEMS\nREADY", rgb(120, 255, 190))
	monitor(m, cf * at(27, 0.7, -5) * turn(0, -80, 0), "POWER\n|||||||||", rgb(110, 214, 255))
	crate(m, cf * at(-25, 0.7, -22) * turn(0, 12, 0), 1.1)
	crate(m, cf * at(-25.4, 4.7, -22) * turn(0, 34, 0), 0.8, tint)
	crate(m, cf * at(-20.6, 0.7, -22.6) * turn(0, -8, 0), 0.8)
	for i = 0, 2 do
		barrel(m, cf * at(25 + (i % 2) * 2.4, 0.7, -23 + i * 2.6), ({ C.blue, C.red, C.yellow })[i + 1])
	end
	for i = 0, 2 do -- tyre stack
		tyre(m, cf * at(-15, 0.75 + i * 1.36, 21), 1)
	end
	for _, x in { -11, -8, 26 } do
		cone(m, cf * at(x, 0.75, -24), 1)
	end
	add(m, "B", V(16, 0.7, 4), cf * at(10, 4.6, 22.6), C.wood, M.WoodPlanks)
	for _, x in { 3, 17 } do
		add(m, "B", V(0.8, 4, 3.4), cf * at(x, 2.5, 22.6), C.dark, M.Metal)
	end
	for i = 0, 4 do
		add(m, ({ "H", "B", "C", "R", "H" })[i + 1], V(0.9, 1.2, 1.2), cf * at(4.4 + i * 2.7, 5.5, 22.4) * turn(0, 0, 90), ({ C.yellow, C.red, C.steel, C.gold, C.blue })[i + 1], M.Metal, DECOR)
	end

	local spawnPad = Instance.new("SpawnLocation")
	spawnPad.Name = "BaySpawn"
	spawnPad.Anchored, spawnPad.CanCollide, spawnPad.Transparency = true, false, 1
	spawnPad.Size = V(6, 1, 6)
	spawnPad.CFrame = cf * at(0, 0.6, -38) * turn(0, 180, 0)
	spawnPad.Duration = 0
	spawnPad.Neutral = true
	spawnPad.Enabled = true
	spawnPad.Parent = m

	local touch = add(m, "B", V(20, 26, 14), cf * at(0, 14.6, 2), C.white, nil, { Transparency = 1, CanCollide = false, CanTouch = false })
	touch.Name = "RobotTouch"
	m.Parent = workspace:FindFirstChild("Hub")

	return {
		model = m,
		robotFrame = cf * at(0, 1.72, 2),
		spawn = spawnPad,
		touch = touch,
		setOwner = function(name: string?)
			label.Text = if name then `{name:upper()}'S ROBOT` else "OPEN HANGAR"
		end,
	}
end

---------------------------------------------------------------- arenas (miniature: a person is about 2.2 studs)

local builders = {}

local function car(outer, cf: CFrame, tint: Color3, solid: boolean)
	prop(outer, "car", cf, 1, tint, function(f)
		local x = { solid = solid }
		add(f, "B", V(4.6, 1.5, 9.6), cf * at(0, 1.4, 0), tint, nil, x)
		add(f, "T", V(4.2, 1.7, 5.4), cf * at(0, 2.9, 0.5), rgb(44, 56, 74), M.Glass, DECOR)
		add(f, "B", V(3.1, 0.34, 3.6), cf * at(0, 3.75, 0.5), tint, nil, DECOR)
		for _, s in { -1, 1 } do
			for _, z in { -2.9, 2.9 } do
				add(f, "C", V(0.8, 1.9, 1.9), cf * at(s * 2.1, 0.95, z), C.rubber, M.Rubber, DECOR)
				add(f, "C", V(0.86, 1, 1), cf * at(s * 2.1, 0.95, z), C.steel, M.Metal, DECOR)
			end
			add(f, "B", V(0.9, 0.5, 0.3), cf * at(s * 1.6, 1.6, -4.8), rgb(255, 240, 200), M.Neon, DECOR)
		end
		add(f, "B", V(4.7, 0.5, 0.5), cf * at(0, 0.95, -4.8), C.steel, M.Metal, DECOR)
	end)
end

local function container(outer, cf: CFrame, tint: Color3)
	prop(outer, "container", cf, 1, tint, function(f)
		add(f, "B", V(16, 6.6, 6.6), cf * at(0, 3.3, 0), tint, M.Metal)
		for i = -6, 6 do
			for _, s in { -1, 1 } do
				add(f, "B", V(0.5, 5.6, 0.34), cf * at(i * 1.15, 3.3, s * 3.35), tint:Lerp(Color3.new(), 0.16), M.Metal, DECOR)
			end
		end
		for _, y in { 0.4, 6.3 } do
			add(f, "B", V(16.4, 0.7, 7), cf * at(0, y, 0), tint:Lerp(Color3.new(1, 1, 1), 0.2), M.Metal, DECOR)
		end
	end)
end

function builders.Scrapyard(f, o: CFrame, size: number)
	add(f, "B", V(size, 4, size), o * at(0, -2, 0), rgb(206, 164, 112), M.Ground)
	tube(f, 26, 0.16, o * at(0, 0.02, 0), rgb(186, 142, 94), M.Sand, DECOR)
	for _, s in { 1, -1 } do
		container(f, o * at(25 * s, 0, 11 * s) * turn(0, 20, 0), if s == 1 then C.red else C.teal)
		container(f, o * at(25 * s, 6.7, 11 * s) * turn(0, 36, 0), if s == 1 then C.blue else C.orange)
		car(f, o * at(-20 * s, 0, 16 * s) * turn(0, -30, 0), C.yellow, true)
		car(f, o * at(-20 * s, 3.9, 16 * s) * turn(0, -12, 4), C.pink, true)
		car(f, o * at(6 * s, 0, 32 * s) * turn(0, 70, 0), C.green, true)
		for i = 0, 3 do
			tyre(f, o * at(-37 * s, i * 1.36, -8 * s), 1)
		end
		barrel(f, o * at(36 * s, 0, -14 * s), C.red)
		barrel(f, o * at(39 * s, 0, -12 * s), C.blue)
	end
	-- Compacted scrap cube in the middle
	add(f, "B", V(9, 9, 9), o * at(0, 4.5, 0) * turn(0, 45, 0), C.steel, M.CorrodedMetal)
	for i = 0, 3 do
		add(f, "B", V(6.4, 6.4, 0.8), o * turn(0, 45 + i * 90, 0) * at(0, 4.5, -4.5) * turn(0, 0, i * 11), ({ C.red, C.yellow, C.blue, C.green })[i + 1], M.CorrodedMetal, DECOR)
	end
	add(f, "B", V(9.8, 0.8, 9.8), o * at(0, 8.8, 0) * turn(0, 45, 0), C.dark, M.Metal, DECOR)
	return C.orange
end

function builders.Foundry(f, o: CFrame, size: number)
	add(f, "B", V(size, 4, size), o * at(0, -2, 0), rgb(92, 88, 100), M.Slate)
	for i = -4, 4 do
		add(f, "B", V(size, 0.1, 0.5), o * at(0, 0.03, i * 12.6), rgb(70, 66, 78), nil, DECOR)
	end
	local melt = add(f, "B", V(size, 0.24, 7), o * at(0, 0.08, 0), rgb(255, 118, 30), M.Neon, DECOR)
	emitter(melt, "fire_main.dds", { Color = ColorSequence.new(rgb(255, 190, 80), rgb(255, 70, 20)), Size = NumberSequence.new(2.4, 0.2), Lifetime = NumberRange.new(0.6, 1.2), Speed = NumberRange.new(2, 5), Rate = 60, EmissionDirection = Enum.NormalId.Top, LightEmission = 0.8, Transparency = NumberSequence.new(0.35, 1) })
	for _, s in { 1, -1 } do
		add(f, "B", V(size, 0.8, 1), o * at(0, 0.3, 4 * s), C.dark, M.Metal, DECOR)
		add(f, "B", V(14, 1, 12), o * at(26 * s, 0.6, 0), C.steel, M.DiamondPlate)
		add(f, "B", V(26, 5, 14), o * at(0, 2.5, 28 * s), rgb(116, 112, 126), M.Metal)
		add(f, "B", V(26.6, 0.8, 14.6), o * at(0, 4.6, 28 * s), C.yellow, nil, DECOR)
		add(f, "B", V(25.4, 0.7, 13.4), o * at(0, 4.72, 28 * s), C.dark, M.DiamondPlate, DECOR)
		for i = -2, 2 do
			add(f, "B", V(2.6, 2.6, 0.4), o * at(i * 5, 2.3, 28 * s - 7.1 * s), rgb(255, 130, 40), M.Neon, DECOR)
			add(f, "B", V(0.4, 2.8, 0.6), o * at(i * 5, 2.3, 28 * s - 7.3 * s), C.dark, M.Metal, DECOR)
		end
		add(f, "W", V(14, 5, 12), o * at(19 * s, 2.5, 28 * s) * turn(0, -90 * s, 0), C.steel, M.DiamondPlate)
		-- Crucible on a pillar
		prop(f, "crucible", o * at(-30 * s, 0, 16 * s) * turn(0, 45, 0), 1, nil, function(p)
			local base = o * at(-30 * s, 0, 16 * s) * turn(0, 45, 0)
			add(p, "B", V(6, 16, 6), base * at(0, 8, 0), rgb(126, 72, 62), M.Brick)
			add(p, "T", V(8.4, 5, 8.4), base * at(0, 18, 0) * turn(180, 0, 0), C.dark, M.Metal, DECOR)
		end)
		light(tube(f, 3.7, 0.4, o * at(-30 * s, 20, 16 * s), rgb(255, 140, 40), M.Neon, DECOR), rgb(255, 140, 60), 30, 1.6)
		for i = 0, 2 do
			add(f, "C", V(30, 1.6, 1.6), o * at(33 * s, 1 + i * 1.9, -36 * s), ({ C.red, C.steel, C.yellow })[i + 1], M.Metal, DECOR)
		end
		add(f, "B", V(30, 5.4, 1.4), o * at(33 * s, 2.7, -36 * s), C.dark, nil, { Transparency = 1 })
	end
	return rgb(255, 120, 40)
end

function builders.Cryo(f, o: CFrame, size: number)
	add(f, "B", V(size, 4, size), o * at(0, -2, 0), rgb(222, 240, 250), M.Snow)
	tube(f, 30, 0.2, o * at(0, 0.03, 0), rgb(164, 222, 246), M.Ice, { solid = false, Reflectance = 0.15 })
	for i = 0, 7 do
		local a = i / 8 * math.pi * 2
		local r = if i % 2 == 0 then 20 else 36
		local cf = o * at(math.cos(a) * r, 0, math.sin(a) * r) * turn(0, i * 27, 0)
		prop(f, "iceShard", cf, 1, nil, function(p)
			add(p, "T", V(5.6, 17, 5.6), cf * at(0, 8.4, 0), rgb(134, 218, 250), M.Ice, { Reflectance = 0.12 })
			add(p, "T", V(3, 10, 3), cf * at(3, 4.4, 0.6) * turn(0, 30, -17), rgb(178, 236, 255), M.Ice, DECOR)
			add(p, "T", V(2.6, 7, 2.6), cf * at(-2.8, 3, -1) * turn(12, 10, 20), rgb(198, 242, 255), M.Ice, DECOR)
			add(p, "E", V(11, 3, 10), cf * at(0, 0.2, 0), rgb(250, 253, 255), M.Snow, DECOR)
		end)
	end
	add(f, "B", V(12, 4, 12), o * at(0, 2, 0) * turn(0, 45, 0), rgb(176, 228, 250), M.Glacier)
	add(f, "E", V(15, 3, 15), o * at(0, 4, 0), rgb(250, 253, 255), M.Snow, DECOR)
	local crystal = add(f, "T", V(4, 9, 4), o * at(0, 9, 0) * turn(0, 45, 0), rgb(120, 230, 255), M.Neon, { solid = false, Transparency = 0.15 })
	light(crystal, rgb(130, 230, 255), 34, 1.6)
	emitter(add(f, "B", V(size, 1, size), o * at(0, 40, 0), C.white, nil, { solid = false, Transparency = 1 }), "sparkles_main.dds", { Color = ColorSequence.new(rgb(255, 255, 255)), Size = NumberSequence.new(0.35), Lifetime = NumberRange.new(7, 9), Speed = NumberRange.new(4, 6), Rate = 90, EmissionDirection = Enum.NormalId.Bottom, SpreadAngle = Vector2.new(20, 20) })
	return rgb(110, 220, 255)
end

function builders.Orbital(f, o: CFrame, size: number)
	tube(f, size / 2 + 12, 4, o * at(0, -2, 0), rgb(82, 88, 126), M.Metal)
	for i, r in { 57, 43, 30, 16 } do
		hoop(f, r, 0.14 + i * 0.02, o * at(0, 0.03, 0), if i % 2 == 0 then rgb(106, 112, 156) else rgb(140, 110, 255), if i % 2 == 0 then M.Metal else M.Neon)
	end
	for i = 0, 5 do
		local a = i / 6 * math.pi * 2
		local cf = o * at(math.cos(a) * 30, 0, math.sin(a) * 30) * CFrame.Angles(0, math.pi / 2 - a, 0)
		add(f, "B", V(10, 7, 3), cf * at(0, 3.5, 0), rgb(222, 226, 240))
		add(f, "B", V(8.6, 1, 3.3), cf * at(0, 5.2, 0), rgb(120, 230, 255), M.Neon, DECOR)
		for _, s in { -1, 1 } do
			add(f, "T", V(2.4, 8.4, 4.4), cf * at(s * 5, 4.2, 0), C.navy, nil, DECOR)
			add(f, "B", V(0.4, 5, 4.6), cf * at(s * 5, 3.6, 0), rgb(160, 120, 255), M.Neon, DECOR)
		end
	end
	tube(f, 4, 3, o * at(0, 1.5, 0), C.navy)
	add(f, "B", V(5, 12, 5), o * at(0, 6, 0), C.navy, nil, { Transparency = 1 })
	local core = add(f, "S", V(6.4, 6.4, 6.4), o * at(0, 8, 0), rgb(150, 120, 255), M.Neon, DECOR)
	light(core, rgb(160, 130, 255), 50, 2)
	add(f, "R", V(0.8, 10.5, 10.5), o * at(0, 8, 0) * turn(0, 0, 62), C.gold, M.Metal, DECOR)
	add(f, "R", V(0.6, 12.6, 12.6), o * at(0, 8, 0) * turn(0, 40, 118), C.white, M.Metal, DECOR)
	-- A ringed planet hangs over the far stand
	add(f, "S", V(150, 150, 150), o * at(260, 130, -420), rgb(255, 150, 110), M.SmoothPlastic, { solid = false, CastShadow = false })
	add(f, "R", V(3, 270, 270), o * at(260, 130, -420) * turn(0, 0, 72), rgb(255, 214, 160), M.SmoothPlastic, { solid = false, CastShadow = false })
	return rgb(160, 124, 255)
end

-- Returns { folder, floorY, spawns = { CFrame, CFrame } }
function MapBuilder.arena(definition, slot: number)
	local origin = V((slot - 1) * Config.Match.ArenaSpacing, Config.Match.ArenaHeight, 1500)
	local folder = Instance.new("Folder")
	folder.Name = "Arena_" .. slot
	local size = definition.size
	local o = CFrame.new(origin)
	local glow = builders[definition.id](folder, o, size)
	local half = size / 2
	local rng = Random.new(slot * 13 + size)
	-- Loose clutter near the walls for robots and blasts to throw around
	for i = 0, 7 do
		local spot = o * CFrame.Angles(0, i / 8 * math.pi * 2 + 0.2, 0) * at(rng:NextNumber(-5, 5), 0.1, -(half - 9)) * turn(0, rng:NextNumber(0, 360), 0)
		if i % 4 == 0 then
			crate(folder, spot, 0.8, glow)
		elseif i % 4 == 2 then
			cone(folder, spot, 0.9)
		else
			barrel(folder, spot, if i % 4 == 1 then C.red else C.steel, 0.8)
		end
	end
	add(folder, "B", V(size + 74, 6, size + 74), o * at(0, -5.2, 0), C.navy, M.Concrete)

	for i = 0, 3 do
		local side = o * CFrame.Angles(0, i * math.pi / 2, 0)
		-- Boards around the pitch, then an invisible wall
		add(folder, "B", V(size + 2, 4, 1.6), side * at(0, 2, -half - 0.6), C.navy)
		add(folder, "B", V(size + 2, 0.6, 1.9), side * at(0, 4.2, -half - 0.6), glow, M.Neon, DECOR)
		for x = -3, 3 do
			local panel = add(folder, "B", V(size / 7 - 1, 2.6, 0.3), side * at(x * size / 7, 2, -half + 0.3) * turn(0, 180, 0), if x % 2 == 0 then glow:Lerp(C.navy, 0.35) else C.white, nil, DECOR)
			if x % 2 == 0 then
				sign(panel, if x == 0 then "ROBOT FORGE" else definition.name:upper(), C.white)
			end
		end
		add(folder, "B", V(size, 90, 2), side * at(0, 45, -half - 1.5), glow, M.SmoothPlastic, { Transparency = 1, CastShadow = false })
		-- Stands with a crowd
		for tier = 0, 3 do
			local stand = add(folder, "B", V(size + 8 + tier * 12, 3, 6), side * at(0, 3 + tier * 3, -half - 6 - tier * 6), if tier % 2 == 0 then rgb(96, 110, 150) else rgb(78, 90, 128), nil, DECOR)
			-- The crowd itself is drawn by each player's device (see World), so it costs no network.
			stand:SetAttribute("Seats", 15 + tier)
			stand:SetAttribute("Width", size + tier * 10)
			stand:SetAttribute("Seed", i * 4 + tier + 1)
			CollectionService:AddTag(stand, "Stand")
		end
		add(folder, "B", V(size + 58, 22, 2), side * at(0, 8, -half - 29), rgb(62, 72, 108), nil, DECOR)
		add(folder, "B", V(size + 60, 1.4, 3), side * at(0, 19.4, -half - 29), glow, nil, DECOR)
		for x = -3, 3 do
			local pole = side * at(x * size / 6.4, 19, -half - 29)
			tube(folder, 0.25, 9, pole * at(0, 4.5, 0), C.white, M.Metal, DECOR)
			add(folder, "B", V(5, 3, 0.3), pole * at(2.6, 7.2, 0) * turn(0, 8, 0), if x % 2 == 0 then glow else C.white, M.Fabric, DECOR)
		end
		-- Floodlight tower
		local tower = side * at(half + 17, 0, -half - 17) * turn(0, 135, 0)
		add(folder, "B", V(2.4, 44, 2.4), tower * at(0, 20, 0), C.white, M.Metal, DECOR)
		add(folder, "B", V(14, 9, 1.6), tower * at(0, 45, 0) * turn(24, 0, 0), C.navy, nil, DECOR)
		for px = -1, 1 do
			for py = 0, 1 do
				local bulb = add(folder, "C", V(0.6, 3.6, 3.6), tower * at(0, 45, 0) * turn(24, 0, 0) * at(px * 4.4, py * 4.2 - 2.1, 0.9) * turn(0, 90, 0), rgb(255, 250, 232), M.Neon, DECOR)
				if px == 0 and py == 0 then
					local spot = Instance.new("SpotLight")
					spot.Face = Enum.NormalId.Left
					spot.Angle, spot.Range, spot.Brightness, spot.Color = 100, 60, 1.6, rgb(255, 246, 226)
					spot.Parent = bulb
				end
			end
		end
	end
	folder.Parent = workspace
	local gap = half - 13
	return {
		folder = folder,
		floorY = origin.Y,
		spawns = {
			CFrame.lookAt(origin + V(6, 5, gap), origin + V(6, 5, 0)),
			CFrame.lookAt(origin + V(-6, 5, -gap), origin + V(-6, 5, 0)),
		},
	}
end

return MapBuilder
