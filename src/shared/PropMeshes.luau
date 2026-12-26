--[[
	Detailed models for scenery, built from code with MeshForge. Every prop stands on y = 0 and faces -Z.
	Each entry: { colors = { role = Color3 }, build = function(kit, seed) }.
	Roles "T" and "T2" stand for the tints the map chose (as P1 and P2).
]]
local Forge = require(script.Parent.MeshForge)

local V = Vector3.new
local rgb = Color3.fromRGB
local rad = math.rad
local STAND = CFrame.Angles(0, 0, math.pi / 2)
local AHEAD = CFrame.Angles(0, math.pi / 2, 0)

local BARK, BARK2 = rgb(116, 82, 58), rgb(92, 64, 46)
local STEEL = { D = rgb(74, 80, 90), A = rgb(170, 176, 186), K = rgb(42, 44, 50), Y = rgb(236, 176, 44) }

local Props = {}

local function at(x: number, y: number, z: number): CFrame
	return CFrame.new(x, y, z)
end
local function roll(seed: number, n: number): number
	return Forge.noise(V(seed * 3.17, n * 1.31, seed * 0.7 + n))
end

---------------------------------------------------------------- nature

local function trunk(k, seed: number, height: number, radius: number, bend: number)
	local a = roll(seed, 1) * 6.28
	local x, z = math.cos(a) * bend, math.sin(a) * bend
	Forge.tube(k, "P8", { V(0, -0.4, 0), V(x * 0.2, height * 0.3, z * 0.2), V(x * 0.8, height * 0.65, z * 0.8), V(x, height, z) }, radius, { sides = 8, steps = 2, taper = 0.55 })
	for i = 0, 4 do
		local b = i / 5 * 6.28 + roll(seed, i + 9)
		Forge.tube(k, "P9", { V(math.cos(b) * radius * 0.4, radius * 1.6, math.sin(b) * radius * 0.4), V(math.cos(b) * radius * 1.2, radius * 0.5, math.sin(b) * radius * 1.2), V(math.cos(b) * radius * 2.3, -0.3, math.sin(b) * radius * 2.3) }, radius * 0.42, { sides = 5, steps = 2, taper = 0.4 })
	end
	return V(x, height, z)
end

local function leafy(k, seed: number)
	local top = trunk(k, seed, 8.4, 0.95, 1.2)
	for i = 0, 5 do
		local a = i / 6 * 6.28 + roll(seed, i) * 0.9
		local reach = 3.4 + roll(seed, i + 20) * 1.3
		local y = top.Y + 1 + (i % 3) * 1.3
		Forge.tube(k, "P8", { top - V(0, 2 + i * 0.3, 0), top + V(math.cos(a) * reach * 0.5, 0, math.sin(a) * reach * 0.5), V(top.X + math.cos(a) * reach, y, top.Z + math.sin(a) * reach) }, 0.4, { sides = 5, steps = 2, taper = 0.4 })
		local w = 5.6 + roll(seed, i + 40) * 1.8
		local x, z = top.X + math.cos(a) * reach, top.Z + math.sin(a) * reach
		Forge.blob(k, "P" .. (i % 3 + 1), V(w, w * 0.76, w), at(x, y + 0.6, z), 0.2, seed + i, false, 11)
		-- Smaller clumps break up the outline
		for j = 0, 2 do
			local b = a + (j - 1) * 0.9
			local r = w * 0.4
			Forge.blob(k, "P" .. ((i + j) % 3 + 1), V(1, 0.8, 1) * w * 0.5, at(x + math.cos(b) * r, y + 0.4 + (j % 2) * 1.5, z + math.sin(b) * r), 0.22, seed + i * 3 + j, false, 8)
		end
	end
	Forge.blob(k, "P2", V(8, 6, 8), at(top.X, top.Y + 4.2, top.Z), 0.2, seed + 11)
	Forge.blob(k, "P1", V(5, 3.8, 5), at(top.X + 0.6, top.Y + 7, top.Z - 0.4), 0.2, seed + 17)
