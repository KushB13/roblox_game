--[[
	Server-authoritative combat simulation for one match.

	The engine knows nothing about Roblox instances. MatchService feeds it robot
	positions each frame and carries out what it asks for through `hooks`:
	  hooks.raycast(from, to) -> Vector3?      first arena surface between two points
	  hooks.emit(event)                        tell clients to draw something
	  hooks.move(fighter, kind, vector)        kind = "impulse" | "teleport"

	Clients only ever send "I pressed slot N, aiming at this point".
]]
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local Compounds = require(Shared.Compounds)

local Engine = {}
Engine.__index = Engine

-- Two dials for overall pacing. Compounds are meant to decide fights; weapons fill the gaps.
Engine.WeaponScale = 0.24
Engine.CompoundScale = 0.55
Engine.SustainScale = 0.62 -- shields and healing, kept in step with the damage dials

local MUZZLE = Vector3.new(0, 0.8, 0)
local BODY_HALF_HEIGHT = 2.4
local BODY_RADIUS = 2.1
local CONTROL = { root = true, stagger = true, jam = true } -- effects with an immunity window
local CONTROL_IMMUNITY = 4
local HARMFUL = { burn = true, corrode = true, slow = true, root = true, jam = true, stagger = true, blind = true, mark = true }

function Engine.new(hooks, seed: number?)
	return setmetatable({
		hooks = hooks,
		rng = Random.new(seed or 1),
		time = 0,
		fighters = {},
		projectiles = {},
		areas = {}, -- zones, auras and traps
		pending = {}, -- delayed novas, strikes and beams
		nextId = 0,
	}, Engine)
end

function Engine:addFighter(id, stats, weapon, loadout, pos)
	local fighter = {
		id = id,
		stats = stats,
		weapon = weapon,
		loadout = loadout,
		hp = stats.health,
		energy = stats.energy,
		pos = pos,
		status = {}, -- [name] = { amount, untilTime }
		immune = {}, -- [name] = time
		readyAt = { [0] = 0, 0, 0, 0 },
		history = {},
		wear = {},
		damageDealt = 0,
		hits = 0,
		casts = 0,
		lastCounted = -10,
		lastActive = 0,
		activePos = pos,
	}
	for _, slot in Config.DamageSlots do
		fighter.wear[slot] = 0
	end
	table.insert(self.fighters, fighter)
	return fighter
end

function Engine:foeOf(fighter)
	for _, other in self.fighters do
		if other ~= fighter then
			return other
		end
	end
	return nil
end

---------------------------------------------------------------- statuses

function Engine:has(fighter, name: string): boolean
	local s = fighter.status[name]
	return s ~= nil and s.untilTime > self.time
end

function Engine:amount(fighter, name: string, default: number): number
	return if self:has(fighter, name) then fighter.status[name].amount else default
end

function Engine:speedOf(fighter): number
	if self:has(fighter, "root") then
		return 0
	end
	local speed = fighter.stats.speed * self:amount(fighter, "haste", 1) * self:amount(fighter, "slow", 1)
	if self:has(fighter, "stagger") then
		speed *= 0.4
	end
	return speed
end

function Engine:apply(target, name: string, amount: number, seconds: number?, from)
	local duration = seconds or 0
	if name == "knock" or name == "pull" or name == "lift" then
		local away = Vector3.new(target.pos.X - from.X, 0, target.pos.Z - from.Z)
		away = if away.Magnitude > 0.1 then away.Unit else Vector3.new(0, 0, 1)
		local v = if name == "knock"
			then away * amount + Vector3.new(0, amount * 0.35, 0)
			elseif name == "pull" then away * -amount + Vector3.new(0, amount * 0.15, 0)
			else Vector3.new(0, amount, 0)
		self.hooks.move(target, "impulse", v)
		return
	elseif name == "drain" then
		target.energy = math.max(0, target.energy - amount)
		return
	elseif name == "charge" then
		target.energy = math.min(target.stats.energy, target.energy + amount)
		return
	elseif name == "cleanse" then
		for status in HARMFUL do
			target.status[status] = nil
		end
		return
	end
	if HARMFUL[name] then
		duration *= 1 - target.stats.resist
		if CONTROL[name] then
			if (target.immune[name] or 0) > self.time then
				return
			end
			target.immune[name] = self.time + duration + CONTROL_IMMUNITY
		end
	end
	if name == "shield" or name == "regen" then
		amount *= Engine.SustainScale
	end
	target.status[name] = { amount = amount, untilTime = self.time + duration }
	self.hooks.emit({ t = "status", who = target.id, name = name, seconds = duration })
