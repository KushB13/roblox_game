-- Builds the hub (the Forge) and battle arenas from code.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)

local MapBuilder = {}

local M = Enum.Material
local function color(r, g, b)
	return Color3.fromRGB(r, g, b)
end

local function block(parent, name: string, size: Vector3, cf: CFrame, tint: Color3, material, extra)
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.Size = size
	part.CFrame = cf
	part.Color = tint
	part.Material = material or M.Metal
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	for key, value in extra or {} do
		(part :: any)[key] = value
	end
	part.Parent = parent
	return part
end

local function light(part: BasePart, tint: Color3, range: number, brightness: number)
	local l = Instance.new("PointLight")
	l.Color, l.Range, l.Brightness = tint, range, brightness
	l.Parent = part
end

local function sign(part: BasePart, text: string, tint: Color3, face)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face or Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBlack
	label.TextScaled = true
	label.TextColor3 = tint
	label.Text = text
	label.Parent = gui
	gui.Parent = part
	return label
end

---------------------------------------------------------------- lighting

function MapBuilder.lighting()
	Lighting.ClockTime = 19.2
	Lighting.Brightness = 2
	Lighting.Ambient = color(84, 88, 108)
	Lighting.OutdoorAmbient = color(92, 90, 110)
	Lighting.EnvironmentDiffuseScale = 0.5
	Lighting.EnvironmentSpecularScale = 0.7
	local atmosphere = Instance.new("Atmosphere")
	atmosphere.Density = 0.26
	atmosphere.Color = color(150, 140, 160)
	atmosphere.Decay = color(90, 70, 80)
	atmosphere.Haze = 1.2
	atmosphere.Parent = Lighting
	local bloom = Instance.new("BloomEffect")
	bloom.Intensity = 0.5
	bloom.Size = 20
	bloom.Threshold = 1.4
	bloom.Parent = Lighting
end

---------------------------------------------------------------- hub

local STATIONS = {
	{ page = "Garage", title = "ROBOT GARAGE", tint = color(70, 225, 255) },
	{ page = "Upgrades", title = "UPGRADES", tint = color(150, 255, 80) },
	{ page = "Elements", title = "ELEMENT LAB", tint = color(184, 96, 255) },
	{ page = "Crafting", title = "COMPOUND FORGE", tint = color(255, 122, 172) },
	{ page = "Arena", title = "BATTLE ARENA", tint = color(255, 62, 74) },
	{ page = "Repair", title = "REPAIR STATION", tint = color(255, 176, 46) },
}

MapBuilder.HubSpawn = CFrame.new(0, 6, 26)

