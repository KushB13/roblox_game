--[[
	Detailed machine geometry for every robot part, built with MeshForge.

	Most parts start from the shape rows in PartVisuals: each block becomes a bevelled armour plate
	with seams and bolts, and marked groups (hands, knees, lenses, vents) become proper mechanisms.
	Weapons are modelled by hand below. Left arms and legs are built mirrored.
]]
local Forge = require(script.Parent.MeshForge)
local PartVisuals = require(script.Parent.PartVisuals)

local V = Vector3.new
local RobotMeshes = {}

local BEND = -1.5 -- shapes centred below this move with the elbow or knee
local rad = math.rad
local STAND = CFrame.Angles(0, 0, math.pi / 2) -- turns the X axis upright (+X points up)
local HANG = CFrame.Angles(0, 0, -math.pi / 2) -- +X points down
local AHEAD = CFrame.Angles(0, math.pi / 2, 0) -- +X points forward (-Z)

-- Placement helper that mirrors for the left side.
local function spot(k, x: number, y: number, z: number, rx: number?, ry: number?, rz: number?): CFrame
	return CFrame.new(x * k.side, y, z) * CFrame.Angles(rad(rx or 0), rad((ry or 0) * k.side), rad((rz or 0) * k.side))
end
local function point(k, x: number, y: number, z: number): Vector3
	return V(x * k.side, y, z)
end
local function hose(k, role: string, radius: number, points: { { number } }, ribs: boolean?)
	local path = {}
	for i, p in points do
		path[i] = point(k, p[1], p[2], p[3])
	end
	Forge.tube(k, role, path, radius, { ribs = ribs, steps = if ribs then 5 else 3 })
end
---------------------------------------------------------------- shared mechanisms

local MECH = {}

function MECH.eye(k, a)
	Forge.lens(k, a[4], CFrame.new(a[1], a[2], a[3]))
end
function MECH.vent(k, a)
	local back = a[3] > 0
	Forge.vent(k, a[4], a[5], a[6], CFrame.new(a[1], a[2], a[3]) * (if back then CFrame.Angles(0, math.pi, 0) else CFrame.new()), if a[7] then "G" else "A")
end
function MECH.piston(k, a)
	local half = a[4] / 2
	Forge.ram(k, V(a[1], a[2] + half, a[3]), V(a[1], a[2] - half, a[3]), a[5] / 2)
end

function MECH.neck(k)
	for i = 0, 3 do
		Forge.ring(k, if i % 2 == 0 then "K" else "D", 0.17, 0.56 - i * 0.03, 0.3, CFrame.new(0, -0.36 + i * 0.17, 0.05) * STAND)
	end
	Forge.lathe(k, "A", { { -0.1, 0.4 }, { -0.1, 0.62 }, { -0.05, 0.68 }, { 0.05, 0.68 }, { 0.1, 0.6 }, { 0.1, 0.4 } }, CFrame.new(0, -0.4, 0.05) * STAND)
	for _, s in { -1, 1 } do
		Forge.ram(k, V(0.62 * s, -0.42, 0.42), V(0.55 * s, 0.32, 0.3), 0.075)
		Forge.tube(k, "K", { V(0.3 * s, -0.4, 0.68), V(0.42 * s, -0.1, 0.86), V(0.36 * s, 0.35, 0.7) }, 0.06)
	end
end

function MECH.frame(k)
	-- Stacked spine discs, pelvis casting, shoulder axle.
	for i = 0, 4 do
		Forge.ring(k, if i % 2 == 0 then "D" else "K", 0.19, 0.86 - i * 0.02, 0.4, CFrame.new(0, -1.6 + i * 0.19, 0) * STAND)
	end
	Forge.box(k, "D", V(2.3, 0.62, 1.45), CFrame.new(0, -1.68, 0))
	Forge.plate(k, "S", { { -0.62, 0.3 }, { -0.38, -0.42 }, { 0.38, -0.42 }, { 0.62, 0.3 } }, 0.26, CFrame.new(0, -1.62, -0.84), 0.82)
	Forge.plate(k, "S", { { -0.62, 0.3 }, { -0.38, -0.42 }, { 0.38, -0.42 }, { 0.62, 0.3 } }, 0.26, CFrame.new(0, -1.62, 0.84) * CFrame.Angles(0, math.pi, 0), 0.82)
	for _, s in { -1, 1 } do
		Forge.lathe(k, "A", { { 0, 0 }, { 0, 0.46 }, { 0.12, 0.5 }, { 0.2, 0.5 }, { 0.26, 0.44 }, { 0.26, 0.26, nil, 0.4 }, { 0.2, 0.2, nil, 0.4 }, { 0.2, 0 } }, CFrame.new(1.12 * s, -1.6, 0) * CFrame.Angles(0, if s > 0 then 0 else math.pi, 0))
		-- Shoulder bearing housings
		Forge.lathe(k, "D", { { 0, 0 }, { 0, 0.62 }, { 0.2, 0.62 }, { 0.24, 0.54, nil, 0.4 }, { 0.32, 0.54, nil, 0.4 }, { 0.36, 0.62 }, { 0.5, 0.58 }, { 0.54, 0.36, "A" }, { 0.66, 0.36, "A" }, { 0.66, 0 } }, CFrame.new(1.36 * s, 0.95, 0) * CFrame.Angles(0, if s > 0 then 0 else math.pi, 0))
		-- Waist actuators front and hoses behind
		Forge.ram(k, V(0.82 * s, -0.72, -0.62), V(0.55 * s, -1.6, -0.6), 0.12)
		Forge.tube(k, "K", { V(0.95 * s, -0.5, 0.75), V(1.22 * s, -0.95, 0.95), V(0.8 * s, -1.5, 0.72) }, 0.1, { ribs = true, steps = 6 })
	end
end

function MECH.shoulder(k)
	Forge.ball(k, "D", V(0.98, 0.98, 0.98), spot(k, 0.02, 0, 0))
	Forge.lathe(k, "A", { { -0.06, 0.2 }, { -0.06, 0.5 }, { 0, 0.56 }, { 0.1, 0.56 }, { 0.14, 0.46, "D" }, { 0.2, 0.3 }, { 0.2, 0 } }, spot(k, 0.92, 0, 0) * (if k.side < 0 then CFrame.Angles(0, math.pi, 0) else CFrame.new()))
	-- Biceps ram behind the arm and a power hose in front
	Forge.ram(k, point(k, 0.35, -0.25, 0.5), point(k, 0.35, -1.36, 0.34), 0.13)
	hose(k, "K", 0.07, { { 0.62, -0.2, -0.5 }, { 0.86, -0.75, -0.52 }, { 0.66, -1.4, -0.28 } }, true)
end

-- One jointed finger.
local function finger(k, x: number, y: number, z: number, spread: number, curl: number, length: number)
	local base = spot(k, x, y, z, curl, 0, spread)
	Forge.cylinder(k, "A", 0.24, 0.1, base, false)
	Forge.box(k, "D", V(0.18, length * 0.56, 0.22), base * CFrame.new(0, -length * 0.3, 0), false, { 1.15, 1.1 })
	local mid = base * CFrame.new(0, -length * 0.6, 0) * CFrame.Angles(rad(26), 0, 0)
	Forge.cylinder(k, "A", 0.23, 0.085, mid, false)
	Forge.box(k, "A", V(0.17, length * 0.46, 0.2), mid * CFrame.new(0, -length * 0.25, 0), false, { 1.2, 1.25 })
	Forge.box(k, "K", V(0.14, length * 0.3, 0.05), mid * CFrame.new(0, -length * 0.27, 0.11), false)
end

local function elbow(k)
	Forge.lathe(k, "D", { { -0.52, 0 }, { -0.52, 0.2, "A" }, { -0.46, 0.28 }, { -0.38, 0.34 }, { -0.22, 0.34, nil, 0.45 }, { -0.2, 0.28, "K" }, { 0.2, 0.28, "D", 0.45 }, { 0.22, 0.34 }, { 0.38, 0.34 }, { 0.46, 0.28 }, { 0.52, 0.2, "A" }, { 0.52, 0 } }, spot(k, 0.35, -1.45, 0))
	for _, s in { -1, 1 } do
		Forge.bolt(k, point(k, 0.35 + 0.52 * s, -1.45, 0), V(s * k.side, 0, 0), 0.13)
	end
end

function MECH.hand(k)
	elbow(k)
	-- Wrist
	Forge.lathe(k, "D", { { -0.32, 0 }, { -0.32, 0.36, "A" }, { -0.24, 0.42, "A" }, { -0.14, 0.42, "K", 0.7 }, { -0.12, 0.34, "K" }, { 0.02, 0.34, "D" }, { 0.04, 0.4 }, { 0.16, 0.38 }, { 0.18, 0 } }, spot(k, 0.35, -2.56, 0) * HANG)
	-- Palm with a knuckle guard
	Forge.box(k, "D", V(0.86, 0.46, 0.6), spot(k, 0.35, -2.84, 0), true, { 0.8, 0.85 })
	Forge.plate(k, "S", { { -0.42, 0.14 }, { -0.36, -0.2 }, { 0.36, -0.2 }, { 0.42, 0.14 }, { 0.26, 0.24 }, { -0.26, 0.24 } }, 0.12, spot(k, 0.35, -2.86, -0.35), 0.86, false)
	for i = -1, 1 do
		finger(k, 0.35 + i * 0.28, -3.04, -0.16, i * 7, 6, 0.6)
	end
	finger(k, 0.1, -2.9, 0.34, -10, -34, 0.52)
	-- Forearm tendons
	hose(k, "K", 0.05, { { 0.02, -1.9, 0.44 }, { -0.12, -2.3, 0.5 }, { 0.12, -2.7, 0.34 } })
	hose(k, "Y", 0.035, { { 0.62, -1.9, 0.44 }, { 0.82, -2.3, 0.48 }, { 0.6, -2.7, 0.34 } })
end

function MECH.hip(k)
	Forge.ball(k, "D", V(1.02, 1.02, 1.02), spot(k, 0, 0, 0))
	Forge.lathe(k, "A", { { -0.04, 0.2 }, { -0.04, 0.42 }, { 0.06, 0.48 }, { 0.14, 0.48 }, { 0.2, 0.4, "D" }, { 0.24, 0.22 }, { 0.24, 0 } }, spot(k, 0.46, 0, 0) * (if k.side < 0 then CFrame.Angles(0, math.pi, 0) else CFrame.new()))
	Forge.ram(k, point(k, 0.05, -0.1, 0.56), point(k, 0.05, -1.32, 0.42), 0.14)
end

function MECH.knee(k)
	Forge.lathe(k, "D", { { -0.58, 0 }, { -0.58, 0.22, "A" }, { -0.52, 0.32 }, { -0.42, 0.4 }, { -0.26, 0.4, nil, 0.45 }, { -0.24, 0.32, "K" }, { 0.24, 0.32, "D", 0.45 }, { 0.26, 0.4 }, { 0.42, 0.4 }, { 0.52, 0.32 }, { 0.58, 0.22, "A" }, { 0.58, 0 } }, spot(k, 0, -1.45, 0))
	for _, s in { -1, 1 } do
		Forge.bolt(k, point(k, 0.58 * s, -1.45, 0), V(s * k.side, 0, 0), 0.15)
	end