end

function Engine:applyAll(target, effects, from)
	for _, effect in effects or {} do
		self:apply(target, effect[1], effect[2], effect[3], from)
	end
end

---------------------------------------------------------------- damage

-- Chooses which robot component a blow landed on, for wear.
function Engine:regionHit(target, hitPos): string
	if hitPos then
		local rel = hitPos - target.pos
		if rel.Y > 1.7 then
			return "Head"
		elseif rel.Y < -1.5 then
			return "Legs"
		end
	end
	local roll = self.rng:NextNumber()
	return if roll < 0.3 then "Chassis" elseif roll < 0.6 then "Armor" elseif roll < 0.75 then "Arms" elseif roll < 0.88 then "Weapon" else "Legs"
end

-- opts: compound (bool), direct (bool: counts as a hit), reflected (bool), hitPos, leech
function Engine:damage(attacker, target, base: number, opts)
	if self.over or target.hp <= 0 then
		return 0
	end
	local s = attacker.stats
	local scale = if opts.compound then Engine.CompoundScale else Engine.WeaponScale
	local amount = base * scale * s.attack * (1 + self:amount(attacker, "amp", 0))
	if opts.reflected then
		amount = base -- already a final number from the original attack
	end
	if opts.compound then
		amount *= s.special * (1 - target.stats.resist)
	end
	local armor = math.max(0, target.stats.armor - self:amount(target, "corrode", 0))
	amount *= 1 / (1 + armor / 130)
	amount *= 1 + self:amount(target, "mark", 0)
	amount *= 1 - self:amount(target, "guard", 0)

	if not opts.reflected and self:has(target, "reflect") then
		self:damage(target, attacker, amount * target.status.reflect.amount, { reflected = true })
	end

	local dealt = amount
	if self:has(target, "shield") then
		local shield = target.status.shield
		local soaked = math.min(shield.amount, amount)
		shield.amount -= soaked
		amount -= soaked
		if shield.amount <= 0 then
			target.status.shield = nil
			self.hooks.emit({ t = "status", who = target.id, name = "shield", seconds = 0 })
		end
	end

	amount = math.min(amount, target.hp)
	target.hp -= amount
	attacker.damageDealt += dealt
	local region = self:regionHit(target, opts.hitPos)
	target.wear[region] += amount / target.stats.health * Config.Repair.WearPerHealth * 1.6

	if opts.leech then
		attacker.hp = math.min(attacker.stats.health, attacker.hp + dealt * opts.leech)
	end
	if opts.direct then
		self:countHit(attacker, target)
	end
	self.hooks.emit({ t = "hit", who = target.id, by = attacker.id, amount = math.floor(dealt + 0.5), pos = opts.hitPos or target.pos, region = region, dot = not opts.direct })
	return dealt
end

-- Element progress only counts spaced-out hits on a robot that is really fighting.
function Engine:countHit(attacker, target)
	if self.time - attacker.lastCounted < Config.Hits.MinInterval then
		return
	end
	if self.time - target.lastActive > Config.Hits.IdleSeconds then
		return
	end
	attacker.lastCounted = self.time
	attacker.hits = math.min(attacker.hits + 1, Config.Hits.MaxPerMatch)
end

---------------------------------------------------------------- geometry

-- Closest distance between a movement segment and a robot's upright body.
local function bodyDistance(a: Vector3, b: Vector3, body: Vector3): (number, Vector3)
	local ab = b - a
	local best, bestPoint = math.huge, a
	for step = -1, 1 do
		local p = body + Vector3.new(0, step * BODY_HALF_HEIGHT * 0.6, 0)
		local lengthSquared = ab:Dot(ab)
		local t = if lengthSquared > 0 then math.clamp((p - a):Dot(ab) / lengthSquared, 0, 1) else 0
		local point = a + ab * t
		local distance = (p - point).Magnitude
		if distance < best then
			best, bestPoint = distance, point
		end
	end
	return best, bestPoint
