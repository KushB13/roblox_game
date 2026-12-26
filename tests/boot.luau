-- Runs the real server and client scripts together in the mock runtime.
local Mock = require("./mock")
local T = require("./check")

local function errorsSince(n)
	if #Mock.errors > n then
		error("runtime error: " .. table.concat(Mock.errors, "\n---\n", n + 1), 2)
	end
end
local V3
local function start(options)
	table.clear(Mock.errors)
	local world = Mock.world(options)
	world.sent = {}
	local vm = world.vm()
	vm.run(world.server:FindFirstChild("Main"))
	local net = world.game:GetService("ReplicatedStorage").Net
	function world.act(player, ...)
		return world.call(world.raw(net.Action).props.OnServerInvoke, player, ...)
	end
	function world.cast(player, slot, aim)
		net.Cast.OnServerEvent:Fire(player, slot, aim)
	end
	function world.last(player, kind)
		for i = #world.sent, 1, -1 do
			if world.sent[i].player == player and world.sent[i].args[1] == kind then
				return world.sent[i].args[2]
			end
		end
		return nil
	end
	world.advance(1)
	world.vmServer = vm
	V3 = vm.env.Vector3
	errorsSince(0)
	return world, vm
end

-- The player's robot standing in its hangar, or nil.
local function parkedRobot(world, player)
	for _, bay in world.game.Workspace.Hub:GetChildren() do
		if bay.Name:find("^Bay_") then
			for _, x in bay:GetChildren() do
				if x:GetAttribute("OwnerId") == player.UserId then
					return x
				end
			end
		end
	end
	return nil
end