-- onStation(player, pageName) runs when someone uses a station.
function MapBuilder.hub(onStation)
	local hub = Instance.new("Folder")
	hub.Name = "Hub"
	hub.Parent = workspace

	local plate, dark, trim = color(66, 70, 82), color(38, 40, 48), color(226, 104, 38)
	block(hub, "Floor", Vector3.new(170, 2, 170), CFrame.new(0, -1, 0), plate, M.DiamondPlate)
	for i = -3, 3 do
		block(hub, "Seam", Vector3.new(170, 0.1, 0.5), CFrame.new(0, 0.03, i * 24), dark, M.Metal)
		block(hub, "Seam", Vector3.new(0.5, 0.1, 170), CFrame.new(i * 24, 0.03, 0), dark, M.Metal)
	end
	-- Walls with glowing trim
	for i = 0, 3 do
		local turn = CFrame.Angles(0, i * math.pi / 2, 0)
		block(hub, "Wall", Vector3.new(170, 34, 3), turn * CFrame.new(0, 17, -85), dark, M.Metal)
		block(hub, "Trim", Vector3.new(166, 0.6, 0.4), turn * CFrame.new(0, 8, -83.3), trim, M.Neon)
		block(hub, "Guard", Vector3.new(170, 60, 2), turn * CFrame.new(0, 60, -85), dark, M.Metal, { Transparency = 1 })
		for x = -3, 3 do
			block(hub, "Pillar", Vector3.new(4, 36, 4), turn * CFrame.new(x * 26, 18, -82.5), plate, M.Metal)
		end
	end

	-- The First Forge: centrepiece crucible
	block(hub, "ForgeBase", Vector3.new(3, 26, 26), CFrame.new(0, 1.5, 0) * CFrame.Angles(0, 0, math.pi / 2), dark, M.Slate, { Shape = Enum.PartType.Cylinder })
	block(hub, "ForgeBowl", Vector3.new(5, 18, 18), CFrame.new(0, 5, 0) * CFrame.Angles(0, 0, math.pi / 2), color(88, 60, 48), M.CorrodedMetal, { Shape = Enum.PartType.Cylinder })
	local melt = block(hub, "Melt", Vector3.new(0.6, 15.5, 15.5), CFrame.new(0, 7.4, 0) * CFrame.Angles(0, 0, math.pi / 2), color(255, 120, 30), M.Neon, { Shape = Enum.PartType.Cylinder })
	light(melt, color(255, 140, 60), 55, 2.4)
	local embers = Instance.new("ParticleEmitter")
	embers.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	embers.Color = ColorSequence.new(color(255, 200, 90), color(255, 80, 20))
	embers.Size = NumberSequence.new(0.5, 0)
	embers.Lifetime = NumberRange.new(2, 4)
	embers.Speed = NumberRange.new(4, 9)
	embers.Rate = 14
	embers.SpreadAngle = Vector2.new(40, 40)
	embers.EmissionDirection = Enum.NormalId.Right
	embers.LightEmission = 1
	embers.Parent = melt
	for i = 0, 2 do
		local cf = CFrame.Angles(0, i * math.pi * 2 / 3, 0) * CFrame.new(0, 15, -13) * CFrame.Angles(math.rad(-18), 0, 0)
		block(hub, "ForgeArm", Vector3.new(2.4, 30, 2.4), cf, plate, M.Metal)
	end

	local title = block(hub, "Title", Vector3.new(70, 12, 1), CFrame.new(0, 25, -79.8) * CFrame.Angles(0, math.pi, 0), dark, M.Metal, { Transparency = 1 })
	sign(title, "ROBOT FORGE", color(255, 150, 60))

	-- Six stations around the forge
	for i, station in STATIONS do
		local angle = (i - 1) / #STATIONS * math.pi * 2 + math.pi / 6
		local cf = CFrame.Angles(0, angle, 0) * CFrame.new(0, 0, -58)
		local model = Instance.new("Model")
		model.Name = station.page .. "Station"
		block(model, "Pad", Vector3.new(0.6, 16, 16), cf * CFrame.new(0, 0.3, 4) * CFrame.Angles(0, 0, math.pi / 2), dark, M.Metal, { Shape = Enum.PartType.Cylinder })
		block(model, "Ring", Vector3.new(0.3, 17, 17), cf * CFrame.new(0, 0.12, 4) * CFrame.Angles(0, 0, math.pi / 2), station.tint, M.Neon, { Shape = Enum.PartType.Cylinder })
		block(model, "Back", Vector3.new(17, 12, 2), cf * CFrame.new(0, 6, -5), plate, M.Metal)
		block(model, "Left", Vector3.new(2, 14, 7), cf * CFrame.new(-9, 7, -3), dark, M.Metal)
		block(model, "Right", Vector3.new(2, 14, 7), cf * CFrame.new(9, 7, -3), dark, M.Metal)
		block(model, "Glow", Vector3.new(16, 0.4, 0.4), cf * CFrame.new(0, 2, -3.9), station.tint, M.Neon)
		local banner = block(model, "Banner", Vector3.new(18, 4, 1.2), cf * CFrame.new(0, 14, -4) * CFrame.Angles(0, math.pi, 0), dark, M.Metal)
		sign(banner, station.title, station.tint)
		local desk = block(model, "Console", Vector3.new(7, 3.4, 2), cf * CFrame.new(0, 1.7, -2.6), dark, M.Metal)
		block(model, "Screen", Vector3.new(6.4, 0.2, 1.6), cf * CFrame.new(0, 3.5, -2.6) * CFrame.Angles(math.rad(14), 0, 0), station.tint, M.Neon)
		light(desk, station.tint, 22, 1.3)
		local prompt = Instance.new("ProximityPrompt")
		prompt.ObjectText = station.title
		prompt.ActionText = "Open"
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = 16
		prompt.RequiresLineOfSight = false
		prompt.Triggered:Connect(function(player)
			onStation(player, station.page)
		end)
		prompt.Parent = desk
		model.Parent = hub
	end

	-- Leaderboard screens on the wall facing the spawn
	local boards = {}
	for i = 1, 3 do
		local screen = block(hub, "Board" .. i, Vector3.new(18, 13, 1), CFrame.new((i - 2) * 26, 11, 80.5), color(18, 20, 26), M.SmoothPlastic)
		boards[i] = sign(screen, "Loading...", color(220, 230, 240))
		boards[i].Font = Enum.Font.GothamBold
	end

	-- Scrap piles for texture
	local rng = Random.new(4)
	for _ = 1, 26 do
		local side = rng:NextInteger(0, 3)
		local at = CFrame.Angles(0, side * math.pi / 2, 0) * CFrame.new(rng:NextNumber(-74, 74), 1, -75)
		block(hub, "Scrap", Vector3.new(rng:NextNumber(1, 4), rng:NextNumber(1, 3), rng:NextNumber(1, 4)), at * CFrame.Angles(rng:NextNumber(0, 3), rng:NextNumber(0, 3), 0), if rng:NextNumber() < 0.5 then color(110, 70, 48) else plate, M.CorrodedMetal)
	end
	return boards