end
-- Below the knee: a ram down the calf and a cooling hose.
local function shin(k)
	Forge.ram(k, point(k, 0.05, -1.62, 0.44), point(k, 0.05, -2.52, 0.62), 0.12)
	hose(k, "K", 0.06, { { 0.42, -1.5, 0.3 }, { 0.72, -1.95, 0.42 }, { 0.5, -2.45, 0.4 } }, true)
end
MECH.elbow = elbow

---------------------------------------------------------------- weapons (right hand at the origin, business end down -Y)

local WEAPONS = {}

local function grip(k, y: number, length: number, r: number)
	local profile = { { 0, 0 }, { 0, r * 0.8 } }
	local ribs = math.floor(length / 0.16)
	for i = 0, ribs - 1 do
		local x = i / ribs * length
		table.insert(profile, { x + 0.02, r })
		table.insert(profile, { x + 0.1, r, nil, 0.55 })
		table.insert(profile, { x + 0.13, r * 0.88, nil, 0.55 })
	end
	table.insert(profile, { length, r * 0.8 })
	table.insert(profile, { length, 0 })
	Forge.lathe(k, "K", profile, CFrame.new(0, y, 0) * HANG)
end
local function scope(k, x: number, y: number, z: number, r: number)
	local at = CFrame.new(x, y, z) * HANG
	Forge.lathe(k, "D", { { -0.5, 0 }, { -0.5, r }, { -0.4, r * 1.15 }, { -0.25, r * 1.15 }, { -0.18, r * 0.8 }, { 0.2, r * 0.8 }, { 0.3, r * 1.3 }, { 0.55, r * 1.3, "A" }, { 0.58, r * 1.1, "D", 0.4 }, { 0.42, r * 0.95 } }, at)
	Forge.lathe(k, "G", { { 0.44, r * 0.96 }, { 0.5, r * 0.5 }, { 0.52, 0 } }, at)
	Forge.ring(k, "A", 0.08, r * 1.0, r * 0.7, CFrame.new(x, y, z) * HANG)
end
local function rail(k, y0: number, y1: number, z: number, w: number)
	local n = math.floor((y0 - y1) / 0.16)
	Forge.box(k, "D", V(w * 0.7, y0 - y1, 0.08), CFrame.new(0, (y0 + y1) / 2, z), false)
	for i = 0, n - 1 do
		Forge.box(k, "D", V(w, 0.09, 0.07), CFrame.new(0, y0 - 0.08 - i * 0.16, z - 0.06), false)
	end
end

-- A wrench big enough to need two hands on anything smaller.
function WEAPONS.WrenchClub(k)
	grip(k, 0.75, 1.5, 0.3)
	Forge.lathe(k, "A", { { -0.24, 0 }, { -0.24, 0.24 }, { -0.12, 0.38 }, { 0, 0.38 }, { 0.06, 0.3 }, { 0.06, 0 } }, CFrame.new(0, 0.72, 0) * HANG)
	-- I-beam shaft: two flanges and a recessed web, with lightening holes
	Forge.box(k, "P", V(0.34, 1.75, 0.3), CFrame.new(0, -1.55, 0), true)
	for _, s in { -1, 1 } do
		Forge.box(k, "D", V(0.16, 1.8, 0.56), CFrame.new(0.24 * s, -1.55, 0), true)
		for i = 0, 2 do
			Forge.bolt(k, V(0.32 * s, -0.95 - i * 0.55, 0), V(s, 0, 0), 0.08)
		end
	end
	Forge.lathe(k, "Y", { { 0, 0.3 }, { 0.02, 0.44 }, { 0.16, 0.44, "K" }, { 0.26, 0.44, "Y" }, { 0.4, 0.44, "K" }, { 0.5, 0.44, "Y" }, { 0.62, 0.44 }, { 0.64, 0.3 } }, CFrame.new(0, -0.8, 0) * HANG)
	-- Head: solid back jaw, moving front jaw, toothed faces
	Forge.plate(k, "A", { { -1.02, -0.5 }, { -0.78, -0.85 }, { 0.78, -0.85 }, { 1.02, -0.5 }, { 1.02, 0.2 }, { 0.5, 0.62 }, { -0.5, 0.62 }, { -1.02, 0.2 } }, 0.72, CFrame.new(0, -2.9, 0), 0.94)
	Forge.plate(k, "P", { { -0.6, -0.42 }, { 0.6, -0.42 }, { 0.72, 0.08 }, { 0.36, 0.42 }, { -0.36, 0.42 }, { -0.72, 0.08 } }, 0.86, CFrame.new(0, -2.86, 0), 0.94)
	Forge.plate(k, "A", { { -0.98, 0.5 }, { -1.06, -0.6 }, { -0.92, -1 }, { -0.5, -0.86 }, { -0.42, 0.5 } }, 0.66, CFrame.new(0, -3.78, 0), 0.92)
	Forge.plate(k, "A", { { 0.42, 0.5 }, { 0.34, -0.72 }, { 0.72, -1.05 }, { 1.12, -0.8 }, { 1.12, 0.5 } }, 0.66, CFrame.new(0.1, -3.7, 0), 0.92)
	for i = 0, 5 do
		Forge.box(k, "D", V(0.1, 0.09, 0.6), CFrame.new(-0.43, -3.4 - i * 0.16, 0) * CFrame.Angles(0, 0, 0.5), false)
		Forge.box(k, "D", V(0.1, 0.09, 0.6), CFrame.new(0.47, -3.3 - i * 0.16, 0) * CFrame.Angles(0, 0, -0.5), false)
	end
	-- Knurled adjuster wheel and its screw
	Forge.cylinder(k, "D", 2, 0.09, CFrame.new(0, -3.24, 0), false)
	Forge.lathe(k, "Y", { { -0.24, 0.1 }, { -0.24, 0.3 }, { -0.18, 0.36, nil, 0.6 }, { -0.12, 0.3, nil, 0.6 }, { -0.06, 0.36, nil, 0.6 }, { 0, 0.3, nil, 0.6 }, { 0.06, 0.36, nil, 0.6 }, { 0.12, 0.3, nil, 0.6 }, { 0.18, 0.36 }, { 0.24, 0.3 }, { 0.24, 0.1 } }, CFrame.new(0, -3.24, 0), { sides = 16 })
	Forge.ram(k, V(0.44, -1.3, 0.36), V(0.78, -2.6, 0.42), 0.1)
	Forge.tube(k, "K", { V(-0.2, -0.8, 0.4), V(-0.5, -1.6, 0.5), V(-0.6, -2.5, 0.44) }, 0.06)
end

-- Heavy bolt rifle: jacketed barrel, drum magazine, sight rail.
function WEAPONS.BoltCaster(k)
	Forge.box(k, "P", V(0.92, 1.7, 1.05), CFrame.new(0, -0.5, 0))
	Forge.box(k, "D", V(1.02, 0.5, 1.15), CFrame.new(0, -1.35, 0))
	Forge.plate(k, "S", { { -0.5, -0.8 }, { 0.32, -0.8 }, { 0.5, -0.5 }, { 0.5, 0.62 }, { 0.2, 0.86 }, { -0.5, 0.86 } }, 0.14, CFrame.new(0.52, -0.5, 0) * CFrame.Angles(0, -math.pi / 2, 0), 0.9)
	Forge.plate(k, "S", { { -0.5, -0.8 }, { 0.32, -0.8 }, { 0.5, -0.5 }, { 0.5, 0.62 }, { 0.2, 0.86 }, { -0.5, 0.86 } }, 0.14, CFrame.new(-0.52, -0.5, 0) * CFrame.Angles(0, math.pi / 2, 0), 0.9)
	-- Barrel with cooling fins and a vented muzzle brake
	local fins = { { 0, 0 }, { 0, 0.4 } }
	for i = 0, 6 do
		local x = 0.06 + i * 0.17
		table.insert(fins, { x, 0.4 })
		table.insert(fins, { x + 0.08, 0.4, nil, 0.4 })
		table.insert(fins, { x + 0.09, 0.27, nil, 0.4 })
		table.insert(fins, { x + 0.16, 0.27, nil, 0.8 })
	end
	table.insert(fins, { 1.3, 0.24, "A" })
	table.insert(fins, { 1.95, 0.24, "A" })
	table.insert(fins, { 1.95, 0 })
	Forge.lathe(k, "D", fins, CFrame.new(0, -1.55, 0) * HANG)
	Forge.lathe(k, "D", { { 0, 0.24 }, { 0.04, 0.38 }, { 0.12, 0.42 }, { 0.2, 0.42, nil, 0.35 }, { 0.22, 0.34, nil, 0.35 }, { 0.3, 0.34 }, { 0.32, 0.42 }, { 0.44, 0.42, "A" }, { 0.5, 0.38, "A" }, { 0.5, 0.24, "D", 0.3 }, { 0.2, 0.2 } }, CFrame.new(0, -3.2, 0) * HANG)
	Forge.lathe(k, "G", { { 0, 0.21 }, { 0, 0 } }, CFrame.new(0, -3.5, 0) * CFrame.Angles(0, 0, math.pi / 2))
	Forge.lathe(k, "G", { { 0, 0.3 }, { 0, 0.44 }, { 0.09, 0.44 }, { 0.09, 0.3 } }, CFrame.new(0, -2.86, 0) * HANG)
	-- Drum magazine
	Forge.cylinder(k, "D", 0.62, 0.66, CFrame.new(0, -0.95, 0.86) * CFrame.Angles(0, 0, 0))
	Forge.ring(k, "Y", 0.2, 0.7, 0.6, CFrame.new(0, -0.95, 0.86))
	for i = 0, 7 do
		local a = i / 8 * math.pi * 2
		Forge.lathe(k, "A", { { -0.36, 0 }, { -0.36, 0.09 }, { 0.36, 0.09 }, { 0.36, 0 } }, CFrame.new(0, -0.95 + math.cos(a) * 0.44, 0.86 + math.sin(a) * 0.44))
	end
	rail(k, 0.25, -1.55, -0.58, 0.34)
	scope(k, 0, -0.55, -0.84, 0.2)
	for _, s in { -1, 1 } do
		Forge.box(k, "G", V(0.06, 0.9, 0.12), CFrame.new(0.61 * s, -0.55, -0.12), false)
		Forge.box(k, "D", V(0.1, 1.05, 0.26), CFrame.new(0.58 * s, -0.55, -0.12), false)
		Forge.tube(k, "K", { V(0.4 * s, -1.2, 0.5), V(0.62 * s, -1.9, 0.42), V(0.3 * s, -2.5, 0.28) }, 0.06)
	end
end

