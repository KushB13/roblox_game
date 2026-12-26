--!native
--[[
	Makes 3D mesh geometry from code: rounded armour plates with panel seams, turned metal parts,
	hoses, springs, bolts and lenses. Nothing here touches the game world. It only fills lists of
	points, and MeshBaker (on each player's device) turns those lists into real MeshParts.

	A kit holds one list per finish: P painted, M bare metal, G glow, N white light, W glass.
	Every point remembers its role (which palette colour), its shade, and how exposed its edge is,
	so the same geometry can be painted, scratched and rusted without being rebuilt.
]]
local Forge = {}

export type Mesh = { p: { Vector3 }, n: { Vector3 }, r: { string }, s: { number }, e: { number }, t: { number } }

local V = Vector3.new
local FINISH: { [string]: string } = setmetatable({ P = "P", L = "P", Q = "P", S = "P", Y = "P", K = "P", D = "M", A = "M", G = "G", N = "N", W = "W" }, {
	-- Props use numbered colours (P1, P2, G1...), which share the finish of their first letter.
	__index = function(self, role)
		local finish = rawget(self, role:sub(1, 1)) or role
		self[role] = finish
		return finish
	end,
}) :: any
Forge.Finish = FINISH
-- Phones set this to false before anything is built: fewer sides, no seams or small bolts.
Forge.fine = true
-- Called between pieces, so a client can pause long jobs and keep its frame rate.
Forge.breathe = function() end

function Forge.kit()
	return { groups = {} :: { [string]: Mesh }, side = 1 }
end

local function meshFor(kit, role: string): Mesh
	local key = FINISH[role]
	local mesh = kit.groups[key]
	if not mesh then
		mesh = { p = {}, n = {}, r = {}, s = {}, e = {}, t = {} }
		kit.groups[key] = mesh
	end
	return mesh
end

-- Steady noise from 0 to 1 for a position: gives metal its uneven tone without random flicker.
local function noise(p: Vector3): number
	local x = math.sin(p.X * 12.99 + p.Y * 78.23 + p.Z * 37.72) * 43758.55
	return x - math.floor(x)
end
Forge.noise = noise

local function vert(m: Mesh, role: string, p: Vector3, n: Vector3, shade: number, edge: number): number
	local i = #m.p + 1
	m.p[i], m.n[i], m.r[i], m.s[i], m.e[i] = p, n, role, shade * (0.95 + noise(p) * 0.1), edge
	return i
end

-- Adds a triangle facing the way its normals point, whatever order the corners came in.
local function tri(m: Mesh, a: number, b: number, c: number)
	local p = m.p
	local cross = (p[b] - p[a]):Cross(p[c] - p[a])
	if cross.Magnitude < 1e-7 then
		return
	end
	if cross:Dot(m.n[a] + m.n[b] + m.n[c]) < 0 then
		b, c = c, b
	end
	local t = m.t
	local i = #t
	t[i + 1], t[i + 2], t[i + 3] = a, b, c
end
Forge.vert, Forge.tri = vert, tri

---------------------------------------------------------------- flat plates and solids

-- Moves every side of a flat outline inwards by d.
local function inset(poly: { Vector3 }, d: number): { Vector3 }
	local out = {}
	local n = #poly
	for i, v in poly do
		local a, b = (poly[(i - 2) % n + 1] - v).Unit, (poly[i % n + 1] - v).Unit
		out[i] = v + (a + b) * (d / math.max(a:Cross(b).Magnitude, 0.2))
	end
	return out
end

local function face(m: Mesh, role: string, poly: { Vector3 }, normal: Vector3, shade: number, edge: number?)
	local ids = {}
	for i, v in poly do
		ids[i] = vert(m, role, v, normal, shade, edge or 0.04)
	end
	for i = 2, #ids - 1 do
		tri(m, ids[1], ids[i], ids[i + 1])
	end
end

-- Strip between two matching outlines.
local function band(m: Mesh, role: string, outer: { Vector3 }, inner: { Vector3 }, normal: Vector3, s1: number, s2: number, edge: number)
	local a, b = {}, {}
	local n = #outer
	for i = 1, n do
		a[i], b[i] = vert(m, role, outer[i], normal, s1, edge), vert(m, role, inner[i], normal, s2, edge)
	end
	for i = 1, n do
		local j = i % n + 1
		tri(m, a[i], a[j], b[j])
		tri(m, a[i], b[j], b[i])
	end
end

-- How roomy an outline is: about its inner radius.
local function room(poly: { Vector3 }): number
	local area, around = Vector3.zero, 0
	for i, v in poly do
		local w = poly[i % #poly + 1]
		area += (v - poly[1]):Cross(w - poly[1])
		around += (w - v).Magnitude
	end
	return area.Magnitude / math.max(around, 1e-6)
end

local function hexBolt(kit, at: Vector3, normal: Vector3, r: number)
	if not Forge.fine and r < 0.1 then
		return
	end
	local m = meshFor(kit, "A")
	local u = normal:Cross(if math.abs(normal.Y) > 0.9 then Vector3.xAxis else Vector3.yAxis).Unit
	local w = normal:Cross(u)
	local low, high = {}, {}
	for i = 0, 5 do
		local a = i * math.pi / 3
		local dir = u * math.cos(a) + w * math.sin(a)
		low[i + 1], high[i + 1] = at + dir * r, at + dir * r * 0.84 + normal * r * 0.6
	end
	band(m, "A", low, high, normal, 0.6, 0.9, 0.2)
	face(m, "A", high, normal, 1.05)
end
Forge.bolt = hexBolt

-- Fills one side of an armour plate: panel seams, split plates and bolts, chosen from its size.
local function panel(kit, m: Mesh, role: string, poly: { Vector3 }, normal: Vector3, detail: boolean, tone: number)
	local r = room(poly)
	if not detail or not Forge.fine or r < 0.3 or #poly < 4 then
		face(m, role, poly, normal, tone)
		return
	end
	local pick = noise(poly[1] * 0.37 + normal)
	local border = math.clamp(r * (0.2 + pick * 0.16), 0.06, 0.3)
	local groove, depth = math.clamp(r * 0.07, 0.025, 0.06), math.clamp(r * 0.06, 0.02, 0.05)
	local p1 = inset(poly, border)
	band(m, role, poly, p1, normal, tone, tone, 0.06)
	local p2 = inset(p1, groove)
	for i, v in p2 do
		p2[i] = v - normal * depth
	end
	band(m, role, p1, p2, normal, 0.8, 0.34, 0.12)
	if r > 0.5 and pick > 0.45 then
		for _, corner in inset(poly, border * 0.5) do
			hexBolt(kit, corner, normal, math.clamp(border * 0.26, 0.035, 0.075))
		end
	end
	-- Long panels are split into two or three separate plates.
	local plates = { p2 }
	if #p2 == 4 then
		local long, wide = (p2[2] - p2[1]).Magnitude, (p2[3] - p2[2]).Magnitude
		local count = math.clamp(math.floor(math.max(long, wide) / math.min(long, wide) + 0.45), 1, 3)
		if count > 1 then
			local a, b, c, d = p2[1], p2[2], p2[3], p2[4]
			if wide > long then
				a, b, c, d = b, c, d, a
			end
			plates = {}
			for i = 1, count do
				local f, g = (i - 1) / count, i / count
				table.insert(plates, { a:Lerp(b, f), a:Lerp(b, g), d:Lerp(c, g), d:Lerp(c, f) })
			end
		end
	end
	for i, plate in plates do
		local top = inset(plate, groove)
		for k, v in top do
			top[k] = v + normal * depth
		end
		band(m, role, plate, top, normal, 0.34, 0.9, 0.2)
		local shade = tone * (0.93 + noise(top[1] + normal) * 0.12)
		local inner = room(top)
		if inner > 0.42 and (pick * 7 + i) % 1 > 0.45 then
			-- A second, slightly raised plate in the middle.
			local a = inset(top, inner * 0.3)
			band(m, role, top, a, normal, shade, shade, 0.05)
			local lift = {}
			for k, v in inset(a, depth) do
				lift[k] = v + normal * depth
			end
			band(m, role, a, lift, normal, 0.7, 1.08, 0.4)
			face(m, role, lift, normal, shade * 1.04)
		else
			face(m, role, top, normal, shade)
		end
	end
end

-- Which faces meet along each edge and around each corner. Worked out once per kind of solid.
local function topology(faces: { { number } })
	local owner = {}
	for f, loop in faces do
		for i, a in loop do
			owner[a * 1000 + loop[i % #loop + 1]] = { f = f, i = i, j = i % #loop + 1 }
		end
	end
	local edges, corners, seen = {}, {}, {}
	for f, loop in faces do
		for i, a in loop do
			local j = i % #loop + 1
			local b = loop[j]
			if a < b then
				local other = owner[b * 1000 + a]
				table.insert(edges, { f, i, j, other.f, other.j, other.i })
			end
			if not seen[a] then
				seen[a] = true
				local ring = {}
				local cf, ci = f, i
				repeat
					table.insert(ring, { cf, ci })
					local cl = faces[cf]
					local across = owner[cl[ci % #cl + 1] * 1000 + a]
					cf, ci = across.f, across.j
				until cf == f or #ring > 12
				table.insert(corners, ring)
			end
		end
	end
	return { faces = faces, edges = edges, corners = corners }
end

local BOX = topology({ { 1, 4, 3, 2 }, { 5, 6, 7, 8 }, { 1, 2, 6, 5 }, { 3, 4, 8, 7 }, { 2, 3, 7, 6 }, { 4, 1, 5, 8 } })
local WEDGE = topology({ { 1, 2, 3, 4 }, { 4, 3, 6, 5 }, { 1, 5, 6, 2 }, { 1, 4, 5 }, { 2, 6, 3 } })
local PRISMS = {}
local function prismTopology(n: number)
	if not PRISMS[n] then
		local front, back, faces = {}, {}, {}
		for i = 1, n do
			front[i] = i
			back[i] = 2 * n + 1 - i
			local j = i % n + 1
			table.insert(faces, { i, n + i, n + j, j })
		end
		table.insert(faces, 1, back)
		table.insert(faces, 1, front)
		PRISMS[n] = topology(faces)
	end
	return PRISMS[n]
end

-- Any convex solid with rounded edges. `detail` adds panel seams and bolts to the larger faces.
local function solid(kit, role: string, shape, points: { Vector3 }, chamfer: number, detail: boolean)
	Forge.breathe()
	local m = meshFor(kit, role)
	local centre = Vector3.zero
	for _, p in points do
		centre += p / #points
	end
	local normals, rims = {}, {}
	for f, loop in shape.faces do
		local poly, n = {}, Vector3.zero
		for i, index in loop do
			poly[i] = points[index]
		end
		for i, a in poly do
			local b = poly[i % #poly + 1]
			n += (a - poly[1]):Cross(b - poly[1])
		end
		n = if n.Magnitude > 1e-9 then n.Unit else Vector3.yAxis
		if n:Dot(poly[1] - centre) < 0 then
			n = -n
		end
		normals[f], rims[f] = n, if chamfer > 0 then inset(poly, chamfer) else poly
		-- Undersides are a little darker, as if light rarely reaches them.
		panel(kit, m, role, rims[f], n, detail, if n.Y < -0.5 then 0.8 elseif n.Y > 0.5 then 1.04 else 0.97)
	end
	if chamfer <= 0 then
		return
	end
	for _, e in shape.edges do
		local a, b, c, d = rims[e[1]][e[2]], rims[e[1]][e[3]], rims[e[4]][e[6]], rims[e[4]][e[5]]
		local n1, n2 = normals[e[1]], normals[e[4]]
		local ia, ib = vert(m, role, a, n1, 1.08, 0.3 + noise(a) * 0.5), vert(m, role, b, n1, 1.08, 0.3 + noise(b) * 0.5)
		local ic, id = vert(m, role, c, n2, 1.08, 0.3 + noise(c) * 0.5), vert(m, role, d, n2, 1.08, 0.3 + noise(d) * 0.5)
		tri(m, ia, ib, ic)
		tri(m, ia, ic, id)
	end
	for _, ring in shape.corners do
		local ids = {}
		for i, at in ring do
			ids[i] = vert(m, role, rims[at[1]][at[2]], normals[at[1]], 1.1, 0.85)
		end
		for i = 2, #ids - 1 do
			tri(m, ids[1], ids[i], ids[i + 1])
		end
	end
end

local function bevelFor(size: Vector3): number
	local least = math.min(size.X, size.Y, size.Z)
	return if least < 0.09 or not Forge.fine and least < 0.3 then 0 else math.clamp(least * 0.16, 0.012, 0.11)
end

-- Box, optionally narrower at the top. taper = { x scale, z scale } of the top face.
function Forge.box(kit, role: string, size: Vector3, cf: CFrame, detail: boolean?, taper: { number }?)
	local h = size / 2
	local tx, tz = if taper then taper[1] else 1, if taper then taper[2] else 1
	solid(kit, role, BOX, {
		cf * V(-h.X, -h.Y, -h.Z), cf * V(h.X, -h.Y, -h.Z), cf * V(h.X, -h.Y, h.Z), cf * V(-h.X, -h.Y, h.Z),
		cf * V(-h.X * tx, h.Y, -h.Z * tz), cf * V(h.X * tx, h.Y, -h.Z * tz), cf * V(h.X * tx, h.Y, h.Z * tz), cf * V(-h.X * tx, h.Y, h.Z * tz),
	}, bevelFor(size), detail ~= false)
end

-- Same corners as Roblox's WedgePart: low at the front, full height at the back.
function Forge.wedge(kit, role: string, size: Vector3, cf: CFrame, detail: boolean?)
	local h = size / 2
	solid(kit, role, WEDGE, {
		cf * V(-h.X, -h.Y, -h.Z), cf * V(h.X, -h.Y, -h.Z), cf * V(h.X, -h.Y, h.Z), cf * V(-h.X, -h.Y, h.Z), cf * V(-h.X, h.Y, h.Z), cf * V(h.X, h.Y, h.Z),
	}, bevelFor(size) * 0.8, detail ~= false)
end

-- A plate cut to a convex outline. Outline points are { x, y }; thickness runs along Z.
-- `shrink` (default 1) makes the front face smaller, for sloped armour.
function Forge.plate(kit, role: string, outline: { { number } }, thickness: number, cf: CFrame, shrink: number?, detail: boolean?)
	local n = #outline
	local points = {}
	local k = shrink or 1
	local cx, cy = 0, 0
	for _, o in outline do
		cx += o[1] / n
		cy += o[2] / n
	end
	for i, o in outline do
		points[i] = cf * V(cx + (o[1] - cx) * k, cy + (o[2] - cy) * k, -thickness / 2)
		points[n + i] = cf * V(o[1], o[2], thickness / 2)
	end
	solid(kit, role, prismTopology(n), points, math.clamp(thickness * 0.2, 0.01, 0.08), detail ~= false)
end

--[[
	A sculpted hull: stacked outlines joined by flat facets, like sheet armour folded over a frame.
	sections = { { y, { { x, z }, ... } }, ... } from bottom to top, all with the same number of points.
	open leaves out the end caps.
]]
function Forge.loft(kit, role: string, sections, cf: CFrame, detail: boolean?, open: boolean?)
	local m = meshFor(kit, role)
	local rings, centres = {}, {}
	for s, section in sections do
		local ring, centre = {}, Vector3.zero
		for i, o in section[2] do
			ring[i] = cf * V(o[1], section[1], o[2])
			centre += ring[i] / #section[2]
		end
		rings[s], centres[s] = ring, centre
	end
	local n = #rings[1]
	local up = cf.UpVector
	local function facet(poly, inside: Vector3)
		local normal = Vector3.zero
		for i, a in poly do
			local b = poly[i % #poly + 1]
			normal += (a - poly[1]):Cross(b - poly[1])
		end
		if normal.Magnitude < 1e-5 then
			return
		end
		normal = normal.Unit
		if normal:Dot(poly[1]:Lerp(poly[3], 0.5) - inside) < 0 then
			normal = -normal
		end
		-- The folded edge catches light and loses its paint first.
		local lip = math.min(room(poly) * 0.16, 0.035)
		local rim = inset(poly, lip)
		local tone = if normal.Y < -0.5 then 0.8 elseif normal.Y > 0.5 then 1.05 else 0.96
		band(m, role, poly, rim, normal, 1.12, 1.02, 0.5)
		panel(kit, m, role, rim, normal, detail ~= false, tone)
	end
	for s = 1, #rings - 1 do
		local a, b = rings[s], rings[s + 1]
		for i = 1, n do
			local j = i % n + 1
			facet({ a[i], a[j], b[j], b[i] }, (centres[s] + centres[s + 1]) / 2)
		end
	end
	if not open then
		face(m, role, rings[1], -up, 0.75)
		face(m, role, rings[#rings], up, 1.02)
	end
end

-- Outline for loft: a box w by d with its corners cut by c, moved to (x, z).
function Forge.octagon(w: number, d: number, c: number, x: number?, z: number?): { { number } }
	local a, b, ox, oz = w / 2, d / 2, x or 0, z or 0
	return { { ox - a + c, oz - b }, { ox + a - c, oz - b }, { ox + a, oz - b + c }, { ox + a, oz + b - c }, { ox + a - c, oz + b }, { ox - a + c, oz + b }, { ox - a, oz + b - c }, { ox - a, oz - b + c } }
end

---------------------------------------------------------------- turned parts

local function segments(radius: number): number
	local sides = if radius < 0.1 then 5 elseif radius < 0.2 then 7 elseif radius < 0.45 then 10 elseif radius < 0.8 then 14 elseif radius < 2 then 18 else 26
	return if Forge.fine then sides else math.max(5, math.floor(sides * 0.6))
end

--[[
	Spins a profile around the X axis. profile = { { x, radius, role?, shade?, edge? }, ... } listed from
	the -X end to the +X end. The role on a point colours the strip that starts there.
	opts: sides, flat (faceted, for hexagons), scale (stretch), from and to (partial turn, radians)
]]
function Forge.lathe(kit, role: string, profile, cf: CFrame, opts)
	Forge.breathe()
	opts = opts or {}
	local most = 0
	for _, point in profile do
		most = math.max(most, point[2])
	end
	local stretch: Vector3 = opts.scale or Vector3.one
	local sides = opts.sides or segments(most * math.max(stretch.Y, stretch.Z))
	local first, last = opts.from or 0, opts.to or math.pi * 2
	local ring = {}
	for i = 0, sides do
		local a = first + (last - first) * i / sides
		ring[i] = V(0, math.cos(a), math.sin(a))
	end
	local turn = cf.Rotation
	for k = 1, #profile - 1 do
		local a, b = profile[k], profile[k + 1]
		local dx, dr = b[1] - a[1], b[2] - a[2]
		if math.abs(dx) + math.abs(dr) < 1e-5 then
			continue
		end
		local paint = a[3] or role
		local m = meshFor(kit, paint)
		local shade, edge = a[4] or 1, a[5] or (if math.abs(dx) < 0.13 and math.abs(dr) < 0.13 and dr ~= 0 and dx ~= 0 then 0.55 else 0.07)
		local function normal(i: number, bend: number): Vector3
			local n = if opts.smooth then V(bend, 0, 0) + ring[i] * math.sqrt(math.max(0, 1 - bend * bend)) else V(-dr, 0, 0) + ring[i] * dx
			return turn * (n / stretch).Unit
		end
		local function push(point, i: number, face: number?): number
			local n = if face then (normal(face, 0) + normal(face + 1, 0)).Unit else normal(i, point[1] / (opts.smooth or 1))
			return vert(m, paint, cf * ((V(point[1], 0, 0) + ring[i] * point[2]) * stretch), n, shade, edge)
		end
		if opts.flat then
			for i = 0, sides - 1 do
				local p, q, r, s = push(a, i, i), push(a, i + 1, i), push(b, i + 1, i), push(b, i, i)
				tri(m, p, q, r)
				tri(m, p, r, s)
			end
		else
			local low, high = {}, {}
			for i = 0, sides do
				low[i], high[i] = push(a, i), push(b, i)
			end
			for i = 0, sides - 1 do
				tri(m, low[i], low[i + 1], high[i + 1])
				tri(m, low[i], high[i + 1], high[i])
			end
		end
	end
end

-- Cylinder along X with machined ends and seams.
function Forge.cylinder(kit, role: string, length: number, radius: number, cf: CFrame, detail: boolean?)
	local h = length / 2
	local c = math.clamp(math.min(length, radius) * 0.18, 0.01, 0.09)
	local profile = {}
	local function add(...)
		table.insert(profile, { ... })
	end
	if detail == false or radius < 0.2 or not Forge.fine then
		add(-h, 0)
		add(-h, radius - c)
		add(c - h, radius)
		add(h - c, radius)
		add(h, radius - c)
		add(h, 0)
	else
		local lip, dip = radius * 0.72, math.min(length * 0.2, 0.05)
		add(-h, 0)
		add(-h, lip - dip, nil, 0.35)
		add(dip - h, lip - dip * 0.5, nil, 0.35)
		add(-h, lip, nil, 1)
		add(-h, radius - c)
		add(c - h, radius)
		-- Ring seams along the body, more of them on longer cylinders.
		local count = math.clamp(math.floor(length / radius * 0.9), 0, 3)
		for i = 1, count do
			local x = -h + length * i / (count + 1)
			add(x - 0.035, radius, nil, 0.4)
			add(x, radius - 0.035, nil, 0.4)
			add(x + 0.035, radius)
		end
		add(h - c, radius)
		add(h, radius - c)
		add(h, lip, nil, 0.35)
		add(h - dip, lip - dip * 0.5, nil, 0.35)
		add(h, lip - dip)
		add(h, 0)
	end
	Forge.lathe(kit, role, profile, cf)
	if detail ~= false and radius > 0.62 then
		for _, s in { -1, 1 } do
			local out = cf.RightVector * s
			for i = 0, 4 do
				local a = i / 5 * math.pi * 2
				hexBolt(kit, cf * V(h * s, math.cos(a) * radius * 0.85, math.sin(a) * radius * 0.85), out, math.min(radius * 0.08, 0.07))
			end
		end
	end
end

-- Ring with its hole along X.
function Forge.ring(kit, role: string, length: number, outer: number, inner: number, cf: CFrame, opts)
	local h = length / 2
	local c = math.min(length, outer - inner) * 0.24
	Forge.lathe(kit, role, {
		{ -h, inner + c }, { -h, outer - c }, { c - h, outer }, { h - c, outer }, { h, outer - c }, { h, inner + c },
		{ h - c, inner, nil, 0.7 }, { c - h, inner, nil, 0.7 }, { -h, inner + c },
	}, cf, opts)
end

-- Hexagonal nut along X.
function Forge.hex(kit, role: string, length: number, width: number, cf: CFrame)
	local h, r = length / 2, width / math.sqrt(3)
	local c = math.min(length, width) * 0.12
	Forge.lathe(kit, role, { { -h, 0 }, { -h, r * 0.42, nil, 0.4 }, { -h + c, r * 0.5, nil, 0.4 }, { -h, r * 0.56 }, { -h, r - c }, { c - h, r }, { h - c, r }, { h, r - c }, { h, r * 0.56, nil, 0.4 }, { h - c, r * 0.5, nil, 0.4 }, { h, r * 0.42 }, { h, 0 } }, cf, { sides = 6, flat = true })
end

-- Ball or stretched ball. `half` keeps only the upper half (a dome) and adds a rolled rim.
function Forge.ball(kit, role: string, size: Vector3, cf: CFrame, half: boolean?, seam: boolean?)
	local least = math.max(size.X, size.Y, size.Z) / 2
	local rows = if least < 0.3 then 4 elseif least < 0.8 then 7 else 10
	local profile = {}
	if half then
		-- Laid along X, then turned so the dome points up.
		local up = cf * CFrame.new(0, -size.Y / 2, 0) * CFrame.Angles(0, 0, math.pi / 2)
		for i = 0, rows // 2 + 2 do
			local a = i / (rows // 2 + 2) * math.pi / 2
			profile[i + 1] = { math.sin(a), math.cos(a) }
		end
		local stretch = V(size.Y, size.X / 2, size.Z / 2)
		Forge.lathe(kit, role, profile, up, { smooth = 1, scale = stretch })
		if seam ~= false and least > 0.4 then
			local lip = 0.09 / size.Y
			Forge.lathe(kit, role, { { -0.01, 0 }, { -0.01, 1.02 }, { 0, 1.045 }, { lip, 1.045 }, { lip * 1.4, 1.02, nil, 0.35 }, { lip * 1.4, 0.98 } }, up, { scale = stretch })
			Forge.lathe(kit, role, { { 0.46, 0.92, nil, 0.4 }, { 0.47, 0.9, nil, 0.4 }, { 0.5, 0.886, nil, 1.1 }, { 0.56, 0.852, nil, 1.1 }, { 0.565, 0.8 } }, up, { scale = stretch })
		end
		return
	end
	for i = 0, rows do
		local a = i / rows * math.pi
		profile[i + 1] = { -math.cos(a), math.sin(a) }
	end
	Forge.lathe(kit, role, profile, cf, { smooth = 1, scale = size / 2 })
	if seam and least > 0.35 then
		Forge.lathe(kit, "D", { { -0.05, 0.99 }, { -0.04, 1.025 }, { 0.04, 1.025 }, { 0.05, 0.99 } }, cf, { scale = size / 2 })
	end
end

-- Steady smooth lumps: a few overlapping waves, different for every seed.
local function lumps(d: Vector3, seed: number): number
	return math.sin(d.X * 3.1 + seed * 1.7) * math.cos(d.Y * 2.7 + seed * 2.3) * 0.5 + math.sin(d.Z * 4.3 + d.X * 2.2 + seed) * 0.32 + math.sin(d.Y * 6.1 + d.Z * 5.3 + seed * 3.1) * 0.18
end

--[[
	A lumpy round shape. Smooth ones are leaf clumps, lit from above and dark underneath.
	With facets = true it becomes a chipped boulder.
]]
function Forge.blob(kit, role: string, size: Vector3, cf: CFrame, lump: number, seed: number, facets: boolean?, sides: number?)
	Forge.breathe()
	local m = meshFor(kit, role)
	local around = sides or (if facets then 9 else 14)
	around = if Forge.fine then around else math.max(6, around * 2 // 3)
	local rows = around // 2 + (if facets then 1 else 2)
	local half = size / 2
	local function at(i: number, k: number): Vector3
		local a, b = i / rows * math.pi, (k % around) / around * math.pi * 2 + (if facets then (i % 2) * math.pi / around else 0)
		local d = V(math.sin(a) * math.cos(b), -math.cos(a), math.sin(a) * math.sin(b))
		return d * half * (1 + lumps(d * (if facets then 1.7 else 1.3), seed) * lump)
	end
	local grid = {}
	for i = 0, rows do
		grid[i] = {}
		for k = 0, around do
			grid[i][k] = at(i, k)
		end
	end
	if facets then
		local function facet(a: Vector3, b: Vector3, c: Vector3)
			local n = (b - a):Cross(c - a)
			if n.Magnitude < 1e-6 then
				return
			end
			n = n.Unit
			if n:Dot(a + b + c) < 0 then
				n = -n
			end
			local world = cf.Rotation * n
			local shade = 0.86 + world.Y * 0.16 + noise(a + b) * 0.12
			tri(m, vert(m, role, cf * a, world, shade, 0.1), vert(m, role, cf * b, world, shade, 0.1), vert(m, role, cf * c, world, shade, 0.1))
		end
		for i = 0, rows - 1 do
			for k = 0, around - 1 do
				facet(grid[i][k], grid[i][k + 1], grid[i + 1][k + 1])
				facet(grid[i][k], grid[i + 1][k + 1], grid[i + 1][k])
			end
		end
		return
	end
	local ids = {}
	for i = 0, rows do
		ids[i] = {}
		for k = 0, around do
			local p = grid[i][k]
			local n
			if i == 0 or i == rows then
				n = V(0, if i == 0 then -1 else 1, 0)
			else
				n = (grid[i + 1][k] - grid[i - 1][k]):Cross(grid[i][(k + 1) % around] - grid[i][(k - 1) % around])
				n = if n.Magnitude > 1e-6 then n.Unit else p.Unit
				if n:Dot(p) < 0 then
					n = -n
				end
			end
			local world = cf.Rotation * n
			local height = p.Y / size.Y + 0.5
			ids[i][k] = vert(m, role, cf * p, world, 0.6 + height * 0.42 + lumps(p.Unit * 2.4, seed + 5) * 0.12, 0)
		end
	end
	for i = 0, rows - 1 do
		for k = 0, around - 1 do
			tri(m, ids[i][k], ids[i][k + 1], ids[i + 1][k + 1])
			tri(m, ids[i][k], ids[i + 1][k + 1], ids[i + 1][k])
		end
	end
end

---------------------------------------------------------------- hoses, springs and pistons

-- Round hose through a list of points. ribs adds corrugations.
function Forge.tube(kit, role: string, points: { Vector3 }, radius: number, opts)
	opts = opts or {}
	local steps, sides = opts.steps or 3, opts.sides or 5
	if not Forge.fine then
		steps, sides = math.max(1, steps // 2), 4
	end
	local path = {}
	local n = #points
	for i = 1, n - 1 do
		local a, b, c, d = points[math.max(i - 1, 1)], points[i], points[i + 1], points[math.min(i + 2, n)]
		for k = 0, steps - 1 do
			local t = k / steps
			table.insert(path, ((b * 2) + (c - a) * t + (a * 2 - b * 5 + c * 4 - d) * t * t + (b * 3 - a - c * 3 + d) * t * t * t) * 0.5)
		end
	end
	table.insert(path, points[n])
	local m = meshFor(kit, role)
	local up: Vector3? = nil
	local last
	for i, p in path do
		local ahead = (path[math.min(i + 1, #path)] - path[math.max(i - 1, 1)])
		ahead = if ahead.Magnitude > 1e-6 then ahead.Unit else Vector3.yAxis
		local side = ahead:Cross(up or (if math.abs(ahead.Y) > 0.9 then Vector3.xAxis else Vector3.yAxis))
		side = if side.Magnitude > 1e-4 then side.Unit else ahead:Cross(Vector3.zAxis).Unit
		up = side:Cross(ahead)
		local ring = {}
		local swell = if opts.ribs and i % 2 == 0 then 0.8 else 1
		for k = 0, sides do
			local a = k / sides * math.pi * 2
			local dir = side * math.cos(a) + (up :: Vector3) * math.sin(a)
			ring[k] = vert(m, role, p + dir * radius * swell * (1 + ((opts.taper or 1) - 1) * (i - 1) / math.max(#path - 1, 1)), dir, if swell < 1 then 0.6 else 1.05, 0.08)
		end
		if last then
			for k = 0, sides - 1 do
				tri(m, last[k], last[k + 1], ring[k + 1])
				tri(m, last[k], ring[k + 1], ring[k])
			end
		end
		last = ring
	end
end

-- Coil spring along Y of cf.
function Forge.coil(kit, role: string, length: number, radius: number, wire: number, turns: number, cf: CFrame)
	local points = {}
	local count = turns * (if Forge.fine then 8 else 6)
	for i = 0, count do
		local a = i / count * turns * math.pi * 2
		points[i + 1] = cf * V(math.cos(a) * radius, (i / count - 0.5) * length, math.sin(a) * radius)
	end
	Forge.tube(kit, role, points, wire, { steps = 1, sides = 5 })
end

-- Hydraulic cylinder between two points: sleeve, gland ring, polished rod and an eye at each end.
function Forge.ram(kit, a: Vector3, b: Vector3, radius: number, role: string?)
	local length = (b - a).Magnitude
	local along = CFrame.lookAt(a, b, if math.abs((b - a).Unit.Y) > 0.95 then Vector3.zAxis else Vector3.yAxis) * CFrame.Angles(0, math.pi / 2, 0) -- X runs from a to b
	local split, r = length * 0.58, radius
	Forge.lathe(kit, role or "D", {
		{ 0, 0 }, { 0, r * 0.8 }, { r * 0.25, r },
		{ split - r * 0.7, r }, { split - r * 0.7, r * 1.16, "A" }, { split - r * 0.15, r * 1.16, "A" }, { split, r, "A" }, { split, r * 0.56, "A", 0.5 },
		{ split + 0.001, r * 0.56, "A", 1.12, 0.6 }, { length, r * 0.56, "A" }, { length, 0 },
	}, along)
	for _, p in { a, b } do
		Forge.cylinder(kit, "D", r * 1.7, r * 0.62, CFrame.new(p) * along.Rotation * CFrame.Angles(0, math.pi / 2, 0), false)
	end
end

-- Recessed vent with angled slats, facing -Z of cf.
function Forge.vent(kit, w: number, h: number, count: number, cf: CFrame, slat: string)
	local t = 0.1
	for _, s in { -1, 1 } do
		Forge.box(kit, "D", V(t, h, 0.2), cf * CFrame.new(s * (w - t) / 2, 0, 0), false)
		Forge.box(kit, "D", V(w, t, 0.2), cf * CFrame.new(0, s * (h - t) / 2, 0), false)
	end
	Forge.box(kit, "D", V(w - t, h - t, 0.05), cf * CFrame.new(0, 0, 0.06), false)
	for i = 1, count do
		Forge.box(kit, slat, V(w - t * 1.8, (h - t * 2) / count * 0.5, 0.05), cf * CFrame.new(0, (h - t * 2) * ((i - 0.5) / count - 0.5), -0.03) * CFrame.Angles(0.45, 0, 0), false)
	end
end

-- Camera lens facing -Z of cf: stepped housing, bezel, dark bore and a glowing iris.
function Forge.lens(kit, d: number, cf: CFrame)
	local r = d * 0.5
	local axis = cf * CFrame.Angles(0, -math.pi / 2, 0) -- X points backwards out of the lens' rear
	axis *= CFrame.Angles(0, math.pi, 0)
	Forge.lathe(kit, "D", {
		{ -r * 0.9, 0 }, { -r * 0.9, r * 1.1 }, { -r * 0.6, r * 1.26 }, { r * 0.1, r * 1.26, nil, 0.4 }, { r * 0.14, r * 1.18, nil, 0.4 }, { r * 0.2, r * 1.26 },
		{ r * 0.45, r * 1.26, "A" }, { r * 0.62, r * 1.14, "A" }, { r * 0.62, r * 0.96, "D", 0.5 }, { r * 0.3, r * 0.86, "D", 0.35 }, { r * 0.24, r * 0.8, "D", 0.8 }, { r * 0.24, r * 0.7, "D", 0.3 }, { r * 0.12, r * 0.62 },
	}, axis)
	Forge.lathe(kit, "G", { { r * 0.13, r * 0.64 }, { r * 0.13, r * 0.36 } }, axis)
	Forge.lathe(kit, "D", { { r * 0.13, r * 0.37 }, { r * 0.22, r * 0.34, nil, 0.5 }, { r * 0.22, r * 0.24 } }, axis)
	Forge.lathe(kit, "G", { { r * 0.2, r * 0.25 }, { r * 0.27, r * 0.12 }, { r * 0.28, 0 } }, axis)
	Forge.ball(kit, "G", Vector3.one * r * 0.2, axis * CFrame.new(r * 0.34, r * 0.4, -r * 0.34))
	for i = 0, 5 do
		local a = i / 6 * math.pi * 2 + 0.3
		hexBolt(kit, axis * V(r * 0.6, math.cos(a) * r * 1.05, math.sin(a) * r * 1.05), axis.RightVector, r * 0.07)
	end
end

---------------------------------------------------------------- finishing

local STEEL, RUST = Color3.fromRGB(168, 164, 158), Color3.fromRGB(104, 56, 30)

-- Final colour of every point. worn: 0 fresh, 1 wrecked.
function Forge.paint(mesh: Mesh, palette: { [string]: Color3 }, worn: number): { Color3 }
	local out = table.create(#mesh.p)
	for i, role in mesh.r do
		local base = palette[role]
		local s = mesh.s[i]
		local r, g, b = base.R * s, base.G * s, base.B * s
		if FINISH[role] == "P" or FINISH[role] == "M" then
			local grain = noise(mesh.p[i] * 1.7)
			if FINISH[role] == "P" and role ~= "K" then
				-- Paint rubs off exposed edges first.
				local bare = math.clamp(mesh.e[i] * (0.38 + worn * 1.5), 0, 0.92)
				r, g, b = r + (STEEL.R - r) * bare, g + (STEEL.G - g) * bare, b + (STEEL.B - b) * bare
			end
			if worn > 0 then
				local rust = math.clamp((worn * 1.25 - grain) * 1.6, 0, 0.8) * (if role == "K" then 0.2 else 1)
				local dirt = 1 - worn * 0.3
				r, g, b = (r + (RUST.R - r) * rust) * dirt, (g + (RUST.G - g) * rust) * dirt, (b + (RUST.B - b) * rust) * dirt
			end
		end
		out[i] = Color3.new(math.clamp(r, 0, 1), math.clamp(g, 0, 1), math.clamp(b, 0, 1))
	end
	return out
end

-- Middle and size of the box around a mesh.
function Forge.bounds(mesh: Mesh): (Vector3, Vector3)
	local low, high = Vector3.one * math.huge, Vector3.one * -math.huge
	for _, p in mesh.p do
		low, high = low:Min(p), high:Max(p)
	end
	return (low + high) / 2, high - low
end

return Forge