end

---------------------------------------------------------------- arenas

local builders = {}

local function rock(parent, at: Vector3, size: Vector3, tint, material, spin: number)
	return block(parent, "Cover", size, CFrame.new(at) * CFrame.Angles(0, math.rad(spin), 0), tint, material)
end

function builders.Scrapyard(f, o: Vector3, size: number)
	block(f, "Floor", Vector3.new(size, 4, size), CFrame.new(o - Vector3.new(0, 2, 0)), color(92, 78, 64), M.Ground)
	for _, s in { 1, -1 } do
		rock(f, o + Vector3.new(24 * s, 4, 10 * s), Vector3.new(12, 8, 6), color(140, 58, 42), M.CorrodedMetal, 20)
		rock(f, o + Vector3.new(24 * s, 10, 10 * s), Vector3.new(10, 4, 6), color(60, 92, 120), M.CorrodedMetal, 35)
		rock(f, o + Vector3.new(-20 * s, 3, 16 * s), Vector3.new(16, 6, 4), color(110, 100, 88), M.Concrete, -30)
		rock(f, o + Vector3.new(0, 2.5, 30 * s), Vector3.new(10, 5, 5), color(150, 120, 60), M.CorrodedMetal, 0)
	end
	rock(f, o + Vector3.new(0, 5, 0), Vector3.new(9, 10, 9), color(86, 88, 96), M.DiamondPlate, 45)
	return color(255, 176, 90)
end

function builders.Foundry(f, o: Vector3, size: number)
	block(f, "Floor", Vector3.new(size, 4, size), CFrame.new(o - Vector3.new(0, 2, 0)), color(54, 50, 54), M.Basalt)
	block(f, "Channel", Vector3.new(size, 0.2, 7), CFrame.new(o + Vector3.new(0, 0.1, 0)), color(255, 104, 26), M.Neon, { CanCollide = false })
	for _, s in { 1, -1 } do
		block(f, "Bridge", Vector3.new(14, 1, 12), CFrame.new(o + Vector3.new(26 * s, 0.6, 0)), color(90, 92, 100), M.DiamondPlate)
		block(f, "Deck", Vector3.new(26, 5, 14), CFrame.new(o + Vector3.new(0, 2.5, 28 * s)), color(84, 80, 86), M.Metal)
		local ramp = Instance.new("WedgePart")
		ramp.Name = "Ramp"
		ramp.Anchored = true
		ramp.Size = Vector3.new(14, 5, 12)
		ramp.CFrame = CFrame.new(o + Vector3.new(20 * s, 2.5, 28 * s)) * CFrame.Angles(0, math.rad(-90 * s), 0)
		ramp.Color = color(100, 96, 102)
		ramp.Material = M.DiamondPlate
		ramp.Parent = f
		rock(f, o + Vector3.new(-30 * s, 7, 16 * s), Vector3.new(6, 14, 6), color(74, 56, 50), M.Slate, 45)
	end
	return color(255, 96, 30)