end

local function flatDistance(a: Vector3, b: Vector3): number
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

local function inArea(center: Vector3, radius: number, target): boolean
	return flatDistance(center, target.pos) <= radius + 1 and math.abs(target.pos.Y - center.Y) < 14
end

local function yaw(v: Vector3, degrees: number): Vector3
	local r = math.rad(degrees)
	local c, s = math.cos(r), math.sin(r)
	return Vector3.new(v.X * c - v.Z * s, v.Y, v.X * s + v.Z * c)
end

---------------------------------------------------------------- casting

function Engine:id(): number
	self.nextId += 1
	return self.nextId
end

function Engine:abilityIn(fighter, slot: number)
	if slot == 0 then
		return fighter.weapon
	end
	return Compounds.byId[fighter.loadout[slot]]
end

function Engine:cast(fighter, slot: number, aim: Vector3): (boolean, string?)
	local ability = self:abilityIn(fighter, slot)
	if self.over or fighter.hp <= 0 or not ability then
		return false, "unavailable"
	end
	if self.time < fighter.readyAt[slot] then
		return false, "cooldown"
	end
	if self:has(fighter, "stagger") then
		return false, "staggered"
	end
	local isCompound = slot ~= 0
	if isCompound then
		if self:has(fighter, "jam") then
			return false, "jammed"
		elseif fighter.energy < ability.energy then
			return false, "energy"
		end
		fighter.energy -= ability.energy
		fighter.casts += 1
		fighter.readyAt[slot] = self.time + ability.cooldown / math.sqrt(fighter.stats.special)
	else
		fighter.readyAt[slot] = self.time + ability.cooldown / fighter.stats.weapon
	end
	fighter.lastActive = self.time
	if ability.kind ~= "self" and ability.kind ~= "blink" then
		fighter.status.cloak = nil -- attacking breaks cloak
	end

	local origin = fighter.pos + MUZZLE
	local to = aim - origin
	local dir = if to.Magnitude > 0.5 then to.Unit else Vector3.new(0, 0, -1)
	local ctx = {
		by = fighter, ability = ability, compound = isCompound, origin = origin, dir = dir, aim = aim,
		key = if isCompound then ability.id else "weapon",
	}
	self:applyAll(fighter, ability.selfEffects, fighter.pos)
	self.hooks.emit({ t = "cast", who = fighter.id, key = ctx.key, slot = slot, kind = ability.kind, dir = dir })
	Engine.kinds[ability.kind](self, ctx)
	return true
end

function Engine:strikeTarget(ctx, target, damage: number, hitPos)
	local a = ctx.ability
	self:damage(ctx.by, target, damage, { compound = ctx.compound, direct = true, hitPos = hitPos, leech = a.leech })
	self:applyAll(target, a.effects, ctx.center or ctx.by.pos)
end

-- Ground point for area abilities, limited by range and kept at arena floor height.
function Engine:groundPoint(ctx): Vector3
	local flat = Vector3.new(ctx.aim.X - ctx.by.pos.X, 0, ctx.aim.Z - ctx.by.pos.Z)
	if flat.Magnitude > ctx.ability.range then
		flat = flat.Unit * ctx.ability.range
	end
	local p = ctx.by.pos + flat
	return Vector3.new(p.X, self.floorY or ctx.by.pos.Y, p.Z)
end

function Engine:delay(seconds: number, run)
	table.insert(self.pending, { at = self.time + seconds, run = run })
end

Engine.kinds = {}

function Engine.kinds.self() end

function Engine.kinds.cone(self, ctx)
	local a, foe = ctx.ability, self:foeOf(ctx.by)
	self.hooks.emit({ t = "cone", key = ctx.key, who = ctx.by.id, pos = ctx.origin, dir = ctx.dir, range = a.range, angle = a.angle })
	if not foe then
		return
	end
	local to = foe.pos - ctx.by.pos
	local flatTo, flatDir = Vector3.new(to.X, 0, to.Z), Vector3.new(ctx.dir.X, 0, ctx.dir.Z)
	if to.Magnitude > a.range + 1 then
		return
	end
	local touching = flatTo.Magnitude < 5
	if not touching and flatDir.Magnitude > 0.05 and flatTo.Unit:Dot(flatDir.Unit) < math.cos(math.rad(a.angle / 2)) then
		return
	end
	if not touching and self.hooks.raycast(ctx.origin, foe.pos + MUZZLE) then
		return
	end
	self:strikeTarget(ctx, foe, a.damage, nil)