-- Three barrels, a pump slide and a belt of shells.
function WEAPONS.ScatterGun(k)
	Forge.box(k, "P", V(1.3, 1.5, 1.15), CFrame.new(0, -0.45, 0))
	Forge.box(k, "Y", V(1.36, 0.22, 1.2), CFrame.new(0, -1.05, 0), false)
	Forge.box(k, "D", V(1.42, 0.3, 1.26), CFrame.new(0, -1.32, 0))
	for i = 0, 2 do
		local a = i / 3 * math.pi * 2 + math.pi / 6
		local at = CFrame.new(math.cos(a) * 0.4, -1.4, -math.sin(a) * 0.4 + 0.02) * HANG
		Forge.lathe(k, "D", { { 0, 0 }, { 0, 0.32 }, { 0.5, 0.32, nil, 0.5 }, { 0.53, 0.29, nil, 0.5 }, { 0.56, 0.32 }, { 1.45, 0.32 }, { 1.47, 0.38, "A" }, { 1.72, 0.4, "A" }, { 1.8, 0.36, "A" }, { 1.8, 0.27, "D", 0.3 }, { 1.2, 0.25, "D", 0.15 }, { 1.2, 0 } }, at)
	end
	for _, y in { -1.75, -2.72 } do
		Forge.lathe(k, "S", { { -0.09, 0.5 }, { -0.09, 0.78 }, { -0.05, 0.82 }, { 0.05, 0.82 }, { 0.09, 0.78 }, { 0.09, 0.5 } }, CFrame.new(0, y, 0) * HANG, { sides = 6, flat = true })
	end
	Forge.lathe(k, "K", { { 0, 0.62 }, { 0, 0.86 }, { 0.06, 0.9 }, { 0.1, 0.9, nil, 0.5 }, { 0.13, 0.84, nil, 0.5 }, { 0.2, 0.9 }, { 0.24, 0.9, nil, 0.5 }, { 0.27, 0.84, nil, 0.5 }, { 0.34, 0.9 }, { 0.38, 0.9, nil, 0.5 }, { 0.41, 0.84, nil, 0.5 }, { 0.48, 0.9 }, { 0.54, 0.86 }, { 0.54, 0.62 } }, CFrame.new(0, -1.98, 0) * HANG)
	Forge.ram(k, V(0, -1.2, -0.78), V(0, -2.2, -0.86), 0.09)
	-- Shell carrier
	for i = 0, 4 do
		local at = CFrame.new(0.78, 0.05 - i * 0.29, 0) * AHEAD
		Forge.lathe(k, "Y", { { -0.4, 0 }, { -0.4, 0.13, "A" }, { -0.36, 0.14, "A" }, { -0.22, 0.14, "Y" }, { -0.2, 0.12, "Y" }, { 0.36, 0.12, "Y" }, { 0.4, 0.08 }, { 0.4, 0 } }, at)
		Forge.box(k, "D", V(0.12, 0.05, 0.5), CFrame.new(0.7, 0.19 - i * 0.29, 0), false)
	end
	Forge.box(k, "D", V(0.5, 0.9, 0.3), CFrame.new(0, -0.35, 0.68))
	Forge.vent(k, 0.7, 0.6, 3, CFrame.new(0, -0.4, -0.62), "A")
	Forge.lathe(k, "G", { { 0, 0.16 }, { 0, 0 } }, CFrame.new(0, -3.1, 0) * CFrame.Angles(0, 0, math.pi / 2))
end

-- Circular saw with real teeth, a guard and a finned motor.
function WEAPONS.BuzzCutter(k)
	local hub = CFrame.new(0, -2.6, 0)
	Forge.lathe(k, "A", { { -0.045, 0 }, { -0.045, 0.75 }, { -0.03, 0.8, nil, 0.7 }, { -0.03, 1.12, nil, 0.7 }, { -0.045, 1.17 }, { -0.045, 1.28 }, { 0.045, 1.28 }, { 0.045, 1.17 }, { 0.03, 1.12, nil, 0.7 }, { 0.03, 0.8, nil, 0.7 }, { 0.045, 0.75 }, { 0.045, 0 } }, hub, { sides = 30 })
	for i = 0, 19 do
		local turn = hub * CFrame.Angles(i / 20 * math.pi * 2, 0, 0)
		Forge.plate(k, "A", { { -0.05, 1.24 }, { 0.26, 1.24 }, { 0.22, 1.34 }, { -0.02, 1.58 } }, if i % 2 == 0 then 0.13 else 0.09, turn * CFrame.Angles(0, math.pi / 2, 0), 0.9, false)
	end
	for i = 0, 5 do
		-- Dark expansion slots
		local turn = hub * CFrame.Angles(i / 6 * math.pi * 2, 0, 0)
		Forge.box(k, "D", V(0.1, 0.34, 0.06), turn * CFrame.new(0, 0.95, 0) * CFrame.Angles(0.5, 0, 0), false)
	end
	Forge.lathe(k, "D", { { -0.42, 0 }, { -0.42, 0.2, "A" }, { -0.36, 0.26, "A" }, { -0.3, 0.26, "D" }, { -0.26, 0.44 }, { -0.1, 0.52 }, { 0.1, 0.52 }, { 0.26, 0.44 }, { 0.3, 0.26, "A" }, { 0.36, 0.26, "A" }, { 0.42, 0.2, "A" }, { 0.42, 0 } }, hub)
	Forge.ring(k, "G", 0.13, 0.64, 0.56, hub)
	-- Guard around the top half of the blade
	Forge.lathe(k, "P", { { -0.3, 1.5 }, { -0.3, 1.72 }, { -0.24, 1.78 }, { 0.24, 1.78 }, { 0.3, 1.72 }, { 0.3, 1.5 }, { 0.22, 1.5, nil, 0.5 }, { 0.2, 1.66, nil, 0.5 }, { -0.2, 1.66, nil, 0.5 }, { -0.22, 1.5 }, { -0.3, 1.5 } }, hub, { from = -1.35, to = 1.35, sides = 18 })
	for i = -2, 2 do
		Forge.box(k, "K", V(0.62, 0.05, 0.22), hub * CFrame.Angles(i * 0.45, 0, 0) * CFrame.new(0, 1.77, 0), false)
	end
	for _, s in { -1, 1 } do
		Forge.plate(k, "S", { { -0.3, 1.7 }, { -0.2, -0.24 }, { 0.2, -0.24 }, { 0.3, 1.7 } }, 0.12, hub * CFrame.new(0.38 * s, 0, 0) * CFrame.Angles(0, -math.pi / 2 * s, 0), 0.92)
	end
	-- Motor housing with cooling fins
	Forge.box(k, "P", V(0.86, 1, 0.98), CFrame.new(0, -0.25, 0))
	for i = 0, 5 do
		Forge.box(k, "D", V(1.02, 0.07, 1.16), CFrame.new(0, 0.12 - i * 0.14, 0), false)
	end
	Forge.cylinder(k, "D", 1.2, 0.3, CFrame.new(0, -0.3, 0.66))
	Forge.tube(k, "K", { V(0.3, -0.2, 0.8), V(0.6, -1, 0.95), V(0.42, -2.1, 0.5) }, 0.08, { ribs = true, steps = 6 })
	Forge.tube(k, "Y", { V(-0.3, -0.2, 0.8), V(-0.6, -1.1, 0.8), V(-0.42, -2.2, 0.4) }, 0.05)
end

