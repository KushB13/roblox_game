--[[
	Matchmaking and match lifecycle. Connects CombatEngine to real robots:
	reads positions, checks movement for cheating, applies impulses and speeds,
	and sends visual events and HUD state to the two fighters.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Parts = require(Shared.Parts)
local Stats = require(Shared.Stats)
local Arenas = require(Shared.Arenas)
local Net = require(Shared.Net)
local RobotBuilder = require(Shared.RobotBuilder)
local Blast = require(Shared.Blast)
local Logic = script.Parent.Parent.Logic
local CombatEngine = require(Logic.CombatEngine)
local BotBrain = require(Logic.BotBrain)
local ProfileLogic = require(Logic.ProfileLogic)
local DataService = require(script.Parent.DataService)
local MapBuilder = require(script.Parent.MapBuilder)
local RobotService = require(script.Parent.RobotService)

local MatchService = { onProfileChanged = nil }

local queue = {} -- [player] = { since, power, level }
local matchOf = {} -- [player] = match
local matches = {}
local usedSlots = {}
local nextBotId = -1
local rng = Random.new()

local function push(player: Player?, kind: string, data)
	if player and player.Parent then
		Net.get("Push"):FireClient(player, kind, data)
	end
end

local function pushAll(match, kind: string, data)
	for _, side in match.sides do
		push(side.player, kind, data)
	end
end

function MatchService.isBusy(player: Player): boolean
	return matchOf[player] ~= nil
end

function MatchService.isQueued(player: Player): boolean
	return queue[player] ~= nil
end

---------------------------------------------------------------- sides

local function buildSide(player: Player?, build, level: number)
	return {
		player = player,
		build = build,
		level = level,
		stats = Stats.compute(build.equipped, build.parts, build.upgrades),
	}
end

local function playerSide(player: Player)
	local profile = DataService.get(player)
	return profile and buildSide(player, profile, ProfileLogic.level(profile))
end

---------------------------------------------------------------- match

local function takeSlot(): number
	local slot = 1
	while usedSlots[slot] do
		slot += 1
	end
	usedSlots[slot] = true
	return slot
end

local function pickArena(level: number)
	local open = {}
	for _, arena in Arenas do
		if arena.level <= level then
			table.insert(open, arena)
		end
	end
	return open[rng:NextInteger(1, #open)]
end

local function humanoidOf(side): Humanoid?
	return side.model and side.model:FindFirstChildOfClass("Humanoid")
end

local function rootOf(side): BasePart?
	return side.model and side.model.Parent and side.model:FindFirstChild("HumanoidRootPart")
end

local function place(side, at: CFrame)
	local root = rootOf(side)
	if root then
		side.model:PivotTo(at)
		root.AssemblyLinearVelocity = Vector3.zero
	end
	side.lastPos = at.Position
	side.budget = 30
	-- The owning client keeps sending old positions for a moment after a teleport.
	side.graceUntil = os.clock() + 0.6
	push(side.player, "teleport", at)
end

local finish

local function startMatch(sideA, sideB)
	local level = if sideB.player then math.min(sideA.level, sideB.level) else sideA.level
	local definition = pickArena(level)
	local slot = takeSlot()
	local match = {
		slot = slot,
		sides = { sideA, sideB },
		phase = "countdown",
		startsAt = os.clock() + Config.Match.Countdown,
		events = {},
		nextHud = 0,
		definition = definition,
	}
	match.arena = MapBuilder.arena(definition, slot)

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { match.arena.folder }

	match.engine = CombatEngine.new({
		raycast = function(from: Vector3, to: Vector3): Vector3?
			local hit = workspace:Raycast(from, to - from, params)
			return hit and hit.Position
		end,
		emit = function(event)
			table.insert(match.events, event)
			Blast.fromEvent(event)
		end,
		move = function(fighter, kind: string, vector: Vector3)
			local side = fighter.side
			local root = rootOf(side)
			if not root then
				return
			end
			if kind == "teleport" then
				local look = root.CFrame.LookVector
				place(side, CFrame.lookAt(vector, vector + Vector3.new(look.X, 0, look.Z)))
			else
				side.budget += vector.Magnitude * 1.1
				side.flightUntil = os.clock() + 2.5
				if side.player then
					push(side.player, "impulse", vector)
				else
					root.AssemblyLinearVelocity += vector
				end
			end
		end,
	}, rng:NextInteger(1, 1e6))
	match.engine.floorY = match.arena.floorY

	table.insert(matches, match)
	for index, side in match.sides do
		local at = match.arena.spawns[index]
		if side.player then
			side.id = side.player.UserId
			queue[side.player] = nil
			matchOf[side.player] = match
			side.model = RobotService.spawn(side.player, side.build, at)
			side.name = side.player.DisplayName
		else
			side.id = nextBotId
			nextBotId -= 1
			side.name = BotBrain.names[rng:NextInteger(1, #BotBrain.names)]
			side.model = RobotService.spawnBot(side.build, side.id, side.name, at)
			side.brain = BotBrain.new(math.clamp(0.15 + side.level * 0.05, 0, 0.9), rng:NextInteger(1, 1e6))
		end
		side.model:SetAttribute("InMatch", true)
		side.fighter = match.engine:addFighter(side.id, side.stats, Parts.byId[side.build.equipped.Weapon].weapon, table.clone(side.build.loadout), at.Position)
		side.fighter.side = side
		side.shownWear = {}
		side.startWear = {}
		for _, partSlot in Config.DamageSlots do
			local owned = side.build.parts[side.build.equipped[partSlot]]
			side.startWear[partSlot] = owned and owned.condition or 100
		end
		place(side, at)
		local humanoid = humanoidOf(side)
		if humanoid then
			humanoid.WalkSpeed = 0
			humanoid.JumpPower = 0
		end
	end
	for index, side in match.sides do
		local foe = match.sides[3 - index]
		push(side.player, "matchStart", {
			arena = definition.name,
			arenaId = definition.id,
			countdown = Config.Match.Countdown,
			duration = Config.Match.Duration,
			myId = side.id,
			foeId = foe.id,
			foeName = foe.name,
			foeLevel = foe.level,
			foePower = Stats.power(foe.stats),
			practice = foe.player == nil or side.player == nil,
			loadout = side.fighter.loadout,
			floorY = match.arena.floorY,
		})
	end
	return match
end

-- Stops speed and teleport hacks: distance moved is paid for from a budget that refills at the
-- robot's allowed speed, with extra credit for knockback and dashes.
local function checkMovement(match, side, dt: number)
	local root = rootOf(side)
	if not root then
		return
	end
	local fighter = side.fighter
	local pos = root.Position
	if side.player and os.clock() < side.graceUntil then
		-- Trust the server-side teleport until the client has caught up.
		if (pos - side.lastPos).Magnitude > 25 then
			fighter.pos = side.lastPos
			return
		end
	end
	local moved = Vector3.new(pos.X - side.lastPos.X, 0, pos.Z - side.lastPos.Z).Magnitude
	local allowed = math.max(match.engine:speedOf(fighter), 9) * 1.3
	side.budget = math.min(side.budget - moved + allowed * dt, math.max(side.budget - moved, 26))
	local tooHigh = pos.Y > match.arena.floorY + 40 and os.clock() > (side.flightUntil or 0)
	if side.player and (side.budget < 0 or tooHigh) then
		place(side, CFrame.new(side.lastPos.X, math.min(side.lastPos.Y, match.arena.floorY + 12), side.lastPos.Z))
		return
	end
	if pos.Y < match.arena.floorY - 12 then
		place(side, match.arena.spawns[table.find(match.sides, side) or 1])
		return
	end
	fighter.velocity = (pos - side.lastPos) / math.max(dt, 1 / 240)
	fighter.pos = pos
	side.lastPos = pos
end

local function driveBot(match, side, foe)
	local humanoid, root = humanoidOf(side), rootOf(side)
	if not humanoid or not root then
		return
	end
	local direction = side.brain:think(match.engine, side.fighter, foe.fighter)
	humanoid:Move(direction)
	if direction.Magnitude > 0.1 and rng:NextNumber() < 0.1 then
		-- Hop over, or slide around, whatever is directly ahead.
		if match.engine.hooks.raycast(root.Position - Vector3.new(0, 2, 0), root.Position - Vector3.new(0, 2, 0) + direction * 6) then
			humanoid.Jump = true
			side.brain.strafe *= if rng:NextNumber() < 0.5 then -1 else 1
		end
	end
end

local function applyBody(match, side)
	local humanoid = humanoidOf(side)
	if not humanoid then
		return
	end
	local speed = match.engine:speedOf(side.fighter)
	if humanoid.WalkSpeed ~= speed then
		humanoid.WalkSpeed = speed
	end
	local jump = if speed > 0 then 46 else 0
	if humanoid.JumpPower ~= jump then
		humanoid.JumpPower = jump
	end
	local cloaked = match.engine:has(side.fighter, "cloak")
	if side.model:GetAttribute("Cloaked") ~= cloaked then
		side.model:SetAttribute("Cloaked", cloaked)
	end
	-- Battle damage shows up live, in steps of 12% so parts are not repainted every hit.
	for slot, lost in side.fighter.wear do
		local step = lost // 12
		if step > (side.shownWear[slot] or 0) then
			side.shownWear[slot] = step
			RobotBuilder.applyCondition(side.model, slot, side.startWear[slot] - lost)
		end
	end
end

local function hudFor(match, side, foe)
	local engine, me, them = match.engine, side.fighter, foe.fighter
	local cooldowns, statuses, foeStatuses = {}, {}, {}
	for slot = 0, Config.LoadoutSize do
		cooldowns[slot + 1] = math.max(0, me.readyAt[slot] - engine.time)
	end
	for name, status in me.status do
		if status.untilTime > engine.time then
			statuses[name] = status.untilTime - engine.time
		end
	end
	for name, status in them.status do
		if status.untilTime > engine.time then
			foeStatuses[name] = status.untilTime - engine.time
		end
	end
	return {
		hp = me.hp, maxHp = me.stats.health, energy = me.energy, maxEnergy = me.stats.energy,
		foeHp = them.hp, foeMaxHp = them.stats.health,
		timeLeft = math.max(0, Config.Match.Duration - engine.time),
		cooldowns = cooldowns, statuses = statuses, foeStatuses = foeStatuses, hits = me.hits,
	}
end

local FLIP = { win = "loss", loss = "win", draw = "draw" }

function finish(match, resultForA: string, reason: string?)
	if match.phase == "done" then
		return
	end
	match.phase = "done"
	match.engine.over = true
	for index, side in match.sides do
		local foe = match.sides[3 - index]
		local outcome = if index == 1 then resultForA else FLIP[resultForA]
		local humanoid = humanoidOf(side)
		if humanoid then
			humanoid.WalkSpeed = 0
			humanoid.JumpPower = 0
		end
		if side.fighter.hp <= 0 and side.model then
			side.model:SetAttribute("Wrecked", true) -- each screen drops it to pieces
		end
		local profile = side.player and DataService.get(side.player)
		if profile then
			local summary = ProfileLogic.applyMatch(profile, {
				outcome = outcome,
				bot = foe.player == nil,
				foeId = tostring(foe.id),
				hits = side.fighter.hits,
				damage = side.fighter.damageDealt,
				casts = side.fighter.casts,
				seconds = match.engine.time,
				wear = side.fighter.wear,
				roll = rng:NextNumber(),
				pick = rng:NextNumber(),
			}, os.time())
			summary.reason = reason
			summary.foeName = foe.name
			summary.seconds = Config.Match.ResultsTime
			push(side.player, "matchEnd", summary)
			MatchService.onProfileChanged(side.player)
		end
	end
	task.delay(Config.Match.ResultsTime, function()
		for _, side in match.sides do
			if side.player then
				if matchOf[side.player] == match then
					matchOf[side.player] = nil
				end
				local profile = side.player.Parent and DataService.get(side.player)
				if profile then
					push(side.player, "returnToHub", {})
					task.spawn(RobotService.returnToHub, side.player, profile)
				end
			elseif side.model then
				side.model:Destroy()
			end
		end
		match.arena.folder:Destroy()
		usedSlots[match.slot] = nil
	end)
end

local function stepMatch(match, dt: number)
	local a, b = match.sides[1], match.sides[2]
	if match.phase == "countdown" then
		if os.clock() < match.startsAt then
			return
		end
		match.phase = "fight"
		pushAll(match, "fight", {})
	end

	-- A robot that has vanished (for example, a destroyed character) forfeits.
	for index, side in match.sides do
		if not rootOf(side) then
			finish(match, if index == 1 then "loss" else "win", `{side.name}'s robot shut down`)
			return
		end
	end

	checkMovement(match, a, dt)
	checkMovement(match, b, dt)
	if a.brain then
		driveBot(match, a, b)
	end
	if b.brain then
		driveBot(match, b, a)
	end
	match.engine:step(dt)
	applyBody(match, a)
	applyBody(match, b)

	if #match.events > 0 then
		pushAll(match, "fx", match.events)
		match.events = {}
	end
	if match.engine.time >= match.nextHud then
		match.nextHud = match.engine.time + 0.1
		push(a.player, "hud", hudFor(match, a, b))
		push(b.player, "hud", hudFor(match, b, a))
	end
	local result = match.engine:result(match.engine.time >= Config.Match.Duration)
	if result then
		push(a.player, "hud", hudFor(match, a, b))
		push(b.player, "hud", hudFor(match, b, a))
		finish(match, result, if match.engine.time >= Config.Match.Duration then "Time ran out" else nil)
	end
end

---------------------------------------------------------------- public API

function MatchService.cast(player: Player, slot, aim)
	local match = matchOf[player]
	if not match or match.phase ~= "fight" then
		return
	end
	if type(slot) ~= "number" or slot % 1 ~= 0 or slot < 0 or slot > Config.LoadoutSize then
		return
	end
	if typeof(aim) ~= "Vector3" or aim ~= aim or aim.Magnitude > 1e5 then
		return
	end
	for _, side in match.sides do
		if side.player == player then
			match.engine:cast(side.fighter, slot, aim)
		end
	end
end

function MatchService.joinQueue(player: Player): (boolean, string)
	if matchOf[player] then
		return false, "You are already in a battle."
	elseif queue[player] then
		return false, "Already searching."
	end
	local side = playerSide(player)
	if not side then
		return false, "Your robot is still loading."
	end
	queue[player] = { since = os.clock(), power = Stats.power(side.stats), level = side.level }
	return true, "Searching for an opponent..."
end

function MatchService.leaveQueue(player: Player): (boolean, string)
	if not queue[player] then
		return false, "You are not searching."
	end
	queue[player] = nil
	return true, "Search cancelled"
end

function MatchService.practice(player: Player): (boolean, string)
	if matchOf[player] then
		return false, "You are already in a battle."
	end
	local side = playerSide(player)
	if not side or RobotService.isLoading(player) or not RobotService.kitReady() then
		return false, "Your robot is still loading."
	end
	queue[player] = nil
	local build = BotBrain.build(side.level, rng:NextInteger(1, 1e6))
	startMatch(side, buildSide(nil, build, side.level))
	return true, ""
end

function MatchService.forfeit(player: Player): (boolean, string)
	local match = matchOf[player]
	if not match or match.phase == "done" then
		return false, "You are not in a battle."
	end
	finish(match, if match.sides[1].player == player then "loss" else "win", `{player.DisplayName} forfeited`)
	return true, ""
end

-- Must run before the player's data is released, so the loss is saved.
function MatchService.playerLeaving(player: Player)
	queue[player] = nil
	local match = matchOf[player]
	if match then
		finish(match, if match.sides[1].player == player then "loss" else "win", `{player.DisplayName} disconnected`)
		matchOf[player] = nil
	end
end

local function runMatchmaking()
	local waiting = {}
	for player, entry in queue do
		if RobotService.isLoading(player) or not RobotService.kitReady() then
			continue
		elseif player.Parent then
			table.insert(waiting, { player = player, entry = entry })
		else
			queue[player] = nil
		end
	end
	table.sort(waiting, function(x, y)
		return x.entry.since < y.entry.since
	end)
	local taken = {}
	for i, first in waiting do
		if taken[first.player] then
			continue
		end
		local best, bestGap
		for j = i + 1, #waiting do
			local other = waiting[j]
			if not taken[other.player] then
				local gap = math.abs(first.entry.power - other.entry.power)
				if not bestGap or gap < bestGap then
					best, bestGap = other, gap
				end
			end
		end
		local window = Config.Match.RatingWindow + (os.clock() - first.entry.since) * Config.Match.RatingWindowGrowth
		if best and bestGap <= window then
			taken[first.player], taken[best.player] = true, true
			local sideA, sideB = playerSide(first.player), playerSide(best.player)
			if sideA and sideB then
				startMatch(sideA, sideB)
			end
		end
	end
end

function MatchService.start()
	RunService.Heartbeat:Connect(function(dt)
		for i = #matches, 1, -1 do
			local match = matches[i]
			if match.phase == "done" then
				table.remove(matches, i)
			else
				local ok, err = xpcall(stepMatch, debug.traceback, match, dt)
				if not ok then
					-- One broken match must never freeze the others.
					warn("[Match]", err)
					finish(match, "draw", "The arena malfunctioned")
				end
			end
		end
	end)
	task.spawn(function()
		while true do
			task.wait(1)
			runMatchmaking()
		end
	end)
	-- Rescue anyone who falls out of the hub.
	task.spawn(function()
		while true do
			task.wait(2)
			for _, player in Players:GetPlayers() do
				local root = rootOf({ model = player.Character })
				if root and not matchOf[player] and root.Position.Y < -40 then
					local profile = DataService.get(player)
					if profile and not RobotService.isLoading(player) then
						task.spawn(RobotService.returnToHub, player, profile)
					end
				end
			end
		end
	end)
end

return MatchService