end

function Engine.kinds.projectile(self, ctx)
	local a = ctx.ability
	local count = a.count or 1
	for i = 1, count do
		local offset = if count > 1 then ((i - 1) / (count - 1) - 0.5) * a.spread else 0
		local velocity = yaw(ctx.dir, offset) * a.speed
		local shot = {
			id = self:id(), ctx = ctx, pos = ctx.origin, vel = velocity, left = a.range,
			homing = a.homing, radius = a.radius,
		}
		table.insert(self.projectiles, shot)
		self.hooks.emit({ t = "shot", id = shot.id, key = ctx.key, who = ctx.by.id, pos = shot.pos, vel = velocity, radius = a.radius, life = a.range / a.speed, homing = a.homing })
	end
end

function Engine.kinds.beam(self, ctx)
	local a = ctx.ability
	local function fire()
		local by = ctx.by
		if by.hp <= 0 then
			return
		end
		local from = by.pos + MUZZLE
		local to = from + ctx.dir * a.range
		local wall = self.hooks.raycast(from, to)
		to = wall or to
		self.hooks.emit({ t = "beam", key = ctx.key, who = by.id, pos = from, to = to, width = a.width })
		local foe = self:foeOf(by)
		if foe then
			local distance, point = bodyDistance(from, to, foe.pos)
			if distance <= a.width + BODY_RADIUS then
				self:strikeTarget(ctx, foe, a.damage, point)
			end
		end
	end
	if a.delay then
		self.hooks.emit({ t = "charge", key = ctx.key, who = ctx.by.id, seconds = a.delay, dir = ctx.dir, range = a.range })
		self:delay(a.delay, fire)
	else
		fire()
	end
end

function Engine.kinds.nova(self, ctx)
	local a = ctx.ability
	for pulse = 1, a.count or 1 do
		self:delay((pulse - 1) * (a.interval or 0), function()
			local by, foe = ctx.by, self:foeOf(ctx.by)
			self.hooks.emit({ t = "nova", key = ctx.key, pos = by.pos, radius = a.radius })
			if foe and inArea(by.pos, a.radius, foe) then
				self:strikeTarget(ctx, foe, a.damage, nil)
			end
		end)
	end
end

function Engine.kinds.strike(self, ctx)
	local a = ctx.ability
	local center = self:groundPoint(ctx)
	for bolt = 1, a.count or 1 do
		local at = center
		if bolt > 1 then
			at += Vector3.new(self.rng:NextNumber(-7, 7), 0, self.rng:NextNumber(-7, 7))
		end
		local wait = (bolt - 1) * (a.interval or 0)
		self.hooks.emit({ t = "warn", key = ctx.key, pos = at, radius = a.radius, seconds = a.delay + wait })
		self:delay(a.delay + wait, function()
			self.hooks.emit({ t = "strike", key = ctx.key, pos = at, radius = a.radius })
			local foe = self:foeOf(ctx.by)
			if foe and inArea(at, a.radius, foe) then
				self:strikeTarget({ by = ctx.by, ability = a, compound = true, center = at }, foe, a.damage, nil)
			end
		end)
	end
end

local function addArea(self, ctx, shape: string, pos: Vector3, extra)
	local a = ctx.ability
	local area = {
		id = self:id(), ctx = ctx, shape = shape, pos = pos, radius = a.radius,
		untilTime = self.time + a.life, nextTick = self.time + (a.tick or 0),
	}
	for k, v in extra or {} do
		area[k] = v
	end
	table.insert(self.areas, area)
	self.hooks.emit({ t = shape, id = area.id, key = ctx.key, who = ctx.by.id, pos = pos, radius = a.radius, life = a.life })
end

function Engine.kinds.zone(self, ctx)
	addArea(self, ctx, "zone", self:groundPoint(ctx))
end

function Engine.kinds.aura(self, ctx)
	addArea(self, ctx, "aura", ctx.by.pos)
end

function Engine.kinds.trap(self, ctx)
	addArea(self, ctx, "trap", self:groundPoint(ctx), { armedAt = self.time + 0.8 })