-- Sections run separately so they can run in parallel: server1, server2, desktop, touch.
-- The two server sections take turns through the server tests. No argument runs everything.
local section = require("@lune/process").args[1]
if not section or section:find("^server") then
	print("Server")
	local real, turn = T.test, 0
	local T = setmetatable({
		test = function(name, f)
			turn += 1
			if not section or section == "server" .. (turn % 2 + 1) then
				real(name, f)
			end
		end,
	}, { __index = T })
	T.test("joins, spawns a robot and sends the profile", function()
		local world = start()
		local p = world.join(1)
		world.advance(1)
		errorsSince(0)
		assert(p.Character and p.Character:FindFirstChild("HumanoidRootPart"))
		T.eq(world.last(p, "profile").scrap, 250)
		T.eq(p.leaderstats.Level.Value, 1)
	end)

	T.test("actions validate, mutate, save, and survive a rejoin", function()
		local store = {}
		local world = start({ datastore = store })
		local p = world.join(5)
		world.advance(1)
		assert(world.act(p, "buyPart", "VisorBlock"))
		assert(world.act(p, "equipPart", "VisorBlock"))
		assert(not world.act(p, "buyPart", "VisorBlock"))
		assert(not world.act(p, "setPaint", 5))
		assert(not world.act(p, "setPaint", { role = {}, index = {} }))
		assert(not world.act(p, "nope"))
		assert(not world.act(p, {}))
		world.advance(1)
		world.leave(p)
		world.advance(1)
		T.eq(store.RobotForgeProfiles_v1.player_5.lock, nil, "lock released")
		local again = world.join(5)
		world.advance(1)
		T.eq(world.last(again, "profile").scrap, 30)
		T.eq(world.last(again, "profile").equipped.Head, "VisorBlock")
		errorsSince(0)
	end)

	T.test("a second server cannot open a locked profile", function()
		local store = {}
		local one = start({ datastore = store })
		one.join(6)
		one.advance(1)
		local two = start({ datastore = store })
		two.join(6)
		two.advance(40)
		assert(two.kicked[6], "should be asked to rejoin")
		T.eq(store.RobotForgeProfiles_v1.player_6.profile.scrap, 250)
	end)

	T.test("a failed load never overwrites saved data", function()
		local store = { RobotForgeProfiles_v1 = { player_7 = { profile = { scrap = 9999 } } } }
		local world = start({ datastore = store })
		world.datastoreDown = true
		world.join(7)
		world.advance(60)
		assert(world.kicked[7])
		world.datastoreDown = false
		T.eq(store.RobotForgeProfiles_v1.player_7.profile.scrap, 9999)
		errorsSince(0)
	end)

	T.test("server shutdown saves everyone", function()
		local store = {}
		local world = start({ datastore = store })
		local p = world.join(8)
		world.advance(1)
		world.act(p, "buyPart", "VisorBlock")
		Mock.task.spawn(world.closers[1])
		world.advance(2)
		T.eq(store.RobotForgeProfiles_v1.player_8.profile.scrap, 30)
		T.eq(store.RobotForgeProfiles_v1.player_8.lock, nil)
	end)

	-- Moves both robots together and presses attack every frame.
	local function brawl(world, attackers, seconds)
		world.advance(seconds, function()
			local a, b = attackers[1].Character, attackers[2] and attackers[2].Character
			if not a or not a.Parent then
				return
			end
			if not b then
				for _, robot in world.game.Workspace.Robots:GetChildren() do
					if robot ~= a then
						b = robot
					end
				end
			end
			if b and b.Parent then
				world.cast(attackers[1], 0, b.HumanoidRootPart.Position)
				world.cast(attackers[1], 1, b.HumanoidRootPart.Position)
				if attackers[2] then
					world.cast(attackers[2], 0, a.HumanoidRootPart.Position)
				end
			end
		end)
	end

	T.test("practice battle: start, fight, finish, reward, return to hub", function()
		local world = start()
		local p = world.join(10)
		world.advance(1)
		assert(world.act(p, "practice"))
		assert(not world.act(p, "buyPart", "VisorBlock"), "garage is locked in battle")
		assert(not world.act(p, "practice"))
		world.advance(1)
		local info = world.last(p, "matchStart")
		assert(info.practice and info.foeId < 0)
		-- The mock has no physics, so carry the player to the bot.
		world.advance(4)
		local mine = p.Character
		assert(mine:GetAttribute("Scale") == 1, "battles use the battle-sized robot")
		for _ = 1, 140 do
			for _, robot in world.game.Workspace.Robots:GetChildren() do
				if robot ~= mine then
					local gap = robot.HumanoidRootPart.Position - mine.HumanoidRootPart.Position
					if gap.Magnitude > 8 then
						mine:PivotTo(mine:GetPivot() + gap.Unit * 10)
					end
				end
			end
			brawl(world, { p }, 1)
			if world.last(p, "matchEnd") then
				break
			end
		end
		errorsSince(0)
		local summary = world.last(p, "matchEnd")
		assert(summary, "match never ended")
		assert(summary.damage > 0, "no damage dealt")
		assert(summary.hits > 0 and #summary.unlocked >= 1, "hits should unlock an element")
		world.advance(9)
		assert(world.last(p, "returnToHub"))
		T.eq(#world.game.Workspace.Robots:GetChildren(), 0, "battle robots removed")
		assert(not p.Character:GetAttribute("Scale"), "back on foot")
		assert(parkedRobot(world, p), "robot is back in its hangar")
		assert(not world.game.Workspace:FindFirstChild("Arena_1"), "arena removed")
		assert(world.act(p, "practice"), "can fight again")
		errorsSince(0)
	end)

	T.test("robot hangar: walk up, press, climb in, get out, only your own", function()
		local world = start()
		local a, b = world.join(61), world.join(62)
		world.advance(1)
		local robot = parkedRobot(world, a)
		assert(robot and parkedRobot(world, b), "both robots stand in their hangars")
		T.eq(robot:GetAttribute("Scale"), 2.4)
		assert(robot.PrimaryPart.Anchored)
		assert(not a.Character:GetAttribute("Scale"), "players start as their avatar")
		assert((a.Character.HumanoidRootPart.Position - robot.PrimaryPart.Position).Magnitude < 60, "spawn is next to the robot")
		assert(a.RespawnLocation ~= b.RespawnLocation)

		local click = robot.Parent:FindFirstChild("RobotTouch"):FindFirstChildOfClass("ClickDetector")
		click.MouseClick:Fire(a)
		assert(world.last(a, "robotMenu"), "pressing your robot opens its menu")
		click.MouseClick:Fire(b)
		assert(not world.last(b, "robotMenu") and world.last(b, "notice"), "someone else's robot stays closed")

		assert(not world.act(a, "exitRobot"))
		assert(world.act(a, "pilot"))
		assert(not world.act(a, "pilot"), "cannot climb in twice")
		T.eq(a.Character:GetAttribute("Scale"), 2.4)
		assert(not parkedRobot(world, a), "there is only ever one copy")
		assert(world.act(a, "setPaint", { role = "primary", index = 3 }), "can repaint while driving")
		world.advance(1)
		assert(world.act(a, "exitRobot"))
		world.advance(1)
		assert(not a.Character:GetAttribute("Scale") and parkedRobot(world, a))

		-- A fall or reset puts you back on foot; a battle can start from the driver's seat.
		assert(world.act(a, "pilot"))
		a.Character:FindFirstChildOfClass("Humanoid").Health = 0
		world.advance(8)
		assert(not a.Character:GetAttribute("Scale") and parkedRobot(world, a), "respawned on foot")
		assert(world.act(a, "pilot") and world.act(a, "practice"))
		T.eq(a.Character:GetAttribute("Scale"), 1)
		assert(not world.act(a, "pilot") and not world.act(a, "exitRobot"), "no swapping bodies in battle")
		world.leave(b)
		world.advance(1)
		assert(not parkedRobot(world, b), "robot leaves with its owner")
		errorsSince(0)
	end)

	T.test("two PvP matches run at once; disconnecting loses", function()
		local world = start()
		local ps = {}
		for i = 1, 4 do
			ps[i] = world.join(20 + i)
		end
		world.advance(1)
		for _, p in ps do
			assert(world.act(p, "joinQueue"))
		end
		world.advance(3)
		assert(world.game.Workspace:FindFirstChild("Arena_1") and world.game.Workspace:FindFirstChild("Arena_2"))
		world.advance(20)
		local foe = world.last(ps[1], "matchStart").foeId
		world.leave(ps[1])
		world.advance(1)
		local winner
		for _, p in ps do
			if p.UserId == foe then
				winner = p
			end
		end
		T.eq(world.last(winner, "matchEnd").outcome, "win")
		world.advance(10)
		errorsSince(0)
	end)

	T.test("hostile combat input and teleporting are rejected", function()
		local world = start()
		local a, b = world.join(31), world.join(32)
		world.advance(1)
		world.act(a, "joinQueue")
		world.act(b, "joinQueue")
		world.advance(8)
		for _, bad in { "x", -1, 9, 1.5, 0 / 0, {}, true } do
			world.cast(a, bad, V3.zero)
			world.cast(a, 0, bad)
		end
		world.cast(a, 0, V3.new(0 / 0, 0, 0))
		world.cast(a, 0, V3.new(1e9, 0, 0))
		local before = a.Character.HumanoidRootPart.Position
		a.Character:PivotTo(a.Character:GetPivot() + V3.new(0, 0, 60))
		world.advance(0.2)
		assert((a.Character.HumanoidRootPart.Position - before).Magnitude < 10, "teleport was not undone")
		T.eq(world.last(a, "hud").hp, world.last(a, "hud").maxHp)
		errorsSince(0)
	end)

	T.test("request floods are throttled", function()
		local world = start()
		local p = world.join(40)
		world.advance(1)
		local refused = 0
		for _ = 1, 60 do
			local _, message = world.act(p, "buyPart", "nope")
			refused += if message == "Slow down a little." then 1 else 0
		end
		assert(refused > 30, refused)
	end)
end

print("Client")
for _, touch in { false, true } do
	if section and section ~= (if touch then "touch" else "desktop") then
		continue
	end
	T.test(`full client session{if touch then " on touch" else ""}: every page, craft, battle, results`, function()
		local store = {
			RobotForgeProfiles_v1 = {
				player_50 = {
					profile = {
						scrap = 50000,
						xp = 9000,
						elements = { Fire = true, Air = true, Water = true, Metal = true, Earth = true },
						compounds = { SlagShot = true, DuneVeil = true, Gritsaw = true },
						loadout = { "SlagShot", "DuneVeil", "Gritsaw" },
						parts = { CrateFrame = { level = 3, condition = 8 }, StompLegs = { level = 0, condition = 50 } },
					},
				},
			},
		}
		local world = start({ datastore = store, touch = touch })
		local p = world.join(50)
		world.sender = p
		world.clients = { [p] = true }
		local client = world.game:GetService("StarterPlayer") -- container only
		local tree = world.loadClient(client)
		V3 = world.vm().env.Vector3
		local vm = world.vm(p)
		Mock.task.spawn(function()
			vm.run(tree:FindFirstChild("Main"))
		end)
		world.advance(2)
		errorsSince(0)
		local State = vm.require(tree.State)
		local function act(...)
			return world.call(State.act, ...)
		end
		local Menu = vm.require(tree.UI.Menu)
		assert(State.profile, "client never received the profile")
		local parked = parkedRobot(world, p)
		parked.Parent:FindFirstChild("RobotTouch"):FindFirstChildOfClass("ClickDetector").MouseClick:Fire(p)
		world.advance(0.5)
		local Showcase = vm.require(tree.Showcase)
		assert(Showcase.active, "robot menu frames the robot")
		vm.require(tree.UI.RobotMenu).close()
		assert(not Showcase.active)
		for _, action in { "pilot", "exitRobot" } do
			assert(act(action))
			world.advance(1)
			T.eq(State.mode, if action == "pilot" then "robot" else "avatar")
			errorsSince(0)
		end

		-- Press every enabled button on every page once.
		local pressed = 0
		for _, page in { "Garage", "Upgrades", "Elements", "Crafting", "Repair", "Rulebook", "Settings", "Play", "Arena" } do
			Menu.open(page)
			world.advance(0.2)
			local texts = {}
			for _, x in p.PlayerGui:GetDescendants() do
				if
					x.ClassName == "TextButton"
					and x.Text ~= ""
					and not texts[x.Text]
					and x.Text ~= "X"
					and not x.Text:find("Practice")
					and not x.Text:find("Forfeit")
				then
					texts[x.Text] = true
					pressed += 1
					x.Activated:Fire()
					world.advance(0.15)
					Menu.open(page)
					errorsSince(0)
				end
			end
		end
		assert(pressed > 60, `only pressed {pressed}`)
		act("leaveQueue")
		State.queued = false

		-- Craft through the UI state path
		if not State.profile.compounds.Emberlash then
			world.advance(2)
			assert(act("craft", { "Fire", "Air" }))
		end
		world.advance(1)
		act("equipCompound", { slot = 1, id = "Emberlash" })
		world.advance(1)
		assert(act("practice"))
		world.advance(6)
		errorsSince(0)
		assert(State.battle and State.battle.live and State.battle.hud, "battle did not go live on the client")
		vm.require(tree.CameraController).toggle()
		vm.require(tree.CameraController).toggle()
		local Combat = vm.require(tree.CombatController)
		Combat.setFiring(true)
		for slot = 1, 3 do
			Combat.use(slot)
			world.advance(1)
		end

		-- Every visual event, for every compound
		local Effects = vm.require(tree.Effects)
		local before = world.warnings or 0
		local Compounds = vm.require(world.game:GetService("ReplicatedStorage").Shared.Compounds)
		for i, c in Compounds.list do
			local at, me = V3.new(0, 600, 0), 50
			local dir = V3.new(0, 0, -1)
			Effects.play({
				{ t = "cast", who = me, key = c.id, slot = 1, kind = c.kind, dir = dir },
				{ t = "cone", who = me, key = c.id, pos = at, dir = dir, range = 20, angle = 60 },
				{
					t = "shot",
					id = 1e6 + i,
					who = me,
					key = c.id,
					pos = at,
					vel = dir * 50,
					radius = 1.5,
					life = 1,
					homing = 1,
				},
				{ t = "shotEnd", id = 1e6 + i, pos = at, splash = 6 },
				{ t = "charge", who = me, key = c.id, seconds = 0.5, dir = dir, range = 50 },
				{ t = "beam", who = me, key = c.id, pos = at, to = at + dir * 30, width = 1 },
				{ t = "nova", key = c.id, pos = at, radius = 10 },
				{ t = "warn", key = c.id, pos = at, radius = 10, seconds = 0.5 },
				{ t = "strike", key = c.id, pos = at, radius = 10 },
				{ t = "zone", id = 2e6 + i, who = me, key = c.id, pos = at, radius = 10, life = 0.5 },
				{ t = "aura", id = 3e6 + i, who = me, key = c.id, pos = at, radius = 10, life = 0.5 },
				{ t = "trap", id = 4e6 + i, who = me, key = c.id, pos = at, radius = 10, life = 0.5 },
				{ t = "blink", who = me, key = c.id, pos = at, to = at },
				{ t = "dash", who = me, key = c.id },
				{ t = "hit", who = me, by = -1, amount = 20, pos = at, dot = false },
				{ t = "hit", who = -1, by = me, amount = 20, pos = at, dot = false },
				{ t = "status", who = me, name = "shield", seconds = 0.2 },
			})
			world.advance(0.1)
			Effects.play({
				{ t = "areaEnd", id = 2e6 + i },
				{ t = "areaEnd", id = 3e6 + i },
				{ t = "areaEnd", id = 4e6 + i },
			})
		end
		T.eq(world.warnings or 0, before, "effect handlers warned")
		errorsSince(0)

		assert(act("forfeit"))
		world.advance(1)
		assert(world.last(p, "matchEnd").outcome == "loss")
		world.advance(9)
		T.eq(State.battle, nil)
		T.eq(State.mode, "avatar")
		assert(not State.battle, "back in the hub")
		errorsSince(0)
	end)
end

T.finish()