end
Props.oak = { colors = { P1 = rgb(92, 158, 62), P2 = rgb(116, 180, 72), P3 = rgb(70, 132, 56), P8 = BARK, P9 = BARK2 }, build = leafy }
Props.blossom = { colors = { P1 = rgb(246, 150, 190), P2 = rgb(255, 188, 214), P3 = rgb(226, 118, 168), P8 = rgb(98, 70, 62), P9 = rgb(82, 58, 52) }, build = leafy }

Props.pine = {
	colors = { P1 = rgb(52, 110, 62), P2 = rgb(66, 128, 66), P3 = rgb(84, 146, 72), P8 = BARK, P9 = BARK2 },
	build = function(k, seed)
		trunk(k, seed, 14, 0.8, 0.3)
		-- Drooping skirts of needles, each with a jagged hem
		for i = 0, 5 do
			local y, w = 4 + i * 2.35, 5.3 - i * 0.78
			local points = 11
			local role = "P" .. (i // 2 + 1)
			local tip = V(0, y + 4.2, 0)
			local mesh = k.groups.P
			local ring = {}
			for p = 0, points * 2 - 1 do
				local a = p / (points * 2) * 6.28 + i * 0.5
				local r = w * (if p % 2 == 0 then 1 else 0.74) * (0.94 + roll(seed + i, p) * 0.14)
				ring[p] = V(math.cos(a) * r, y - (if p % 2 == 0 then 0.55 else 0) - roll(seed, p + i) * 0.3, math.sin(a) * r)
			end
			for p = 0, points * 2 - 1 do
				local b, c = ring[p], ring[(p + 1) % (points * 2)]
				local n = (b - tip):Cross(c - tip).Unit
				if n.Y < 0 then
					n = -n
				end
				local soft = (n + V(b.X, 0, b.Z).Unit * 0.4).Unit
				Forge.tri(mesh, Forge.vert(mesh, role, tip, n, 1.12, 0), Forge.vert(mesh, role, b, soft, if p % 2 == 0 then 0.96 else 0.84, 0), Forge.vert(mesh, role, c, soft, if p % 2 == 0 then 0.84 else 0.96, 0))
				local under = V(0, y + 1.1, 0)
				Forge.tri(mesh, Forge.vert(mesh, role, under, -Vector3.yAxis, 0.4, 0), Forge.vert(mesh, role, b, -Vector3.yAxis, 0.55, 0), Forge.vert(mesh, role, c, -Vector3.yAxis, 0.55, 0))
			end
		end
	end,
}

Props.bush = {
	colors = { P1 = rgb(86, 150, 60), P2 = rgb(110, 174, 70), P3 = rgb(66, 126, 54) },
	build = function(k, seed)
		Forge.blob(k, "P1", V(5, 4, 4.6), at(0, 1.4, 0), 0.14, seed)
		Forge.blob(k, "P2", V(3.6, 3, 3.5), at(2, 1.1, 0.6), 0.14, seed + 3)
		Forge.blob(k, "P3", V(3.4, 2.8, 3.3), at(-2, 1, 0.4), 0.14, seed + 6)
		Forge.blob(k, "P2", V(2.6, 2.2, 2.6), at(0.4, 0.9, -1.9), 0.14, seed + 9)
		for i = 0, 7 do
			local a = i / 8 * 6.28 + roll(seed, i)
			local r = 0.7 + roll(seed, i + 30) * 0.9
			local c = at(math.cos(a) * r, 3.5 - r * 0.42, math.sin(a) * r)
			for p = 0, 3 do
				local d = p / 4 * 6.28
				Forge.blob(k, "PT", V(0.5, 0.2, 0.5), c * at(math.cos(d) * 0.26, 0, math.sin(d) * 0.26), 0, 1, false, 5)
			end
			Forge.blob(k, "Y", V(0.3, 0.3, 0.3), c * at(0, 0.08, 0), 0, 1, false, 5)
		end
	end,
}

Props.flowers = {
	colors = { P1 = rgb(74, 138, 58), P2 = rgb(96, 164, 66), Y = rgb(250, 206, 70) },
	build = function(k, seed)
		for i = 0, 6 do
			local a, r = roll(seed, i) * 6.28, 0.3 + roll(seed, i + 10) * 1.5
			local x, z, h = math.cos(a) * r, math.sin(a) * r, 1.1 + roll(seed, i + 20) * 0.7
			local lean = roll(seed, i + 30) * 0.4 - 0.2
			Forge.tube(k, "P1", { V(x, -0.1, z), V(x + lean * 0.4, h * 0.6, z), V(x + lean, h, z) }, 0.05, { sides = 4, steps = 1 })
			for s = -1, 1, 2 do
				Forge.blob(k, "P2", V(0.8, 0.08, 0.3), at(x + s * 0.3, h * 0.35, z) * CFrame.Angles(0, a, s * 0.6), 0, 1, false, 5)
			end
			local head = at(x + lean, h, z) * CFrame.Angles(lean, 0, lean)
			for p = 0, 5 do
				Forge.blob(k, "PT", V(0.62, 0.14, 0.38), head * CFrame.Angles(0, p / 6 * 6.28, 0.25) * at(0.34, 0, 0), 0, 1, false, 5)
			end
			Forge.blob(k, "Y", V(0.34, 0.24, 0.34), head * at(0, 0.06, 0), 0, 1, false, 6)
		end
	end,
}

Props.rocks = {
	colors = { P1 = rgb(136, 134, 130), P2 = rgb(156, 152, 144), P3 = rgb(96, 142, 66) },
	build = function(k, seed)
		Forge.blob(k, "P1", V(6, 4.8, 5), at(0, 1.5, 0), 0.24, seed, true)
		Forge.blob(k, "P2", V(3.6, 2.8, 3.4), at(3.4, 0.8, 1), 0.24, seed + 4, true)
		Forge.blob(k, "P1", V(1.8, 1.3, 1.6), at(-3, 0.4, 1.6), 0.2, seed + 8, true)
		Forge.blob(k, "P3", V(3.4, 0.7, 2.8), at(-0.2, 3.5, 0.1), 0.2, seed + 2)
	end,
}

---------------------------------------------------------------- street

Props.lamp = {
	colors = STEEL,
	build = function(k)
		Forge.lathe(k, "D", { { 0, 0 }, { 0, 0.95 }, { 0.25, 0.95 }, { 0.35, 0.78 }, { 0.9, 0.6 }, { 1.05, 0.66, "Y" }, { 1.2, 0.66, "D" }, { 1.3, 0.34 }, { 3, 0.27 }, { 3.05, 0.4, "Y" }, { 3.3, 0.4, "D" }, { 3.35, 0.26 }, { 10.6, 0.2 }, { 10.7, 0.44 }, { 10.95, 0.5 }, { 10.95, 0 } }, STAND)
		Forge.lathe(k, "D", { { 13, 0.9, nil, 0.5 }, { 12.95, 1.5 }, { 13.1, 1.56 }, { 13.35, 1.3 }, { 13.8, 0.4 }, { 14, 0.16, "Y" }, { 14.4, 0.1, "Y" }, { 14.5, 0 } }, STAND)
		for i = 0, 3 do
			local a = i / 4 * 6.28 + 0.785
			Forge.tube(k, "D", { V(math.cos(a) * 0.42, 10.9, math.sin(a) * 0.42), V(math.cos(a) * 1.15, 12, math.sin(a) * 1.15), V(math.cos(a) * 1.3, 13, math.sin(a) * 1.3) }, 0.08)
		end
		Forge.lathe(k, "G", { { 10.95, 0.3 }, { 11.2, 0.66 }, { 12, 0.86 }, { 12.7, 0.66 }, { 13, 0.3 } }, STAND)
	end,
}

Props.bench = {
	colors = { P1 = rgb(158, 106, 64), D = STEEL.D, A = STEEL.A, K = STEEL.K },
	build = function(k)
		for i = 0, 3 do
			Forge.box(k, "P1", V(6.4, 0.26, 0.54), at(0, 1.72, -0.98 + i * 0.62), false)
		end
		for i = 0, 2 do
			Forge.box(k, "P1", V(6.4, 0.5, 0.22), at(0, 2.4 + i * 0.62, 1.28 + i * 0.14) * CFrame.Angles(rad(12), 0, 0), false)
		end
		for _, s in { -1, 1 } do
			local x = s * 2.5
			Forge.tube(k, "D", { V(x, 0, -1.1), V(x, 0.9, -1.05), V(x, 1.5, -0.6), V(x, 1.52, 0.6), V(x, 1.6, 1), V(x, 2.4, 1.36), V(x, 4, 1.72) }, 0.14)
			Forge.tube(k, "D", { V(x, 0, 1.3), V(x, 0.8, 1.05), V(x, 1.5, 0.8) }, 0.14)
			Forge.tube(k, "D", { V(x, 1.7, -1.1), V(x, 2.6, -1.1), V(x, 2.8, -0.6), V(x, 2.75, 1.3) }, 0.11)
			for i = 0, 3 do
				Forge.bolt(k, V(x, 1.86, -0.98 + i * 0.62), Vector3.yAxis, 0.07)
			end
		end
	end,
}

Props.crate = {
	colors = { D = STEEL.D, A = STEEL.A, K = STEEL.K, Y = STEEL.Y },
	build = function(k)
		Forge.box(k, "PT", V(3.5, 3.5, 3.5), at(0, 1.8, 0))
		for _, x in { -1, 1 } do
			for _, z in { -1, 1 } do
				Forge.box(k, "D", V(0.42, 3.7, 0.42), at(x * 1.66, 1.85, z * 1.66), false)
				for _, y in { 0.35, 3.35 } do
					Forge.box(k, "A", V(0.62, 0.62, 0.62), at(x * 1.64, y, z * 1.64), false)
				end
			end
			Forge.tube(k, "K", { V(x * 1.82, 2.1, -0.6), V(x * 2.02, 2.1, -0.5), V(x * 2.02, 2.1, 0.5), V(x * 1.82, 2.1, 0.6) }, 0.09)
		end
		for _, y in { 0.24, 3.46 } do
			Forge.box(k, "D", V(3.6, 0.3, 3.6), at(0, y, 0), false)
		end
		for _, z in { -1, 1 } do
			Forge.box(k, "Y", V(1.5, 0.5, 0.08), at(0, 2.6, z * 1.8), false)
			Forge.lathe(k, "A", { { 0, 0.3 }, { 0.08, 0.3 }, { 0.1, 0.2 }, { 0.1, 0 } }, at(0, 1.4, z * 1.74) * CFrame.Angles(0, -z * math.pi / 2, 0))
		end
	end,
}

Props.barrel = {
	colors = { D = STEEL.D, A = STEEL.A, K = STEEL.K, Y = STEEL.Y },
	build = function(k)
		Forge.lathe(k, "PT", {
			{ 0, 0 }, { 0, 1.2 }, { 0.02, 1.38, "D" }, { 0.16, 1.38, "PT" }, { 0.2, 1.3 }, { 0.7, 1.32 }, { 1.16, 1.32 }, { 1.24, 1.42 }, { 1.38, 1.42 }, { 1.46, 1.32 },
			{ 1.6, 1.32, "Y" }, { 2.3, 1.32, "PT" }, { 2.48, 1.32 }, { 2.56, 1.42 }, { 2.7, 1.42 }, { 2.78, 1.32 }, { 3.7, 1.3 }, { 3.78, 1.38, "D" }, { 3.96, 1.38, "D" }, { 3.98, 1.24, "PT", 0.5 }, { 3.86, 1.2, "PT", 0.8 }, { 3.86, 0 },
		}, STAND, { sides = 20 })
		Forge.lathe(k, "A", { { 0, 0.24 }, { 0.1, 0.24 }, { 0.14, 0.18 }, { 0.14, 0 } }, at(0.7, 3.86, 0) * STAND)
		Forge.lathe(k, "A", { { 0, 0.13 }, { 0.08, 0.13 }, { 0.08, 0 } }, at(-0.8, 3.86, 0.2) * STAND)
	end,
}

Props.cone = {
	colors = { P1 = rgb(244, 98, 36), P2 = rgb(244, 244, 240), K = STEEL.K },
	build = function(k)
		Forge.box(k, "K", V(2.2, 0.24, 2.2), at(0, 0.12, 0), false)
		Forge.lathe(k, "P1", { { 0.2, 0.84 }, { 0.3, 0.8 }, { 1, 0.6, "P2", 1, 0 }, { 1.6, 0.44, "P1", 1, 0 }, { 2.1, 0.3, "P2", 1, 0 }, { 2.45, 0.2, "P1", 1, 0 }, { 2.75, 0.14 }, { 2.8, 0.08, nil, 0.4 }, { 2.6, 0.04, nil, 0.3 } }, STAND)
	end,
}

Props.tyre = {
	colors = { K = rgb(40, 41, 46), D = STEEL.D, A = STEEL.A },
	build = function(k)
		Forge.lathe(k, "K", { { 0.05, 1.1 }, { 0.02, 1.5 }, { 0.12, 1.95 }, { 0.28, 2.1, nil, 0.7 }, { 1.02, 2.1 }, { 1.18, 1.95 }, { 1.28, 1.5 }, { 1.25, 1.1, nil, 0.6 }, { 1, 1, nil, 0.4 }, { 0.3, 1, nil, 0.4 }, { 0.05, 1.1 } }, STAND, { sides = 24 })
		for i = 0, 17 do
			Forge.box(k, "K", V(0.34, 0.9, 0.16), CFrame.Angles(0, i / 18 * 6.28, 0) * at(0, 0.65, -2.1) * CFrame.Angles(0, 0, 0.5), false)
		end
	end,
}

Props.toolChest = {
	colors = { P1 = rgb(196, 48, 42), D = STEEL.D, A = STEEL.A, K = STEEL.K, Y = STEEL.Y },
	build = function(k)
		Forge.box(k, "P1", V(7, 4.8, 3), at(0, 3.3, 0))
		for i = 0, 4 do
			local h = if i < 2 then 1.16 else 0.68
			local y = if i < 2 then 1.6 + i * 1.26 else 3.86 + (i - 2) * 0.76
			Forge.box(k, "P1", V(6.4, h, 0.24), at(0, y, -1.55), false)
			Forge.box(k, "A", V(5.4, 0.12, 0.2), at(0, y + h * 0.36, -1.74), false)
		end
		Forge.box(k, "D", V(7.3, 0.4, 3.3), at(0, 5.9, 0))
		Forge.box(k, "K", V(6.8, 0.1, 2.8), at(0, 6.14, 0), false)
		for _, x in { -2.8, 2.8 } do
			for _, z in { -1, 1 } do
				Forge.lathe(k, "K", { { -0.2, 0 }, { -0.2, 0.44 }, { -0.14, 0.5 }, { 0.14, 0.5 }, { 0.2, 0.44, "A" }, { 0.2, 0.2, "A" }, { 0.26, 0 } }, at(x, 0.5, z))
				Forge.box(k, "D", V(0.6, 0.4, 0.5), at(x, 0.95, z), false)
			end
		end
		-- Tools left on top
		Forge.box(k, "A", V(2, 0.1, 0.3), at(-1.4, 6.24, 0.2) * CFrame.Angles(0, 0.5, 0), false)
		Forge.hex(k, "A", 0.14, 0.7, at(-0.5, 6.26, -0.3) * STAND)
		Forge.cylinder(k, "Y", 1, 0.16, at(1.8, 6.34, 0.3) * CFrame.Angles(0, 0.8, 0), false)
		Forge.cylinder(k, "A", 0.9, 0.06, at(1.8, 6.34, 0.3) * CFrame.Angles(0, 0.8, 0) * at(0.9, 0, 0), false)
		Forge.tube(k, "A", { V(3.5, 3, -1), V(3.95, 3, -0.9), V(3.95, 3, 0.9), V(3.5, 3, 1) }, 0.12)
	end,
}

Props.monitor = {
	colors = { P1 = rgb(58, 66, 84), D = STEEL.D, A = STEEL.A, K = STEEL.K, Y = STEEL.Y },
	build = function(k)
		Forge.lathe(k, "D", { { 0, 0 }, { 0, 1.5 }, { 0.2, 1.56 }, { 0.36, 1.4 }, { 0.5, 0.5 }, { 0.7, 0.34 }, { 3.6, 0.3 }, { 3.7, 0.44, "Y" }, { 3.9, 0.44, "D" }, { 4, 0.3 }, { 6, 0.3 }, { 6, 0 } }, at(0, 0, 0.55) * STAND)
		Forge.box(k, "P1", V(7.2, 4.8, 0.5), at(0, 6.4, 0.1))
		for _, s in { -1, 1 } do
			Forge.box(k, "D", V(0.34, 4.9, 0.62), at(s * 3.45, 6.4, -0.06), false)
			Forge.box(k, "D", V(7.2, 0.34, 0.62), at(0, 6.4 + s * 2.25, -0.06), false)
			for _, y in { 4.3, 8.5 } do
				Forge.bolt(k, V(s * 3.45, y, -0.38), -Vector3.zAxis, 0.1)
			end
		end
		Forge.tube(k, "K", { V(1, 5, 0.5), V(1.4, 3.5, 1.1), V(0.5, 1.5, 1), V(0.6, 0.1, 1.6) }, 0.1)
		Forge.vent(k, 3, 1.6, 5, at(0, 6.6, 0.42) * CFrame.Angles(0, math.pi, 0), "A")
	end,
}

---------------------------------------------------------------- arena pieces (miniature)

Props.car = {
	colors = { D = rgb(60, 64, 72), A = STEEL.A, K = STEEL.K, P2 = rgb(34, 42, 54), P3 = rgb(140, 84, 50) },
	build = function(k)
		-- A wrecked pickup: folded bonnet, dark glass, spoked wheels
		local oct = Forge.octagon
		Forge.loft(k, "PT", { { 0.7, oct(4.2, 9.2, 0.5) }, { 1.3, oct(4.7, 9.6, 0.6) }, { 2.05, oct(4.5, 9.3, 0.6) }, { 2.25, oct(4, 8.7, 0.6) } }, CFrame.new(), false)
		Forge.loft(k, "P2", { { 2.2, oct(3.9, 4.6, 0.5, 0, 0.4) }, { 3.5, oct(3.2, 2.9, 0.5, 0, 0.7) } }, CFrame.new(), false)
		Forge.loft(k, "PT", { { 3.46, oct(3.3, 3, 0.5, 0, 0.7) }, { 3.7, oct(2.9, 2.6, 0.5, 0, 0.7) } }, CFrame.new(), false)
		for _, s in { -1, 1 } do
			Forge.box(k, "PT", V(0.16, 1.5, 0.2), at(s * 1.72, 2.85, -0.72) * CFrame.Angles(0.55, 0, -s * 0.22), false)
			Forge.box(k, "PT", V(0.16, 1.5, 0.24), at(s * 1.76, 2.85, 1) * CFrame.Angles(0, 0, -s * 0.22), false)
			for _, z in { -2.9, 2.9 } do
				local out = at(s * 2.05, 0.95, z) * CFrame.Angles(0, if s > 0 then 0 else math.pi, 0)
				Forge.lathe(k, "K", { { -0.4, 0 }, { -0.4, 0.8 }, { -0.3, 0.95 }, { 0.26, 0.95 }, { 0.38, 0.82 }, { 0.38, 0.58, "A" }, { 0.26, 0.5, "A" }, { 0.26, 0.2, "A" }, { 0.4, 0.14, "A" }, { 0.4, 0 } }, out)
				Forge.lathe(k, "PT", { { -0.1, 1.02 }, { 0.4, 1.02 }, { 0.46, 1.12 }, { 0.4, 1.2 }, { -0.1, 1.2 } }, out, { from = -1.5, to = 1.5, sides = 9 })
			end
			Forge.lathe(k, "A", { { 0, 0.42 }, { 0.12, 0.42 }, { 0.14, 0.34, nil, 0.5 }, { 0.06, 0.2, nil, 0.6 }, { 0.05, 0 } }, at(s * 1.5, 1.6, -4.62) * AHEAD)
			Forge.box(k, "D", V(0.4, 0.3, 0.7), at(s * 2.5, 2.4, -0.9), false)
		end
		Forge.vent(k, 1.9, 0.7, 4, at(0, 1.6, -4.68), "A")
		Forge.box(k, "A", V(4.6, 0.36, 0.4), at(0, 0.95, -4.85), false)
		Forge.box(k, "A", V(4.6, 0.36, 0.4), at(0, 0.95, 4.8), false)
		Forge.plate(k, "P3", { { -1, -0.7 }, { 0.6, -0.9 }, { 1, 0.4 }, { -0.4, 0.8 } }, 0.06, at(0.4, 2.3, -3) * CFrame.Angles(-math.pi / 2, 0, 0.3), 1, false)
	end,
}

Props.container = {
	colors = { D = STEEL.D, A = STEEL.A, K = STEEL.K, P2 = rgb(222, 222, 216) },
	build = function(k)
		-- Corrugated walls, corner castings, doors with locking bars
		Forge.box(k, "PT", V(15.6, 6.2, 6.2), at(0, 3.3, 0), false)
		for i = 0, 25 do
			for _, s in { -1, 1 } do
				Forge.box(k, "PT", V(0.32, 5.6, 0.2), at(-7.35 + i * 0.588, 3.3, s * 3.16), false, { 1, 1 })
			end
		end
		for _, x in { -1, 1 } do
			for _, z in { -1, 1 } do
				Forge.box(k, "PT", V(0.5, 6.6, 0.5), at(x * 7.8, 3.3, z * 3.08), false)
				for _, y in { 0.3, 6.3 } do
					Forge.box(k, "D", V(0.7, 0.6, 0.7), at(x * 7.75, y, z * 3.05), false)
				end
			end
			for _, y in { 0.3, 6.3 } do
				Forge.box(k, "PT", V(0.46, 0.46, 6), at(x * 7.8, y, 0), false)
			end
		end
		for _, z in { -1, 1 } do
			for _, y in { 0.3, 6.3 } do
				Forge.box(k, "PT", V(15.4, 0.46, 0.46), at(0, y, z * 3.1), false)
			end
			Forge.box(k, "PT", V(0.16, 5.6, 2.8), at(7.86, 3.3, z * 1.45))
			for _, off in { 0.7, 2.1 } do
				Forge.cylinder(k, "A", 5.7, 0.09, at(8.04, 3.3, z * off) * STAND, false)
				Forge.box(k, "D", V(0.14, 0.2, 0.7), at(8.1, 2.7, z * off + 0.3), false)
			end
		end
		for i = 0, 3 do
			Forge.box(k, "P2", V(1.2, 1.5, 0.06), at(-3 + i * 1.7, 4, -3.29), false)
		end
	end,
}

Props.crucible = {
	colors = { D = rgb(66, 64, 70), A = rgb(150, 148, 152), K = STEEL.K, P1 = rgb(118, 66, 54), Y = STEEL.Y },
	build = function(k)
		Forge.loft(k, "P1", { { 0, Forge.octagon(6.4, 6.4, 1) }, { 6, Forge.octagon(6, 6, 1) }, { 12, Forge.octagon(6, 6, 1) }, { 15.6, Forge.octagon(6.6, 6.6, 1) } }, CFrame.new())
		for _, y in { 0.7, 7, 14 } do
			Forge.lathe(k, "D", { { -0.4, 3 }, { -0.4, 3.62 }, { -0.3, 3.72 }, { 0.3, 3.72 }, { 0.4, 3.62 }, { 0.4, 3 } }, at(0, y, 0) * STAND, { sides = 8, flat = true })
		end
		Forge.lathe(k, "D", { { 15.6, 0 }, { 15.6, 2.6 }, { 16.4, 3.6 }, { 19.4, 4.4 }, { 19.6, 4.7, "A" }, { 20.4, 4.7, "A" }, { 20.6, 4.5, "D" }, { 20.6, 4, "D", 0.4 }, { 19.8, 3.8, "D", 0.4 }, { 18, 3.4, "D", 0.3 } }, STAND, { sides = 22 })
		for _, s in { -1, 1 } do
			Forge.cylinder(k, "A", 1.4, 0.7, at(s * 4.9, 18.4, 0))
			Forge.tube(k, "K", { V(s * 3.2, 1.5, -1), V(s * 4, 6, -1.4), V(s * 3.4, 12, -1.2), V(s * 3.4, 16, -0.6) }, 0.3, { ribs = true, steps = 6 })
		end
	end,
}

Props.iceShard = {
	colors = { P1 = rgb(150, 216, 244), P2 = rgb(196, 236, 252), P3 = rgb(248, 252, 255) },
	build = function(k, seed)
		local function shard(role, x, z, r, h, lx, lz)
			local low, mid = {}, {}
			for i = 1, 6 do
				local a = i / 6 * 6.28 + roll(seed, i) * 0.6
				low[i] = { math.cos(a) * r, math.sin(a) * r }
				mid[i] = { math.cos(a) * r * 0.86, math.sin(a) * r * 0.86 }
			end
			local tip = {}
			for i = 1, 6 do
				tip[i] = { mid[i][1] * 0.12 + r * 0.2, mid[i][2] * 0.12 }
			end
			Forge.loft(k, role, { { -0.6, low }, { h * 0.72, mid }, { h, tip } }, at(x, 0, z) * CFrame.Angles(lx, 0, lz), false)
		end
		shard("P1", 0, 0, 2.7, 17, 0.02, 0.03)
		shard("P2", 2.6, 0.6, 1.6, 10.5, 0.05, -0.26)
		shard("P2", -2.4, -0.9, 1.4, 7.6, -0.16, 0.3)
		shard("P1", 0.4, -2.6, 1.1, 5.4, -0.34, 0.05)
		shard("P2", -0.6, 2.5, 1, 4.6, 0.36, 0.1)
		Forge.blob(k, "P3", V(11, 2.8, 10), at(0, 0.1, 0), 0.12, seed)
	end,
}

Props.fan = {
	colors = {},
	build = function(k)
		-- One spectator: body, head and two raised arms (colours come from the tints)
		Forge.lathe(k, "PT", { { 0, 0 }, { 0, 0.5 }, { 0.3, 0.62 }, { 1.1, 0.56 }, { 1.4, 0.3 }, { 1.45, 0 } }, STAND, { sides = 7 })
		Forge.ball(k, "PU", V(0.95, 1.02, 0.95), at(0, 1.92, 0), false)
		for _, s in { -1, 1 } do
			Forge.tube(k, "PT", { V(0.5 * s, 1.1, 0), V(0.82 * s, 1.5, -0.12), V(0.8 * s, 2.1, -0.2) }, 0.17, { sides = 5, steps = 1 })
			Forge.ball(k, "PU", V(0.34, 0.34, 0.34), at(0.8 * s, 2.24, -0.2), false)
		end
	end,
}

-- Plants are lit differently: no worn paint edges.
Props.plants = { oak = true, pine = true, blossom = true, bush = true, flowers = true, rocks = true, iceShard = true }

-- Colours for one prop. Tints replace the PT and PU roles.
function Props.palette(kind: string, tint: Color3?, tint2: Color3?)
	local out = table.clone(STEEL) :: { [string]: Color3 }
	for role, color in Props[kind].colors do
		out[role] = color
	end
	out.PT = tint or rgb(170, 120, 76)
	out.PU = tint2 or out.PT
	out.G = Color3.new(1, 1, 1)
	return out
end

return Props