end

function Engine.kinds.dash(self, ctx)
	local a = ctx.ability
	local flat = Vector3.new(ctx.dir.X, 0, ctx.dir.Z)
	flat = if flat.Magnitude > 0.05 then flat.Unit else Vector3.new(0, 0, -1)
	self.hooks.move(ctx.by, "impulse", flat * a.speed + Vector3.new(0, a.lift, 0))
	self.hooks.emit({ t = "dash", key = ctx.key, who = ctx.by.id })
	if a.damage > 0 then
		ctx.by.ram = { ctx = ctx, untilTime = self.time + 0.55 }
	end
end

function Engine.kinds.blink(self, ctx)
	local a, by = ctx.ability, ctx.by
	local start = by.pos
	local flat = Vector3.new(ctx.dir.X, 0, ctx.dir.Z)
	flat = if flat.Magnitude > 0.05 then flat.Unit else Vector3.new(0, 0, -1)
	local goal = start + flat * a.range
	local wall = self.hooks.raycast(start, goal)
	if wall then
		goal = wall - flat * 3.5
	end
	if a.damage > 0 then
		local foe = self:foeOf(by)
		self.hooks.emit({ t = "nova", key = ctx.key, pos = start, radius = a.radius })
		if foe and inArea(start, a.radius, foe) then
			self:strikeTarget(ctx, foe, a.damage, nil)
		end
	end
	self.hooks.emit({ t = "blink", key = ctx.key, who = by.id, pos = start, to = goal })
	by.pos = goal
	self.hooks.move(by, "teleport", goal)
end

function Engine.kinds.swap(self, ctx)
	local a, by, foe = ctx.ability, ctx.by, self:foeOf(ctx.by)
	if not foe or (foe.pos - by.pos).Magnitude > a.range then
		-- Out of range: refund most of the cost instead of wasting the turn.
		by.energy = math.min(by.stats.energy, by.energy + a.energy * 0.75)
		return
	end
	local mine, theirs = by.pos, foe.pos
	by.pos, foe.pos = theirs, mine
	self.hooks.move(by, "teleport", theirs)
	self.hooks.move(foe, "teleport", mine)
	self.hooks.emit({ t = "blink", key = ctx.key, who = by.id, pos = mine, to = theirs })
	self:strikeTarget(ctx, foe, a.damage, nil)
end

function Engine.kinds.rewind(self, ctx)
	local a, by = ctx.ability, ctx.by
	local past = by.history[1]
	if not past then
		return
	end
	local start = by.pos
	by.hp = math.clamp(math.max(by.hp, past.hp), by.hp, math.min(by.stats.health, by.hp + a.maxHeal * Engine.SustainScale))
	by.pos = past.pos
	self.hooks.move(by, "teleport", past.pos)
	self.hooks.emit({ t = "blink", key = ctx.key, who = by.id, pos = start, to = past.pos })
end

---------------------------------------------------------------- simulation step

function Engine:stepProjectiles(dt: number)
	for i = #self.projectiles, 1, -1 do
		local shot = self.projectiles[i]
		local a, foe = shot.ctx.ability, self:foeOf(shot.ctx.by)
		if shot.homing and foe and not self:has(foe, "cloak") then
			local want = (foe.pos + MUZZLE - shot.pos)
			if want.Magnitude > 0.1 then
				local speed = shot.vel.Magnitude
				shot.vel = shot.vel:Lerp(want.Unit * speed, math.clamp(shot.homing * dt, 0, 1)).Unit * speed
			end
		end
		local from = shot.pos
		local to = from + shot.vel * dt
		local done, impact = false, to

		local wall = self.hooks.raycast(from, to)
		if wall then
			to, impact, done = wall, wall, true
		end
		local struck = false
		if foe and foe.hp > 0 then
			local distance, point = bodyDistance(from, to, foe.pos)
			if distance <= shot.radius + BODY_RADIUS then
				struck, done, impact = true, true, point
			end
		end
		if not struck then
			for _, area in self.areas do
				if area.ctx.ability.blocks and area.ctx.by ~= shot.ctx.by and (to - area.pos).Magnitude < area.radius then
					done, impact = true, to
				end
			end
		end
		shot.pos = to
		shot.left -= shot.vel.Magnitude * dt
		if shot.left <= 0 then
			done = true
		end
		if struck then
			self:strikeTarget({ by = shot.ctx.by, ability = a, compound = shot.ctx.compound, center = from }, foe, a.damage, impact)
		elseif done and a.splash and foe and (foe.pos - impact).Magnitude <= a.splash + 1 then
			self:strikeTarget({ by = shot.ctx.by, ability = a, compound = shot.ctx.compound, center = impact }, foe, a.damage * 0.6, nil)
		end
		if done then
			table.remove(self.projectiles, i)
			self.hooks.emit({ t = "shotEnd", id = shot.id, pos = impact, splash = a.splash })
		end
	end