end

function builders.Cryo(f, o: Vector3, size: number)
	block(f, "Floor", Vector3.new(size, 4, size), CFrame.new(o - Vector3.new(0, 2, 0)), color(168, 200, 216), M.Glacier)
	for i = 0, 7 do
		local a = i / 8 * math.pi * 2
		local r = if i % 2 == 0 then 20 else 36
		rock(f, o + Vector3.new(math.cos(a) * r, 8, math.sin(a) * r), Vector3.new(5, 16, 5), color(150, 226, 246), M.Ice, i * 27)
	end
	rock(f, o + Vector3.new(0, 2, 0), Vector3.new(12, 4, 12), color(206, 234, 244), M.Glacier, 45)
	return color(120, 230, 255)
end

function builders.Orbital(f, o: Vector3, size: number)
	block(f, "Floor", Vector3.new(4, size, size), CFrame.new(o - Vector3.new(0, 2, 0)) * CFrame.Angles(0, 0, math.pi / 2), color(44, 48, 72), M.Metal, { Shape = Enum.PartType.Cylinder })
	block(f, "RingA", Vector3.new(0.2, 60, 60), CFrame.new(o + Vector3.new(0, 0.06, 0)) * CFrame.Angles(0, 0, math.pi / 2), color(120, 90, 255), M.Neon, { Shape = Enum.PartType.Cylinder, CanCollide = false })
	block(f, "RingB", Vector3.new(0.24, 57, 57), CFrame.new(o + Vector3.new(0, 0.08, 0)) * CFrame.Angles(0, 0, math.pi / 2), color(34, 38, 58), M.Metal, { Shape = Enum.PartType.Cylinder, CanCollide = false })
	for i = 0, 5 do
		local a = i / 6 * math.pi * 2
		rock(f, o + Vector3.new(math.cos(a) * 30, 3.5, math.sin(a) * 30), Vector3.new(10, 7, 3), color(96, 102, 140), M.Metal, 90 - math.deg(a))
	end
	rock(f, o + Vector3.new(0, 6, 0), Vector3.new(5, 12, 5), color(160, 140, 255), M.Glass, 45)
	return color(160, 120, 255)
end

-- Returns { folder, floorY, spawns = { CFrame, CFrame } }
function MapBuilder.arena(definition, slot: number)
	local origin = Vector3.new((slot - 1) * Config.Match.ArenaSpacing, Config.Match.ArenaHeight, 1500)
	local folder = Instance.new("Folder")
	folder.Name = "Arena_" .. slot
	local size = definition.size
	local glow = builders[definition.id](folder, origin, size)
	local half = size / 2
	for i = 0, 3 do
		local turn = CFrame.new(origin) * CFrame.Angles(0, i * math.pi / 2, 0)
		block(folder, "Rail", Vector3.new(size, 3, 1.5), turn * CFrame.new(0, 1.5, -half), color(44, 46, 54), M.Metal)
		block(folder, "RailGlow", Vector3.new(size, 0.4, 0.4), turn * CFrame.new(0, 3.2, -half), glow, M.Neon)
		block(folder, "Barrier", Vector3.new(size, 90, 2), turn * CFrame.new(0, 45, -half - 1), glow, M.ForceField, { Transparency = 0.97, CastShadow = false })
		local lamp = block(folder, "Lamp", Vector3.new(3, 3, 3), turn * CFrame.new(half - 5, 24, -half + 5), glow, M.Neon, { CanCollide = false })
		light(lamp, glow, 60, 1.6)
	end
	folder.Parent = workspace
	local gap = half - 13
	return {
		folder = folder,
		floorY = origin.Y,
		spawns = {
			CFrame.lookAt(origin + Vector3.new(6, 5, gap), origin + Vector3.new(6, 5, 0)),
			CFrame.lookAt(origin + Vector3.new(-6, 5, -gap), origin + Vector3.new(-6, 5, 0)),
		},
	}
end

return MapBuilder