-- Rail cannon: twin conductors, coil clamps and a capacitor bank.
function WEAPONS.RailDriver(k)
	Forge.box(k, "P", V(1.15, 1.6, 1.2), CFrame.new(0, -0.35, 0))
	Forge.wedge(k, "S", V(1.2, 0.5, 1.2), CFrame.new(0, -1.35, 0) * CFrame.Angles(math.pi, 0, 0))
	for _, s in { -1, 1 } do
		Forge.plate(k, "D", { { -0.34, 2.1 }, { -0.34, -1.7 }, { -0.12, -2.1 }, { 0.34, -2.1 }, { 0.34, 2.1 } }, 0.26, CFrame.new(0.4 * s, -2.95, 0) * CFrame.Angles(0, math.pi / 2, 0), 0.98)
		Forge.box(k, "A", V(0.1, 3.7, 0.3), CFrame.new(0.24 * s, -2.95, 0), false)
		Forge.box(k, "P", V(0.1, 2.6, 0.42), CFrame.new(0.56 * s, -2.5, 0))
	end
	Forge.box(k, "G", V(0.12, 3.5, 0.12), CFrame.new(0, -2.85, 0), false)
	for i = 0, 4 do
		local y = -1.75 - i * 0.62
		Forge.lathe(k, "A", { { -0.1, 0.5 }, { -0.1, 0.74 }, { -0.05, 0.8 }, { 0.05, 0.8 }, { 0.1, 0.74 }, { 0.1, 0.5 } }, CFrame.new(0, y, 0) * HANG, { sides = 8, flat = true })
		Forge.ring(k, "G", 0.07, 0.62, 0.52, CFrame.new(0, y - 0.18, 0) * HANG)
	end
	-- Capacitors behind the breech
	for i = 0, 3 do
		local x = (i % 2 - 0.5) * 0.52
		local y = 0.05 - (i // 2) * 0.72
		Forge.lathe(k, "D", { { -0.3, 0 }, { -0.3, 0.2, "A" }, { -0.24, 0.24, "D" }, { -0.12, 0.24, "G" }, { -0.04, 0.24, "D" }, { 0.24, 0.24, "A" }, { 0.3, 0.18, "A" }, { 0.3, 0 } }, CFrame.new(x, y, 0.78) * HANG)
		Forge.tube(k, "K", { V(x, y - 0.3, 0.78), V(x * 1.7, y - 0.55, 0.86), V(x * 1.4, -1.6, 0.5) }, 0.04)
	end
	rail(k, 0.35, -1.1, -0.64, 0.36)
	scope(k, 0, -0.4, -0.94, 0.24)
	Forge.tube(k, "K", { V(0.5, 0.1, -0.5), V(0.86, -0.9, -0.5), V(0.62, -1.9, -0.3) }, 0.08, { ribs = true, steps = 6 })
	Forge.tube(k, "K", { V(-0.5, 0.1, -0.5), V(-0.86, -0.9, -0.5), V(-0.62, -1.9, -0.3) }, 0.08, { ribs = true, steps = 6 })
end

-- Piston-driven hammer.
function WEAPONS.QuakeMaul(k)
	grip(k, 0.8, 1.6, 0.32)
	Forge.lathe(k, "A", { { -0.3, 0 }, { -0.3, 0.2 }, { -0.16, 0.44 }, { 0, 0.44 }, { 0.08, 0.32 }, { 0.08, 0 } }, CFrame.new(0, 0.78, 0) * HANG)
	Forge.lathe(k, "D", { { 0, 0.26 }, { 1.7, 0.26 }, { 1.75, 0.42, "A" }, { 1.95, 0.46, "A" }, { 2, 0.4, "A" } }, CFrame.new(0, -0.8, 0) * HANG)
	for i = 0, 2 do
		Forge.ring(k, "S", 0.14, 0.38, 0.24, CFrame.new(0, -1.15 - i * 0.45, 0) * HANG)
	end
	local head = CFrame.new(0, -3.55, 0)
	Forge.box(k, "P", V(1.7, 1.7, 1.9), head)
	Forge.box(k, "S", V(1.8, 0.4, 1.3), head * CFrame.new(0, 0.95, 0))
	for _, s in { -1, 1 } do
		-- Stepped impact pads on both ends
		local at = head * CFrame.new(0, 0, 0.9 * s) * CFrame.Angles(0, -math.pi / 2 * s, 0)
		Forge.lathe(k, "D", { { 0, 0 }, { 0, 0.92 }, { 0.12, 0.98 }, { 0.24, 0.98, "K", 0.6 }, { 0.26, 0.84, "K" }, { 0.38, 0.84, "A" }, { 0.4, 1.02, "A" }, { 0.46, 1.1, "A" }, { 0.82, 1.1, "A" }, { 0.92, 1, "A" }, { 0.92, 0.72, "D", 0.5 }, { 0.86, 0.68, "D", 0.5 }, { 0.86, 0.4, "A" }, { 0.92, 0.36, "A" }, { 0.92, 0 } }, at, { sides = 8, flat = true })
		-- Side reactors
		Forge.lathe(k, "D", { { 0, 0 }, { 0, 0.62 }, { 0.14, 0.62 }, { 0.2, 0.56, nil, 0.4 }, { 0.12, 0.44, nil, 0.4 }, { 0.12, 0.42 } }, head * CFrame.new(0.84 * s, 0, 0) * CFrame.Angles(0, if s > 0 then 0 else math.pi, 0))
		Forge.lathe(k, "G", { { 0.13, 0.44 }, { 0.19, 0.2 }, { 0.2, 0 } }, head * CFrame.new(0.84 * s, 0, 0) * CFrame.Angles(0, if s > 0 then 0 else math.pi, 0))
		Forge.ram(k, V(0.62 * s, -1.5, 0), V(0.72 * s, -2.55, 0), 0.13)
		Forge.box(k, "Y", V(0.3, 0.16, 1.94), head * CFrame.new(0.72 * s, -0.88, 0), false)
	end
	Forge.vent(k, 1.1, 0.8, 4, head * CFrame.new(0, -0.9, 0) * CFrame.Angles(-math.pi / 2, 0, 0), "G")
end

---------------------------------------------------------------- heads (origin at the neck, eyes near y = 1)

local BODY = {} -- [part id] = function(upper, lower)
local oct = Forge.octagon

-- Rows of the PartVisuals entry that a hand-made part still wants, such as its neck.
local function visor(k, w: number, h: number, y: number, z: number, tilt: number)
	local at = CFrame.new(0, y, z) * CFrame.Angles(rad(tilt), 0, 0)
	Forge.box(k, "D", V(w + 0.16, h + 0.16, 0.2), at * CFrame.new(0, 0, 0.06), false)
	Forge.box(k, "G", V(w, h, 0.12), at * CFrame.new(0, 0, -0.03), false)
	for i = -2, 2 do
		Forge.box(k, "D", V(0.03, h, 0.05), at * CFrame.new(i * w / 5.2, 0, -0.08), false)
	end
end
local function earPod(k, x: number, y: number, z: number, r: number)
	for _, s in { -1, 1 } do
		Forge.lathe(k, "D", { { 0, 0 }, { 0, r * 0.9 }, { 0.12, r }, { 0.2, r, nil, 0.45 }, { 0.22, r * 0.86, nil, 0.45 }, { 0.28, r * 0.86, "A" }, { 0.36, r * 0.7, "A" }, { 0.36, r * 0.46, "D", 0.4 }, { 0.3, r * 0.4, "D", 0.4 }, { 0.3, 0 } }, CFrame.new(x * s, y, z) * CFrame.Angles(0, if s > 0 then 0 else math.pi, 0))
		Forge.lathe(k, "G", { { 0.31, r * 0.36 }, { 0.35, r * 0.2 }, { 0.35, 0 } }, CFrame.new(x * s, y, z) * CFrame.Angles(0, if s > 0 then 0 else math.pi, 0))
	end
end
local function mast(k, x: number, y: number, z: number, height: number, lean: number)
	local at = CFrame.new(x, y, z) * CFrame.Angles(0, 0, rad(lean)) * STAND
	Forge.lathe(k, "D", { { 0, 0 }, { 0, 0.12 }, { 0.14, 0.12, "A" }, { 0.18, 0.06, "D" }, { height * 0.55, 0.05, "A" }, { height * 0.58, 0.075, "A" }, { height * 0.64, 0.075, "D" }, { height * 0.66, 0.035, "D" }, { height, 0.03 }, { height, 0 } }, at, { sides = 8 })
	Forge.ball(k, "G", Vector3.one * 0.17, at * CFrame.new(height, 0, 0))
end

function BODY.ScoutDome(k)
	MECH.neck(k)
	Forge.loft(k, "D", { { 0.18, oct(1.2, 1.3, 0.3) }, { 0.5, oct(1.66, 1.8, 0.4) }, { 0.8, oct(1.76, 1.9, 0.42) } }, CFrame.new())
	-- Skull shell, wrap-around sensor bar, two lenses
	Forge.loft(k, "P", { { 0.78, oct(1.84, 1.98, 0.44) }, { 1.35, oct(1.8, 1.94, 0.46) }, { 1.78, oct(1.44, 1.56, 0.42, 0, 0.06) }, { 1.98, oct(0.86, 0.96, 0.28, 0, 0.12) } }, CFrame.new())
	Forge.plate(k, "D", { { -0.86, 0.26 }, { -0.72, -0.3 }, { 0.72, -0.3 }, { 0.86, 0.26 }, { 0.66, 0.36 }, { -0.66, 0.36 } }, 0.3, CFrame.new(0, 1.02, -1.02), 0.92)
	for _, s in { -1, 1 } do
		Forge.lens(k, 0.46, CFrame.new(0.4 * s, 1.04, -1.2))
		Forge.plate(k, "S", { { -0.2, 0.3 }, { -0.2, -0.3 }, { 0.2, -0.16 }, { 0.2, 0.34 } }, 0.16, CFrame.new(0.92 * s, 0.62, -0.62) * CFrame.Angles(0, -s * 0.9, 0), 0.9, false)
	end
	Forge.wedge(k, "S", V(0.34, 0.26, 1.3), CFrame.new(0, 1.98, 0.02))
	Forge.vent(k, 0.7, 0.22, 2, CFrame.new(0, 0.46, -0.94), "A")
	earPod(k, 0.88, 1, 0.12, 0.42)
	mast(k, 0.62, 1.7, 0.5, 1.3, -6)
end

function BODY.VisorBlock(k)
	MECH.neck(k)
	Forge.loft(k, "P", { { 0.3, oct(1.5, 1.6, 0.3, 0, 0.1) }, { 0.7, oct(1.94, 1.96, 0.36) }, { 1.55, oct(1.98, 2, 0.38) }, { 1.95, oct(1.6, 1.7, 0.36, 0, 0.08) } }, CFrame.new())
	-- Brow and chin guards bite over a bright slit
	visor(k, 1.5, 0.26, 1.1, -1.03, 0)
	Forge.plate(k, "S", { { -0.98, -0.12 }, { 0.98, -0.12 }, { 1.04, 0.16 }, { 0.62, 0.36 }, { -0.62, 0.36 }, { -1.04, 0.16 } }, 0.34, CFrame.new(0, 1.42, -1.08) * CFrame.Angles(-0.14, 0, 0), 0.92)
	Forge.plate(k, "D", { { -0.78, 0.22 }, { -0.52, -0.34 }, { 0.52, -0.34 }, { 0.78, 0.22 } }, 0.34, CFrame.new(0, 0.66, -1) * CFrame.Angles(0.12, 0, 0), 0.86)
	Forge.vent(k, 0.62, 0.3, 3, CFrame.new(0, 0.64, -1.2) * CFrame.Angles(0.12, 0, 0), "A")
	for _, s in { -1, 1 } do
		Forge.plate(k, "S", { { -0.42, 0.42 }, { -0.5, -0.1 }, { -0.1, -0.5 }, { 0.5, -0.4 }, { 0.5, 0.42 } }, 0.16, CFrame.new(1.02 * s, 1.1, 0.02) * CFrame.Angles(0, -s * math.pi / 2, 0) * CFrame.Angles(0, if s > 0 then 0 else 0, 0), 0.9)
		Forge.tube(k, "K", { V(0.5 * s, 1.5, 1), V(0.72 * s, 1, 1.18), V(0.4 * s, 0.4, 0.95) }, 0.07)
	end
	Forge.box(k, "D", V(0.3, 0.2, 1.7), CFrame.new(0, 2, 0.05), false)
	Forge.box(k, "S", V(0.16, 0.22, 1.4), CFrame.new(0, 2.12, 0.1), false)
	earPod(k, 0.98, 1.1, 0.5, 0.3)
end

function BODY.WardenHelm(k)
	MECH.neck(k)
	Forge.loft(k, "P", { { 0.25, oct(1.36, 1.5, 0.34, 0, 0.14) }, { 0.7, oct(1.8, 1.9, 0.42, 0, 0.06) }, { 1.5, oct(1.92, 2.02, 0.5, 0, 0.04) }, { 2, oct(1.36, 1.6, 0.44, 0, 0.12) }, { 2.2, oct(0.7, 1.06, 0.3, 0, 0.14) } }, CFrame.new())
	Forge.plate(k, "D", { { -0.7, 0.4 }, { -0.6, -0.5 }, { 0, -0.8 }, { 0.6, -0.5 }, { 0.7, 0.4 } }, 0.2, CFrame.new(0, 0.98, -1), 0.96, false)
	for _, s in { -1, 1 } do
		-- Cheek guards, burning eyes under a heavy brow, swept side blades
		Forge.plate(k, "L", { { -0.32, 0.44 }, { -0.4, -0.1 }, { -0.18, -0.74 }, { 0.3, -0.62 }, { 0.36, 0.3 } }, 0.2, CFrame.new(0.56 * s, 0.86, -1.06) * CFrame.Angles(0, -s * 0.5, 0) * CFrame.Angles(0, if s > 0 then 0 else math.pi * 0, 0), 0.88)
		Forge.box(k, "G", V(0.46, 0.13, 0.14), CFrame.new(0.32 * s, 1.27, -1.1) * CFrame.Angles(0, -s * 0.2, s * 0.24), false)
		Forge.plate(k, "S", { { -0.1, -0.16 }, { 0.86, -0.06 }, { 0.94, 0.16 }, { 0, 0.14 } }, 0.26, CFrame.new(0, 1.44, -1.14) * CFrame.Angles(0, if s > 0 then -0.16 else math.pi + 0.16, 0.2), 0.92, false)
		Forge.plate(k, "A", { { -0.62, -0.5 }, { 0.3, -0.5 }, { 0.66, 1.1 }, { 0.42, 1.2 }, { -0.5, 0.2 } }, 0.13, CFrame.new(1.04 * s, 1.3, 0.24) * CFrame.Angles(0, -math.pi / 2, 0) * CFrame.Angles(-0.12 * s, 0, 0), 0.92)
	end
	Forge.plate(k, "A", { { -0.1, 0.5 }, { -0.12, -0.6 }, { 0, -0.78 }, { 0.12, -0.6 }, { 0.1, 0.5 } }, 0.26, CFrame.new(0, 1.02, -1.18), 0.8, false)
	Forge.plate(k, "S", { { -1.1, -0.2 }, { 0.9, -0.3 }, { 1.2, 0.5 }, { 0.2, 0.72 }, { -0.8, 0.34 } }, 0.22, CFrame.new(0, 2.32, 0.16) * CFrame.Angles(0, -math.pi / 2, 0), 0.94)
	Forge.box(k, "G", V(0.1, 0.12, 1.3), CFrame.new(0, 2.9, 0.38) * CFrame.Angles(-0.2, 0, 0), false)
	earPod(k, 0.96, 1, 0.3, 0.34)
end

function BODY.OracleLens(k)
	MECH.neck(k)
	Forge.ball(k, "D", V(2, 2, 2), CFrame.new(0, 1.1, 0))
	Forge.lens(k, 1.24, CFrame.new(0, 1.08, -0.82))
	-- Armoured shutters folded open around the lens
	for i = 0, 5 do
		local around = CFrame.new(0, 1.08, -0.1) * CFrame.Angles(0, 0, (i + 0.5) / 6 * math.pi * 2)
		Forge.plate(k, if i % 2 == 0 then "P" else "S", { { -0.46, -0.3 }, { 0.46, -0.3 }, { 0.6, 0.5 }, { 0.3, 0.86 }, { -0.3, 0.86 }, { -0.6, 0.5 } }, 0.2, around * CFrame.new(0, 1.02, -0.14) * CFrame.Angles(-1.16, 0, 0), 0.9)
		Forge.ram(k, around * V(0, 0.62, 0.5), around * V(0, 1.02, -0.1), 0.06)
	end
	Forge.wedge(k, "S", V(0.24, 0.8, 1.5), CFrame.new(0, 2.32, 0.4))
	for _, s in { -1, 1 } do
		Forge.tube(k, "K", { V(0.6 * s, 0.6, 0.76), V(0.9 * s, 0.1, 0.8), V(0.5 * s, -0.36, 0.6) }, 0.09, { ribs = true, steps = 6 })
	end
end

function BODY.AntennaCrown(k)
	MECH.neck(k)
	Forge.loft(k, "P", { { 0.22, oct(1.2, 1.4, 0.3, 0, 0.14) }, { 0.62, oct(1.76, 1.86, 0.4, 0, 0.04) }, { 1.3, oct(1.7, 1.8, 0.42, 0, 0.06) }, { 1.75, oct(1.34, 1.4, 0.36, 0, 0.1) } }, CFrame.new())
	Forge.plate(k, "D", { { -0.76, 0.2 }, { -0.66, -0.26 }, { 0.66, -0.26 }, { 0.76, 0.2 } }, 0.2, CFrame.new(0, 1.06, -0.92), 0.94, false)
	for _, s in { -1, 1 } do
		Forge.plate(k, "G", { { -0.26, 0.02 }, { -0.16, -0.1 }, { 0.2, -0.02 }, { 0.28, 0.14 } }, 0.1, CFrame.new(0.34 * s, 1.04, -1.03) * CFrame.Angles(0, if s > 0 then 0 else math.pi, 0), 0.94, false)
		Forge.plate(k, "S", { { -0.3, 0.36 }, { -0.34, -0.2 }, { 0, -0.5 }, { 0.36, -0.3 }, { 0.36, 0.36 } }, 0.16, CFrame.new(0.8 * s, 0.62, -0.62) * CFrame.Angles(0, -s * 0.8, 0), 0.88)
	end
	Forge.vent(k, 0.6, 0.24, 2, CFrame.new(0, 0.56, -0.98), "A")
	Forge.lathe(k, "S", { { 0, 0.4 }, { 0, 0.86 }, { 0.06, 0.98 }, { 0.2, 1.02, "A" }, { 0.26, 0.96, "A" }, { 0.26, 0.74, "D", 0.5 }, { 0.12, 0.6, "D", 0.5 } }, CFrame.new(0, 1.7, 0.1) * STAND)
	mast(k, 0, 1.8, 0.1, 1.9, 0)
	for i = 0, 5 do
		local a = (i + 0.5) / 6 * math.pi * 2
		mast(k, math.cos(a) * 0.82, 1.86, 0.1 + math.sin(a) * 0.82, 1 + (i % 2) * 0.35, -math.cos(a) * 16)
	end
	earPod(k, 0.84, 0.98, 0.16, 0.36)
end

---------------------------------------------------------------- bodies

local function backpack(k, w: number, y: number)
	-- Radiator block, twin exhausts and hoses into the waist
	Forge.box(k, "D", V(w, 1.5, 0.4), CFrame.new(0, y, 1.12))
	Forge.vent(k, w * 0.62, 1, 5, CFrame.new(0, y + 0.05, 1.36) * CFrame.Angles(0, math.pi, 0), "A")
	for _, s in { -1, 1 } do
		Forge.lathe(k, "D", { { -0.5, 0 }, { -0.5, 0.15 }, { -0.4, 0.2 }, { 0.2, 0.2, nil, 0.5 }, { 0.24, 0.16, nil, 0.5 }, { 0.3, 0.2, "A" }, { 0.6, 0.23, "A" }, { 0.64, 0.2, "D", 0.3 }, { 0.5, 0.15, "D", 0.2 }, { 0.5, 0 } }, CFrame.new(w * 0.52 * s, y + 0.55, 1.2) * CFrame.Angles(0.25, 0, 0) * STAND)
	end
end
local function collars(k, w: number, y: number)
	Forge.lathe(k, "D", { { 0, 0.5 }, { 0, 0.82 }, { 0.16, 0.88 }, { 0.26, 0.8 }, { 0.26, 0.6, nil, 0.4 }, { 0.1, 0.5, nil, 0.4 } }, CFrame.new(0, y, 0.05) * STAND)
	for _, s in { -1, 1 } do
		Forge.plate(k, "S", { { -0.34, -0.3 }, { 0.34, -0.22 }, { 0.34, 0.2 }, { -0.2, 0.34 } }, 0.2, CFrame.new(w * s, y + 0.1, 0.05) * CFrame.Angles(0, if s > 0 then 0 else math.pi, 0) * CFrame.Angles(-math.pi / 2, 0, 0) * CFrame.Angles(0, 0.2, 0), 0.92)
	end
end

function BODY.CrateFrame(k)
	MECH.frame(k)
	Forge.loft(k, "P", { { -1.1, oct(2, 1.7, 0.3) }, { -0.7, oct(2.7, 2.1, 0.34) }, { 0.9, oct(3, 2.24, 0.34) }, { 1.5, oct(2.6, 1.9, 0.4, 0, 0.06) }, { 1.68, oct(1.9, 1.5, 0.4, 0, 0.08) } }, CFrame.new())
	backpack(k, 1.7, 0.4)
	collars(k, 1.05, 1.62)
	-- Roll cage over the corners
	for _, s in { -1, 1 } do
		Forge.tube(k, "S", { V(1.12 * s, -0.95, -1.02), V(1.42 * s, -0.4, -1.12), V(1.5 * s, 0.7, -1.14), V(1.24 * s, 1.5, -0.86), V(1.1 * s, 1.74, 0), V(1.24 * s, 1.5, 0.94), V(1.46 * s, 0.4, 1.14) }, 0.1)
		for _, y in { -0.4, 0.75 } do
			Forge.lathe(k, "A", { { -0.08, 0.1 }, { -0.08, 0.16 }, { 0.08, 0.16 }, { 0.08, 0.1 } }, CFrame.new((if y > 0 then 1.5 else 1.42) * s, y, -1.13) * STAND)
		end
		Forge.vent(k, 1.1, 0.9, 4, CFrame.new(1.49 * s, 0, 0.05) * CFrame.Angles(0, -s * math.pi / 2, 0), "A")
	end
	Forge.plate(k, "Q", { { -0.98, 0.76 }, { -0.98, -0.6 }, { -0.7, -0.94 }, { 0.7, -0.94 }, { 0.98, -0.6 }, { 0.98, 0.76 }, { 0.8, 0.94 }, { -0.8, 0.94 } }, 0.2, CFrame.new(0, 0.34, -1.12), 0.95)
	Forge.box(k, "Y", V(1.5, 0.12, 0.08), CFrame.new(0, -0.74, -1.16), false)
end

function BODY.BarrelCore(k)
	MECH.frame(k)
	-- Riveted pressure vessel
	Forge.lathe(k, "P", { { -1.2, 0 }, { -1.2, 0.95 }, { -0.95, 1.28 }, { -0.62, 1.44 }, { -0.58, 1.44, nil, 0.4 }, { -0.55, 1.4, nil, 0.4 }, { -0.5, 1.46 }, { 0.36, 1.5 }, { 0.4, 1.46, nil, 0.4 }, { 0.44, 1.5 }, { 1.05, 1.46 }, { 1.35, 1.24 }, { 1.62, 0.9 }, { 1.62, 0 } }, CFrame.new(0, 0, 0) * STAND, { sides = 24 })
	for _, y in { -0.62, 1.02 } do
		Forge.ring(k, "S", 0.3, 1.6, 1.4, CFrame.new(0, y, 0) * STAND, { sides = 24 })
		for i = 0, 11 do
			local a = i / 12 * math.pi * 2 + 0.13
			Forge.bolt(k, V(math.sin(a) * 1.59, y, math.cos(a) * 1.59), V(math.sin(a), 0, math.cos(a)), 0.07)
		end
	end
	collars(k, 0.98, 1.56)
	for _, s in { -1, 1 } do
		-- Side tanks with gauges
		Forge.lathe(k, "Q", { { -0.8, 0 }, { -0.74, 0.18 }, { -0.6, 0.27 }, { -0.5, 0.29, "A" }, { -0.4, 0.29, "Q" }, { 0.4, 0.29, "A" }, { 0.5, 0.29, "Q" }, { 0.6, 0.27 }, { 0.74, 0.18, "A" }, { 0.86, 0.1, "A" }, { 0.9, 0 } }, CFrame.new(1.05 * s, 0.1, 1.24) * STAND)
		Forge.tube(k, "A", { V(1.05 * s, 0.95, 1.24), V(0.8 * s, 1.4, 1.1), V(0.4 * s, 1.5, 0.7) }, 0.06)
		Forge.ram(k, V(1.2 * s, 1, -1.02), V(1.05 * s, -0.75, -1.12), 0.13)
	end
	Forge.vent(k, 1, 1, 5, CFrame.new(0, 0.2, 1.5) * CFrame.Angles(0, math.pi, 0), "A")
	Forge.lathe(k, "Y", { { 0, 0 }, { 0, 0.24 }, { 0.06, 0.26 }, { 0.12, 0.2 }, { 0.12, 0 } }, CFrame.new(0.82, 0.9, -1.24) * CFrame.Angles(0, 0.6, 0) * AHEAD)
end

function BODY.SprintRib(k)
	MECH.frame(k)
	Forge.loft(k, "D", { { -1.2, oct(0.9, 0.9, 0.24, 0, 0.2) }, { 0, oct(1.2, 1, 0.3, 0, 0.16) }, { 1.4, oct(1.5, 1.3, 0.34, 0, 0.1) } }, CFrame.new())
	Forge.loft(k, "P", { { 0.42, oct(1.8, 1.5, 0.36, 0, -0.14) }, { 0.82, oct(2.7, 2, 0.5, 0, -0.08) }, { 1.3, oct(2.66, 1.86, 0.5) }, { 1.64, oct(1.8, 1.4, 0.44, 0, 0.08) } }, CFrame.new())
	collars(k, 0.95, 1.6)
	for _, s in { -1, 1 } do
		-- Open ribs curving round to the spine, each on its own damper
		for i = 0, 2 do
			local y, w = 0.28 - i * 0.4, 1.12 - i * 0.16
			Forge.tube(k, if i == 1 then "S" else "L", { V(0.2 * s, y + 0.1, 0.86), V(w * 0.95 * s, y + 0.1, 0.62), V(w * 1.12 * s, y - 0.02, 0), V(w * 0.9 * s, y - 0.12, -0.66), V(0.34 * s, y - 0.16, -0.98) }, 0.12, { sides = 6 })
			Forge.ram(k, V(w * 0.5 * s, y + 0.02, 0.5), V(w * 0.98 * s, y - 0.03, 0.1), 0.06)
		end
		Forge.plate(k, "S", { { -0.5, -0.5 }, { 0.4, -0.3 }, { 0.62, 0.42 }, { 0.1, 0.5 }, { -0.5, 0.3 } }, 0.16, CFrame.new(0.66 * s, 1.02, -1.06) * CFrame.Angles(0, if s > 0 then -0.2 else math.pi + 0.2, 0), 0.9)
		Forge.plate(k, "S", { { -0.5, -0.3 }, { 0.5, -0.3 }, { 0.8, 0.9 }, { 0.5, 0.94 } }, 0.1, CFrame.new(0.72 * s, 1.5, 0.86) * CFrame.Angles(0, -math.pi / 2, 0), 0.94)
	end
	for i = 0, 6 do
		Forge.ring(k, if i % 2 == 0 then "A" else "K", 0.16, 0.3, 0.1, CFrame.new(0, -1 + i * 0.3, 0.94) * STAND)
	end
	Forge.cylinder(k, "G", 1.7, 0.1, CFrame.new(0, -0.05, 1.1) * STAND, false)
end

function BODY.ReactorShell(k)
	MECH.frame(k)
	Forge.loft(k, "P", { { -1.15, oct(1.7, 1.5, 0.34) }, { -0.6, oct(2.5, 2, 0.46) }, { 0.85, oct(3.06, 2.16, 0.5) }, { 1.4, oct(2.7, 1.9, 0.5, 0, 0.05) }, { 1.7, oct(1.8, 1.4, 0.4, 0, 0.08) } }, CFrame.new())
	collars(k, 1, 1.64)
	for _, s in { -1, 1 } do
		-- Lit coolant slots in the flanks
		for i = 0, 3 do
			local at = CFrame.new((1.34 + i * 0.055) * s, -0.35 + i * 0.36, 0) * CFrame.Angles(0, 0, -s * 0.16)
			Forge.box(k, "D", V(0.22, 0.24, 1.3), at, false)
			Forge.box(k, "G", V(0.24, 0.08, 1.12), at, false)
		end
		-- Twin reactor columns on the back
		local at = CFrame.new(0.72 * s, 0.35, 1.34) * STAND
		Forge.lathe(k, "D", { { -1.2, 0 }, { -1.2, 0.3 }, { -1.08, 0.46 }, { -0.7, 0.5, "A" }, { -0.62, 0.54, "A" }, { -0.52, 0.54, "D" }, { -0.5, 0.36, "D" } }, at)
		Forge.lathe(k, "D", { { 0.5, 0.36 }, { 0.52, 0.54, "A" }, { 0.62, 0.54, "A" }, { 0.7, 0.5, "D" }, { 1, 0.44 }, { 1.2, 0.26, "A" }, { 1.34, 0.22, "A" }, { 1.34, 0 } }, at)
		Forge.cylinder(k, "G", 1.04, 0.3, at, false)
		for i = 0, 3 do
			local a = i / 4 * math.pi * 2 + 0.7
			Forge.cylinder(k, "A", 1.06, 0.05, at * CFrame.new(0, math.cos(a) * 0.46, math.sin(a) * 0.46), false)
		end
		Forge.plate(k, "L", { { -0.42, 0.7 }, { -0.5, -0.5 }, { -0.2, -0.86 }, { 0.36, -0.6 }, { 0.46, 0.76 } }, 0.18, CFrame.new(1.02 * s, 0.4, -1.02) * CFrame.Angles(0, if s > 0 then -0.24 else math.pi + 0.24, 0), 0.9)
		Forge.tube(k, "K", { V(0.4 * s, 1.55, 0.9), V(0.9 * s, 1.95, 1.2), V(0.72 * s, 1.6, 1.36) }, 0.08)
	end
	Forge.plate(k, "S", { { -0.8, 0.16 }, { -0.56, -0.2 }, { 0.56, -0.2 }, { 0.8, 0.16 } }, 0.24, CFrame.new(0, -0.84, -0.96), 0.9)
end

function BODY.BulwarkHull(k)
	MECH.frame(k)
	Forge.loft(k, "P", { { -1.15, oct(2.1, 1.8, 0.34) }, { -0.7, oct(3.1, 2.4, 0.44) }, { 0.5, oct(3.5, 2.7, 0.5) }, { 1.3, oct(3.2, 2.3, 0.56, 0, 0.06) }, { 1.72, oct(2.1, 1.7, 0.46, 0, 0.1) } }, CFrame.new())
	backpack(k, 2, 0.5)
	collars(k, 1.2, 1.66)
	-- Sloped glacis with spaced armour blocks
	Forge.plate(k, "Q", { { -1.4, -0.5 }, { 1.4, -0.5 }, { 1.2, 0.5 }, { -1.2, 0.5 } }, 0.3, CFrame.new(0, 1.12, -1.28) * CFrame.Angles(-0.5, 0, 0), 0.95)
	Forge.plate(k, "S", { { -1.5, 0.3 }, { -1.3, -0.3 }, { 1.3, -0.3 }, { 1.5, 0.3 } }, 0.3, CFrame.new(0, -0.6, -1.34), 0.94)
	for _, s in { -1, 1 } do
		for i = 0, 2 do
			Forge.box(k, "D", V(0.26, 0.5, 0.62), CFrame.new(1.8 * s, -0.12 + 0, -0.72 + i * 0.72), true)
		end
		Forge.box(k, "S", V(0.22, 0.2, 2.3), CFrame.new(1.76 * s, 0.32, 0))
		Forge.box(k, "Y", V(0.08, 0.1, 2.1), CFrame.new(1.86 * s, 0.32, 0), false)
		Forge.tube(k, "A", { V(0.7 * s, 1.7, -0.6), V(0.9 * s, 1.98, -0.5), V(1.24 * s, 1.98, -0.3), V(1.4 * s, 1.6, -0.2) }, 0.06)
	end
end

function BODY.TitanKeel(k)
	MECH.frame(k)
	-- Broad V torso over a dark core
	Forge.loft(k, "D", { { -1.2, oct(1.3, 1.3, 0.3) }, { -0.4, oct(1.7, 1.6, 0.36) }, { 0.4, oct(2.3, 1.9, 0.4) } }, CFrame.new())
	Forge.loft(k, "P", { { -0.1, oct(2, 1.8, 0.5, 0, 0.02) }, { 0.7, oct(3.2, 2.3, 0.6, 0, -0.02) }, { 1.36, oct(3.5, 2.3, 0.6, 0, 0.02) }, { 1.78, oct(2.4, 1.7, 0.5, 0, 0.1) } }, CFrame.new())
	collars(k, 1.3, 1.72)
	for _, s in { -1, 1 } do
		Forge.plate(k, "L", { { -0.72, 0.5 }, { -0.8, -0.24 }, { -0.3, -0.72 }, { 0.62, -0.36 }, { 0.82, 0.5 } }, 0.24, CFrame.new(0.92 * s, 0.98, -1.18) * CFrame.Angles(0, if s > 0 then -0.16 else math.pi + 0.16, 0), 0.9)
		Forge.box(k, "G", V(0.07, 0.9, 0.08), CFrame.new(1.05 * s, -0.02, -0.98) * CFrame.Angles(0, 0, -0.5 * s), false)
		Forge.plate(k, "S", { { -0.7, -0.4 }, { 0.7, -0.4 }, { 0.96, 0.3 }, { 0.5, 0.96 }, { -0.4, 0.5 } }, 0.18, CFrame.new(1.42 * s, 1.75, 0.2) * CFrame.Angles(0, -math.pi / 2, 0) * CFrame.Angles(0.3 * s, 0, 0), 0.92)
		Forge.ram(k, V(1 * s, 0.1, -0.5), V(0.62 * s, -1.4, -0.62), 0.16)
		for i = 0, 2 do
			Forge.plate(k, "Q", { { -0.36, 0.14 }, { -0.32, -0.14 }, { 0.32, -0.14 }, { 0.36, 0.14 } }, 0.16, CFrame.new(0.4 * s, -0.24 - i * 0.34, -0.86 + i * 0.07) * CFrame.Angles(0.1, -0.16 * s, 0), 0.9, false)
		end
	end
	-- Glowing keel down the back
	Forge.plate(k, "A", { { -0.3, 1.4 }, { -0.42, 0 }, { -0.16, -1.5 }, { 0.16, -1.5 }, { 0.42, 0 }, { 0.3, 1.4 } }, 0.34, CFrame.new(0, 0.3, 1.24) * CFrame.Angles(0, math.pi, 0), 0.8)
	Forge.box(k, "G", V(0.14, 2.3, 0.12), CFrame.new(0, 0.3, 1.45), false)
end

---------------------------------------------------------------- arms (right; elbow at y = -1.45, wrist near -2.6)

local function place(k, x: number, y: number, z: number, turned: number?): CFrame
	-- Faces outwards on either side
	return CFrame.new(x * k.side, y, z) * CFrame.Angles(0, -k.side * math.pi / 2 + (turned or 0) * k.side, 0)
end
local function limb(k, role: string, sections, detail: boolean?)
	local mirrored = {}
	for i, section in sections do
		local ring = {}
		for j, p in section[2] do
			ring[j] = { p[1] * k.side, p[2] }
		end
		mirrored[i] = { section[1], ring }
	end
	Forge.loft(k, role, mirrored, CFrame.new(), detail)
end
-- Layered shoulder guard: n overlapping sloped plates
local function pauldron(k, role: string, w: number, d: number, y: number, layers: number)
	for i = 0, layers - 1 do
		local drop = i * 0.36
		limb(k, if i % 2 == 0 then role else "S", {
			{ y - 0.34 - drop, oct(w * 0.95 + i * 0.02, d + i * 0.04, 0.3, 0.5 + i * 0.06) },
			{ y - drop, oct(w * 0.9, d * 0.96, 0.32, 0.46 + i * 0.05) },
			{ y + 0.3 - drop, oct(w * 0.56, d * 0.66, 0.26, 0.36) },
		})
	end
end

function BODY.PistonArms(k, low)
	MECH.shoulder(k)
	pauldron(k, "P", 1.3, 1.6, 0.42, 1)
	Forge.ram(k, point(k, 0.35, 0.1, -0.12), point(k, 0.35, -1.42, -0.1), 0.24)
	Forge.ring(k, "S", 0.2, 0.46, 0.24, spot(k, 0.35, -0.5, -0.02) * STAND)
	limb(low, "P", { { -2.5, oct(0.72, 0.76, 0.18, 0.35) }, { -2.05, oct(1.02, 1.1, 0.26, 0.38, 0.03) }, { -1.7, oct(0.92, 1, 0.24, 0.38, 0.02) } })
	Forge.ram(low, point(low, 0.35, -1.6, -0.56), point(low, 0.35, -2.5, -0.44), 0.09)
	MECH.hand(low)
end
function BODY.FluxCables(k, low)
	MECH.shoulder(k)
	Forge.ball(k, "P", V(1.3, 1.24, 1.4), spot(k, 0.44, 0.12, 0), true)
	for i = 0, 4 do
		local a = i / 5 * math.pi * 2
		local x, z = math.cos(a) * 0.2, math.sin(a) * 0.2
		hose(k, if i == 0 then "G" else "K", 0.1, { { 0.3 + x, -0.1, z }, { 0.35 + x * 1.8, -0.7, z * 1.8 }, { 0.35 + x, -1.4, z } }, i ~= 0)
	end
	Forge.ring(k, "A", 0.14, 0.44, 0.3, spot(k, 0.35, -0.72, 0) * STAND)
	Forge.lathe(low, "P", { { 0, 0 }, { 0, 0.4 }, { 0.1, 0.52 }, { 0.3, 0.56 }, { 0.32, 0.5, "D", 0.5 }, { 0.4, 0.5, "D", 0.5 }, { 0.42, 0.56 }, { 0.62, 0.54 }, { 0.64, 0.48, "D", 0.5 }, { 0.72, 0.48, "D", 0.5 }, { 0.74, 0.52 }, { 0.92, 0.42 }, { 0.92, 0 } }, spot(low, 0.35, -1.62, 0) * HANG)
	for _, y in { -1.98, -2.3 } do
		Forge.ring(low, "G", 0.06, 0.54, 0.44, spot(low, 0.35, y, 0) * STAND)
	end
	MECH.hand(low)
end
function BODY.GripClamps(k, low)
	MECH.shoulder(k)
	pauldron(k, "S", 1.36, 1.6, 0.4, 1)
	limb(k, "P", { { -1.2, oct(0.7, 0.78, 0.18, 0.35) }, { -0.3, oct(0.86, 0.94, 0.22, 0.35) } })
	elbow(low)
	limb(low, "P", { { -2.4, oct(1.24, 1.3, 0.3, 0.35) }, { -1.95, oct(1.2, 1.26, 0.3, 0.35) }, { -1.66, oct(0.86, 0.92, 0.24, 0.35) } })
	Forge.box(low, "Y", V(1.28, 0.12, 1.34), spot(low, 0.35, -2.2, 0), false)
	Forge.cylinder(low, "D", 0.3, 0.5, spot(low, 0.35, -2.52, 0) * STAND)
	-- Hydraulic jaws
	for _, s in { -1, 1 } do
		local jaw = spot(low, 0.35 + s * 0.46, -2.66, 0, 0, 0, s * 10)
		Forge.plate(low, "A", { { -0.36, 0.16 }, { -0.44, -0.4 }, { -0.2, -0.96 }, { 0.2, -0.96 }, { 0.44, -0.4 }, { 0.36, 0.16 } }, 0.2, jaw * CFrame.Angles(0, -math.pi / 2, 0), 0.94)
		for i = 0, 3 do
			Forge.box(low, "D", V(0.12, 0.08, 0.6), jaw * CFrame.new(-s * low.side * 0.14, -0.3 - i * 0.18, 0), false)
		end
		Forge.ram(low, point(low, 0.35 + s * 0.28, -2.3, 0.62), point(low, 0.35 + s * 0.56, -3.1, 0.42), 0.09)
	end
end
function BODY.RamFists(k, low)
	MECH.shoulder(k)
	Forge.ball(k, "P", V(1.62, 1.6, 1.8), spot(k, 0.5, 0.2, 0), true)
	pauldron(k, "S", 1.3, 1.5, 0.08, 1)
	Forge.cylinder(k, "D", 1.1, 0.34, spot(k, 0.38, -0.85, 0) * STAND)
	elbow(low)
	-- Boxing-glove ram block with exhausts
	limb(low, "P", { { -2.95, oct(1.4, 1.46, 0.36, 0.45) }, { -2.5, oct(1.62, 1.66, 0.4, 0.46) }, { -1.95, oct(1.46, 1.5, 0.38, 0.44) }, { -1.66, oct(0.9, 0.96, 0.26, 0.38) } })
	Forge.lathe(low, "A", { { 0, 0 }, { 0, 0.7 }, { 0.1, 0.78 }, { 0.3, 0.78 }, { 0.38, 0.7 }, { 0.38, 0.44, "D", 0.4 }, { 0.32, 0.4, "D", 0.4 }, { 0.32, 0 } }, spot(low, 0.45, -2.96, 0) * HANG, { sides = 8, flat = true })
	for _, z in { -0.4, 0.4 } do
		Forge.ram(low, point(low, 0.45 + 0.84, -2, z), point(low, 0.45 + 0.8, -2.9, z), 0.1)
		Forge.lathe(low, "D", { { 0, 0.1 }, { 0, 0.16 }, { 0.36, 0.16, "A" }, { 0.44, 0.2, "A" }, { 0.44, 0.12, "D", 0.2 }, { 0.2, 0.1, "D", 0.2 } }, spot(low, 0.1, -1.95, z * 1.4, -50) * STAND)
	end
	Forge.ring(low, "G", 0.08, 0.72, 0.6, spot(low, 0.45, -2.98, 0) * STAND)
end
function BODY.ConduitArms(k, low)
	MECH.shoulder(k)
	pauldron(k, "P", 1.34, 1.5, 0.4, 2)
	Forge.cylinder(k, "G", 0.9, 0.17, spot(k, 0.35, -0.88, 0) * STAND, false)
	for i = 0, 2 do
		local a = i / 3 * math.pi * 2 + 0.5
		Forge.cylinder(k, "A", 0.94, 0.07, spot(k, 0.35 + math.cos(a) * 0.3, -0.88, math.sin(a) * 0.3) * STAND, false)
	end
	for _, s in { -1, 1 } do
		Forge.plate(low, "P", { { -0.4, 0.46 }, { -0.5, -0.1 }, { -0.3, -0.56 }, { 0.3, -0.56 }, { 0.5, -0.1 }, { 0.4, 0.46 } }, 0.2, spot(low, 0.35 + s * 0.44, -2.06, 0) * CFrame.Angles(0, -math.pi / 2 * s * low.side, 0), 0.9)
	end
	Forge.cylinder(low, "W", 0.8, 0.34, spot(low, 0.35, -2.06, 0) * STAND, false)
	Forge.cylinder(low, "G", 0.78, 0.18, spot(low, 0.35, -2.06, 0) * STAND, false)
	Forge.ring(low, "D", 0.14, 0.44, 0.2, spot(low, 0.35, -1.66, 0) * STAND)
	MECH.hand(low)
end
function BODY.ColossusArms(k, low)
	MECH.shoulder(k)
	pauldron(k, "P", 1.8, 1.96, 0.66, 2)
	Forge.plate(k, "S", { { -0.6, -0.4 }, { 0.6, -0.4 }, { 0.74, 0.2 }, { 0.3, 0.6 }, { -0.3, 0.6 }, { -0.74, 0.2 } }, 0.2, place(k, 1.34, 0.5, 0), 0.9)
	Forge.box(k, "G", V(0.06, 0.12, 0.8), spot(k, 1.46, 0.44, 0), false)
	Forge.cylinder(k, "D", 1.1, 0.4, spot(k, 0.42, -0.9, 0) * STAND)
	elbow(low)
	limb(low, "P", { { -2.75, oct(1.2, 1.24, 0.3, 0.45) }, { -2.3, oct(1.5, 1.6, 0.38, 0.48) }, { -1.8, oct(1.36, 1.44, 0.36, 0.46) }, { -1.62, oct(0.94, 1, 0.26, 0.4) } })
	Forge.plate(low, "S", { { -0.5, 0.5 }, { -0.6, -0.2 }, { -0.3, -0.66 }, { 0.3, -0.66 }, { 0.6, -0.2 }, { 0.5, 0.5 } }, 0.18, place(low, 1.26, -2.15, 0), 0.9)
	Forge.box(low, "G", V(1.42, 0.08, 1.5), spot(low, 0.47, -2.48, 0), false)
	Forge.box(low, "D", V(1.1, 0.4, 0.9), spot(low, 0.45, -2.92, 0))
	for i = -1, 1 do
		finger(low, 0.45 + i * 0.36, -3.08, -0.22, i * 6, 6, 0.74)
	end
	finger(low, 0.14, -2.96, 0.46, -10, -30, 0.62)
end

---------------------------------------------------------------- legs (right; knee at y = -1.45, sole at y = -3)

local function foot(k, role: string, w: number, long: number, claws: number?)
	-- Ankle, hinged toe section, heel spur and a ribbed rubber sole
	Forge.cylinder(k, "D", w * 0.92, 0.22, spot(k, 0.05, -2.5, 0.12), false)
	limb(k, role, { { -2.84, oct(w, long, 0.22, 0.05, -0.2) }, { -2.6, oct(w * 0.94, long * 0.9, 0.24, 0.05, -0.16) }, { -2.36, oct(w * 0.6, long * 0.46, 0.18, 0.05, 0.06) } })
	Forge.plate(k, "S", { { -w * 0.42, -0.14 }, { w * 0.42, -0.14 }, { w * 0.34, 0.2 }, { -w * 0.34, 0.2 } }, 0.2, spot(k, 0.05, -2.62, -0.2 - long * 0.46) * CFrame.Angles(-0.3, 0, 0), 0.88)
	for i = 0, 4 do
		Forge.box(k, "K", V(w * 0.98, 0.18, long * 0.15), spot(k, 0.05, -2.91, -0.2 + (i / 4 - 0.5) * long * 0.82), false)
	end
	Forge.wedge(k, "D", V(w * 0.4, 0.34, 0.4), spot(k, 0.05, -2.76, long * 0.5 - 0.1, 0, 180), false)
	for i = 1, claws or 0 do
		Forge.wedge(k, "A", V(w * 0.22, 0.28, 0.42), spot(k, 0.05 + (i - ((claws or 0) + 1) / 2) * w * 0.34, -2.86, -0.3 - long * 0.52), false)
	end
end
local function kneecap(k, role: string, size: number)
	Forge.plate(k, role, { { -0.3 * size, 0.3 * size }, { -0.4 * size, 0 }, { -0.2 * size, -0.42 * size }, { 0.2 * size, -0.42 * size }, { 0.4 * size, 0 }, { 0.3 * size, 0.3 * size } }, 0.2, spot(k, 0.03, -1.5, -0.5) * CFrame.Angles(0.08, 0, 0), 0.82)
end

function BODY.StompLegs(k, low)
	MECH.hip(k)
	MECH.knee(k)
	limb(k, "P", { { -1.26, oct(0.86, 0.86, 0.2, 0.05, -0.04) }, { -0.85, oct(1.1, 1.14, 0.26, 0.06, -0.06) }, { -0.4, oct(1.02, 1.04, 0.26, 0.06, -0.04) } })
	limb(low, "P", { { -2.5, oct(0.8, 0.8, 0.2, 0.05, 0.02) }, { -2.1, oct(1.14, 1.2, 0.28, 0.05, 0.05) }, { -1.72, oct(0.9, 0.94, 0.24, 0.05, 0) } })
	kneecap(low, "S", 1)
	foot(low, "S", 1.2, 1.9)
	shin(low)
end
function BODY.SpringStilts(k, low)
	MECH.hip(k)
	MECH.knee(k)
	limb(k, "P", { { -1.2, oct(0.74, 0.74, 0.18, 0) }, { -0.75, oct(0.9, 0.96, 0.24, 0) }, { -0.4, oct(0.84, 0.86, 0.22, 0) } })
	Forge.ring(k, "S", 0.18, 0.56, 0.3, spot(k, 0, -0.72, 0) * STAND)
	-- Real coil-over: polished shaft inside a heavy spring
	Forge.lathe(low, "A", { { 0, 0 }, { 0, 0.3, "D" }, { 0.1, 0.44, "D" }, { 0.16, 0.44, "D" }, { 0.2, 0.17 }, { 0.86, 0.17, "D" }, { 0.88, 0.44, "D" }, { 0.96, 0.4, "D" }, { 1, 0 } }, spot(low, 0, -1.6, 0) * HANG)
	Forge.coil(low, "Y", 0.7, 0.36, 0.07, 5, spot(low, 0, -2.12, 0))
	kneecap(low, "S", 0.86)
	foot(low, "P", 1.1, 1.7)
end
function BODY.RaptorLegs(k, low)
	MECH.hip(k)
	MECH.knee(k)
	limb(k, "P", { { -1.3, oct(0.66, 0.74, 0.18, 0, -0.14) }, { -0.7, oct(1, 1.24, 0.28, 0, -0.1) }, { -0.3, oct(0.9, 1.06, 0.26, 0, 0) } })
	-- Swept-back shin, long tendon and spread talons
	limb(low, "P", { { -2.4, oct(0.44, 0.44, 0.12, 0, 0.5) }, { -1.95, oct(0.66, 0.66, 0.18, 0, 0.34) }, { -1.62, oct(0.76, 0.76, 0.2, 0, 0.1) } })
	Forge.ram(low, point(low, 0, -1.7, -0.34), point(low, 0, -2.62, 0.16), 0.1)
	Forge.cylinder(low, "D", 0.7, 0.24, spot(low, 0, -2.42, 0.48))
	limb(low, "S", { { -2.94, oct(0.7, 0.62, 0.16, 0, -0.3) }, { -2.62, oct(0.6, 0.6, 0.16, 0, 0.04) }, { -2.4, oct(0.5, 0.44, 0.12, 0, 0.36) } })
	for i = -1, 1 do
		local at = spot(low, i * 0.32, -2.82, -0.62, 0, -i * 16)
		Forge.box(low, "D", V(0.24, 0.24, 0.5), at, false)
		Forge.plate(low, "A", { { -0.52, -0.16 }, { 0.2, -0.16 }, { 0.2, 0.16 }, { -0.1, 0.12 } }, 0.15, at * CFrame.new(0, 0, -0.42) * CFrame.Angles(0, -math.pi / 2, 0), 0.7, false)
	end
	Forge.plate(low, "A", { { -0.42, -0.14 }, { 0.2, -0.14 }, { 0.2, 0.16 }, { -0.1, 0.1 } }, 0.15, spot(low, 0, -2.84, 0.34) * CFrame.Angles(0, math.pi / 2, 0), 0.7, false)
	kneecap(low, "S", 0.8)
	hose(low, "K", 0.06, { { 0.3, -1.5, 0.3 }, { 0.5, -2, 0.62 }, { 0.26, -2.4, 0.66 } }, true)
end
function BODY.PillarLegs(k, low)
	MECH.hip(k)
	MECH.knee(k)
	limb(k, "P", { { -1.24, oct(1.06, 1.06, 0.26, 0.05) }, { -0.8, oct(1.4, 1.46, 0.34, 0.06, -0.02) }, { -0.3, oct(1.24, 1.3, 0.34, 0.05) } })
	Forge.box(k, "G", V(0.06, 0.5, 0.1), spot(k, 0.78, -0.78, -0.3), false)
	limb(low, "P", { { -2.56, oct(1.2, 1.2, 0.28, 0.05, 0.02) }, { -2.05, oct(1.62, 1.66, 0.38, 0.05, 0.04) }, { -1.66, oct(1.24, 1.3, 0.32, 0.05) } })
	Forge.plate(low, "S", { { -0.5, 0.4 }, { -0.62, -0.1 }, { -0.36, -0.5 }, { 0.36, -0.5 }, { 0.62, -0.1 }, { 0.5, 0.4 } }, 0.22, spot(low, 0.05, -2.02, -0.86), 0.88)
	Forge.box(low, "G", V(0.6, 0.08, 0.06), spot(low, 0.05, -2.06, -1), false)
	kneecap(low, "S", 1.3)
	foot(low, "S", 1.66, 2.3, 3)
	shin(low)
end

---------------------------------------------------------------- shape rows

local SEAMED = { P = true, L = true, Q = true, S = true, D = true, A = true }

local function shape(k, row)
	local code, role = row[1], row[2]
	local size = V(row[3], row[4], row[5])
	local cf = spot(k, row[6], row[7], row[8], row[9], row[10], row[11])
	if code == "B" then
		Forge.box(k, role, size, cf, role ~= "G" and role ~= "N")
	elseif code == "T" then
		Forge.box(k, role, size, cf, role ~= "G", { 0.7, 0.7 })
	elseif code == "W" then
		Forge.wedge(k, role, size, cf)
	elseif code == "C" then
		Forge.cylinder(k, role, size.X, math.min(size.Y, size.Z) / 2, cf, role ~= "G" and role ~= "W" and role ~= "N")
	elseif code == "R" then
		Forge.ring(k, role, size.X, size.Y / 2, size.Y * 0.36, cf)
	elseif code == "H" then
		if size.Y < 0.36 then
			for _, s in { -1, 1 } do
				Forge.bolt(k, cf * V(size.X / 2 * s * 0.6, 0, 0), cf.RightVector * s, size.Y * 0.45)
			end
		else
			Forge.hex(k, role, size.X, size.Y, cf)
		end
	elseif code == "O" then
		Forge.ball(k, role, size, cf, true, role ~= "G")
	else
		Forge.ball(k, role, size, cf, false, code == "S" and SEAMED[role] == true)
	end
end

local SLOT_JOINTS = {
	Head = { "HeadJoint" }, Arms = { "ArmR", "ElbowR" }, Legs = { "LegR", "KneeR" }, Weapon = { "ElbowR" },
	Chassis = { "Torso" }, Armor = { "Torso" }, Core = { "Torso" }, Cosmetic = { "Torso" },
}
RobotMeshes.SlotJoints = SLOT_JOINTS

-- Geometry is big, so only the parts used most recently are kept. The finished MeshParts are
-- cached separately by MeshBaker.
local cache, order = {}, {}
local KEEP = 40

--[[
	Geometry for one part: { { joint = "ArmR", groups = { P = mesh, ... } }, ... }
	Coordinates are measured from the slot's origin (see PartVisuals), at scale 1.
	level adds one glowing rivet per part level.
]]
function RobotMeshes.build(slot: string, id: string, mirrored: boolean, level: number)
	local key = `{id}:{mirrored}:{level}`
	if cache[key] then
		return cache[key]
	end
	local joints = SLOT_JOINTS[slot]
	local side = if mirrored then -1 else 1
	local upper = Forge.kit()
	upper.side = side
	local lower = if joints[2] then Forge.kit() else upper
	lower.side = side
	if WEAPONS[id] then
		WEAPONS[id](upper)
	elseif BODY[id] then
		BODY[id](upper, lower)
	else
		local rows = PartVisuals[id]
		local shins = false
		for _, row in rows do
			if row.kind == "skip" then
				continue
			elseif row.kind then
				local args = row.args
				local low = row.kind == "hand" or row.kind == "piston" and args[2] < BEND
				if row.kind == "knee" then
					shins = true
				end
				if args[2] and mirrored then
					args = table.clone(args)
					args[1] = -args[1]
				end
				MECH[row.kind](if low then lower else upper, args)
			else
				shape(if row[7] < BEND then lower else upper, row)
			end
		end
		if shins then
			shin(lower)
		end
	end
	local main = PartVisuals[id][1]
	if main then
		for pip = 1, level do
			local at = spot(upper, main[6], main[7], main[8], main[9], main[10], main[11]) * CFrame.new((pip - (level + 1) / 2) * 0.28, main[4] * 0.36, -main[5] / 2)
			Forge.lathe(if main[7] < BEND then lower else upper, "D", { { -0.04, 0 }, { -0.04, 0.13 }, { 0.03, 0.13 }, { 0.05, 0.1 } }, at * AHEAD, { sides = 8 })
			Forge.lathe(if main[7] < BEND then lower else upper, "G", { { 0.045, 0.1 }, { 0.08, 0.05 }, { 0.085, 0 } }, at * AHEAD, { sides = 8 })
		end
	end
	local function named(joint: string): string
		return if mirrored then joint:gsub("R$", "L") else joint
	end
	local out = { { joint = named(joints[1]), groups = upper.groups } }
	if joints[2] then
		table.insert(out, { joint = named(joints[2]), groups = lower.groups })
	end
	cache[key] = out
	table.insert(order, key)
	if #order > KEEP then
		cache[table.remove(order, 1) :: string] = nil
	end
	return out
end

-- One compound canister in its cage, standing at the origin.
function RobotMeshes.canister()
	local k = Forge.kit()
	Forge.lathe(k, "D", { { -0.62, 0 }, { -0.62, 0.3 }, { -0.5, 0.42 }, { -0.36, 0.42, "A" }, { -0.32, 0.38, "A" }, { -0.32, 0.3 } }, STAND)
	Forge.lathe(k, "D", { { 0.32, 0.3 }, { 0.32, 0.38, "A" }, { 0.36, 0.42, "D" }, { 0.5, 0.42 }, { 0.62, 0.26, "A" }, { 0.76, 0.16, "A" }, { 0.76, 0 } }, STAND)
	Forge.cylinder(k, "G", 0.66, 0.31, STAND, false)
	for i = 0, 3 do
		local a = i / 4 * math.pi * 2 + 0.78
		Forge.box(k, "A", V(0.09, 0.72, 0.09), CFrame.new(math.cos(a) * 0.37, 0, math.sin(a) * 0.37), false)
	end
	return k.groups
end

return RobotMeshes