end

function Engine:stepAreas()
	for i = #self.areas, 1, -1 do
		local area = self.areas[i]
		local ctx = area.ctx
		local a, foe = ctx.ability, self:foeOf(ctx.by)
		local remove = self.time >= area.untilTime
		if area.shape == "aura" then
			area.pos = ctx.by.pos
		end
		if area.shape == "trap" then
			if not remove and foe and self.time >= area.armedAt and flatDistance(area.pos, foe.pos) <= 5.5 and math.abs(foe.pos.Y - area.pos.Y) < 9 then
				remove = true
				self.hooks.emit({ t = "strike", key = ctx.key, pos = area.pos, radius = area.radius })
				self:strikeTarget({ by = ctx.by, ability = a, compound = true, center = area.pos }, foe, a.damage, nil)
			end
		elseif self.time >= area.nextTick then
			area.nextTick += a.tick
			if foe and inArea(area.pos, area.radius, foe) then
				self:strikeTarget({ by = ctx.by, ability = a, compound = true, center = area.pos }, foe, a.damage, nil)
			end
		end
		if remove then
			table.remove(self.areas, i)
			self.hooks.emit({ t = "areaEnd", id = area.id })
		end
	end
end

function Engine:stepFighter(f, dt: number)
	local s = f.stats
	f.energy = math.min(s.energy, f.energy + s.regen * dt)
	if self:has(f, "regen") then
		f.hp = math.min(s.health, f.hp + f.status.regen.amount * dt)
	end
	if self:has(f, "burn") then
		f.burnTimer = (f.burnTimer or 0) + dt
		if f.burnTimer >= 0.5 then
			f.burnTimer -= 0.5
			local foe = self:foeOf(f)
			if foe then
				self:damage(foe, f, f.status.burn.amount * 0.5, { compound = true })
			end
		end
	end
	if (f.pos - f.activePos).Magnitude > 6 then
		f.activePos = f.pos
		f.lastActive = self.time
	end
	table.insert(f.history, { time = self.time, hp = f.hp, pos = f.pos })
	while #f.history > 1 and f.history[1].time < self.time - 3 do
		table.remove(f.history, 1)
	end
	if f.ram then
		local foe = self:foeOf(f)
		if self.time > f.ram.untilTime then
			f.ram = nil
		elseif foe and (foe.pos - f.pos).Magnitude < 7.5 then
			local ctx = f.ram.ctx
			f.ram = nil
			self:strikeTarget(ctx, foe, ctx.ability.damage, nil)
		end
	end
end

function Engine:step(dt: number)
	if self.over then
		return
	end
	self.time += dt
	for _, f in self.fighters do
		self:stepFighter(f, dt)
	end
	for i = #self.pending, 1, -1 do
		local job = self.pending[i]
		if job.at <= self.time then
			table.remove(self.pending, i)
			job.run()
		end
	end
	self:stepProjectiles(dt)
	self:stepAreas()
end

-- "win" is from the first fighter's point of view. Returns nil while undecided.
function Engine:result(timeUp: boolean): string?
	local a, b = self.fighters[1], self.fighters[2]
	if a.hp <= 0 and b.hp <= 0 then
		return "draw"
	elseif b.hp <= 0 then
		return "win"
	elseif a.hp <= 0 then
		return "loss"
	elseif timeUp then
		local fa, fb = a.hp / a.stats.health, b.hp / b.stats.health
		if math.abs(fa - fb) < 0.02 then
			return "draw"
		end
		return if fa > fb then "win" else "loss"
	end
	return nil
end

return Engine
