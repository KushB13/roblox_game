-- Checks the parts of the game that are felt rather than scored: walking, blasts, wrecks, meshes, music.
local Mock = require("./mock")
local T = require("./check")

local function client(options)
	table.clear(Mock.errors)
	local world = Mock.world(options)
	local server = world.vm()
	server.run(world.server:FindFirstChild("Main"))
	world.advance(1)
	local p = world.join(50)
	world.sender, world.clients = p, { [p] = true }
	local tree = world.loadClient(world.game:GetService("StarterPlayer"))
	local vm = world.vm(p)
	Mock.task.spawn(function()
		vm.run(tree:FindFirstChild("Main"))
	end)
	world.advance(8)
	assert(#Mock.errors == 0, table.concat(Mock.errors, "\n"))
	return world, vm, tree, p, server
end

print("Feel")

T.test("walking robots plant their feet, and knees bend the right way", function()
	local world, vm, tree, p = client()
	local V3 = vm.env.Vector3
	assert(world.call(vm.require(tree.State).act, "pilot"))
	world.advance(1)
	local model = p.Character
	local root, scale = model.PrimaryPart, model:GetAttribute("Scale")
	local Animator = vm.require(tree.RobotAnimator)
	local Builder = vm.require(world.game:GetService("ReplicatedStorage").Shared.RobotBuilder)
	local steps = 0
	Animator.onStep = function()
		steps += 1
	end
	-- Where the sole is, worked out from the joints exactly as the engine would.
	local function sole(side)
		local hip = root.CFrame * root:FindFirstChild("Leg" .. side .. "Motor").C0
		local knee = hip * root:FindFirstChild("Knee" .. side .. "Motor").C0
		return (knee * vm.env.CFrame.new(0, -1.55 * scale, 0)).Position, hip.Position, knee.Position
	end
	local speed, dt, still, moving = 14 * scale, 1 / 60, 0, 0
	local before = {}
	root.CFrame = vm.env.CFrame.new(root.Position) -- face -Z
	root.AssemblyLinearVelocity = V3.new(0, 0, -speed)
	for frame = 1, 240 do
		root.CFrame += V3.new(0, 0, -speed * dt)
		local camera = world.game.Workspace.CurrentCamera
		camera.CFrame = root.CFrame * vm.env.CFrame.new(0, 5, 30)
		world.advance(dt)
		if frame > 60 then
			for _, side in { "R", "L" } do
				local foot, hip, knee = sole(side)
				assert(foot.X == foot.X, "foot position is not a number")
				local reach = (foot - hip).Magnitude / scale
				assert(reach < 3.01, `leg stretched to {reach}`)
				-- The knee stays ahead of the straight line from hip to foot (forward is -Z).
				local t = (hip.Y - knee.Y) / (hip.Y - foot.Y)
				assert(knee.Z <= hip.Z + (foot.Z - hip.Z) * t + 0.05, "knee bends backwards")
				if before[side] then
					if (foot - before[side]).Magnitude < speed * dt * 0.35 then
						still += 1
					else
						moving += 1
					end
				end
				before[side] = foot
			end
		end
	end
	assert(steps >= 8, `only {steps} steps in four seconds`)
	-- Without planting, a foot would never be still while the body moves.
	assert(still / (still + moving) > 0.3, `feet slide: planted {still} of {still + moving} frames`)
	-- Standing still, the feet settle under the hips.
	root.AssemblyLinearVelocity = V3.zero
	world.advance(1.5)
	for _, side in { "R", "L" } do
		local foot, hip = sole(side)
		local under = V3.new(foot.X - hip.X, 0, foot.Z - hip.Z).Magnitude / scale
		assert(under < 0.45, `foot rests {under} away from its hip`)
		local floor = root.Position.Y - Builder.FootOffset * scale
		assert(math.abs(foot.Y - floor) < 0.15 * scale, `foot floats {foot.Y - floor}`)
	end
	assert(#Mock.errors == 0, Mock.errors[1])
end)

T.test("blasts throw loose props and leave distant ones alone", function()
	local world = Mock.world()
	local vm = world.vm()
	vm.run(world.server:FindFirstChild("Main"))
	local V3 = vm.env.Vector3
	local Blast = vm.require(world.game:GetService("ReplicatedStorage").Shared.Blast)
	local loose = world.game:GetService("CollectionService"):GetTagged("Loose")
	assert(#loose >= 20, `only {#loose} loose props`)
	local target = loose[1]
	Blast.fromEvent({ t = "nova", pos = target.Position + V3.new(3, 0, 0), radius = 8 })
	assert(target.AssemblyLinearVelocity.X < -5 and target.AssemblyLinearVelocity.Y > 3, "crate was not thrown")
	for _, body in loose do
		if (body.Position - target.Position).Magnitude > 25 then
			assert(body.AssemblyLinearVelocity.Magnitude == 0, "a distant prop moved")
		end
	end
end)

T.test("a beaten robot falls into pieces and is cleaned up", function()
	local world, vm, tree, p = client()
	local act = vm.require(tree.State).act
	assert(world.call(act, "practice"))
	world.advance(6)
	local model = p.Character
	model:SetAttribute("Wrecked", true)
	local wreck = world.game.Workspace.Effects:FindFirstChild("Wreck")
	assert(wreck, "no wreck appeared")
	local bodies, skins = 0, 0
	for _, x in wreck:GetChildren() do
		if x:GetAttribute("Slot") then
			skins += 1
		else
			bodies += 1
			assert(x.AssemblyLinearVelocity.Magnitude > 5, "limb was not thrown")
		end
	end
	T.eq(bodies, 10, "limbs")
	assert(skins >= 20, `only {skins} pieces of armour`)
	for _, x in model:GetChildren() do
		if x:GetAttribute("Slot") then
			T.eq(x.LocalTransparencyModifier, 1, "the whole robot is hidden")
		end
	end
	world.advance(1)
	world.call(act, "forfeit")
	world.advance(10)
	assert(not world.game.Workspace.Effects:FindFirstChild("Wreck"), "wreck was left behind")
	assert(#Mock.errors == 0, Mock.errors[1])
end)

T.test("without the mesh setting, robots and props still appear", function()
	local world, vm, _, _ = client({ noMeshes = true })
	local seen = 0
	for _, robot in world.game:GetService("CollectionService"):GetTagged("ForgeSkin") do
		for _, x in robot:GetChildren() do
			seen += if x:GetAttribute("Slot") and x.Transparency < 1 then 1 else 0
		end
	end
	assert(seen > 30, `only {seen} visible robot parts`)
	assert(vm, "client ran")
	assert(#Mock.errors == 0, Mock.errors[1])
end)

T.test("music keeps time, stays in key and never repeats a bar four times", function()
	local world = Mock.world()
	local vm = world.vm()
	local p = world.join(9)
	local tree = world.loadClient(world.game:GetService("StarterPlayer"))
	local Music = world.vm(p).require(tree.Music)
	assert(vm)
	for name, song in Music.songs do
		local allowed = {}
		for _, n in song.scale or {} do
			allowed[n % 12] = true
		end
		for _, chord in song.chords or {} do
			for _, n in chord do
				allowed[n % 12] = true
				allowed[(chord[1] + 7) % 12] = true
			end
		end
		local bars, count = {}, 0
		for step = 0, 16 * 16 - 1 do
			for _, n in Music.notes(name, step) do
				count += 1
				local bar = step // 16
				bars[bar] = (bars[bar] or "") .. `{step % 16}{n[1]}{math.floor(n[2] * 100)};`
				if song.scale and n[1] ~= "kick" and n[1] ~= "snare" and n[1] ~= "hat" then
					local semitone = 12 * math.log(n[2], 2)
					local nearest = math.round(semitone)
					assert(math.abs(semitone - nearest) < 1e-6, "note between keys")
					assert(allowed[nearest % 12], `{name}: note {nearest} is out of key`)
				end
				assert(n[3] > 0 and n[3] <= 2, "loudness out of range")
			end
		end
		assert(count > 5, name)
		for bar = 0, 12 do
			assert(not bars[bar] or song.once or not (bars[bar] == bars[bar + 1] and bars[bar] == bars[bar + 2]), `{name} repeats bar {bar}`)
		end
	end
end)

T.test("the rulebook is complete and RULEBOOK.md matches it", function()
	local fs = require("@lune/fs")
	local world = Mock.world()
	local shared = world.game:GetService("ReplicatedStorage").Shared
	local vm = world.vm()
	local book, version = vm.require(shared.Rulebook), vm.require(shared.Config).Version
	local Icons = world.vm(world.join(9)).require(world.loadClient(world.game:GetService("StarterPlayer")).UI.Icons)
	local out = { `# Robot Forge {version} rulebook`, "", "The game shows this same text under **Menu > Rulebook**.", "" }
	for _, chapter in book do
		assert(Icons.shapes[chapter.icon], `no icon {chapter.icon}`)
		table.insert(out, `## {chapter.title}\n`)
		for _, section in chapter.sections do
			table.insert(out, `### {section[1]}\n`)
			assert(#section[2] > 0, section[1])
			for _, line in section[2] do
				assert(not line:find("nil") and not line:find("table:"), line)
				table.insert(out, `- {line}`)
			end
			table.insert(out, "")
		end
	end
	local text = table.concat(out, "\n")
	if table.find(require("@lune/process").args, "write") then
		fs.writeFile("RULEBOOK.md", text)
	end
	assert(fs.isFile("RULEBOOK.md") and fs.readFile("RULEBOOK.md") == text, "RULEBOOK.md is out of date: run `lune run tests/feel -- write`")
end)

T.test("the tutorial can be finished, saved and replayed", function()
	local world, vm, tree, p, server = client()
	local State, Menu, RobotMenu = vm.require(tree.State), vm.require(tree.UI.Menu), vm.require(tree.UI.RobotMenu)
	local Tutorial = vm.require(tree.UI.Tutorial)
	local card = p.PlayerGui.ForgeTutorial.Tutorial
	assert(not p.PlayerGui:FindFirstChild("ForgeLoading"), "title screen never left")
	local function at(n)
		world.advance(1.5)
		assert(#Mock.errors == 0, Mock.errors[1])
		local now = State.profile.settings.tutorial
		assert(now == n, `expected step {n}, on step {now}`)
	end
	at(1)
	assert(card.Visible, "card hidden")
	RobotMenu.open()
	at(2)
	RobotMenu.close()
	assert(world.call(State.act, "pilot"))
	at(3)
	local root = p.Character.PrimaryPart
	for _ = 1, 14 do
		root.CFrame = vm.env.CFrame.new(root.Position + vm.env.Vector3.new(8, 0, 0))
		world.advance(0.2)
	end
	at(4)
	assert(world.call(State.act, "practice"))
	at(5)
	assert(State.battle, "no battle")
	-- Stand in for three hits; the battle itself is covered by the boot tests.
	State.battle.hud = table.clone(State.battle.hud or {})
	State.battle.hud.hits = 3
	world.advance(0.15)
	assert(State.profile.settings.tutorial == 6, `on step {State.profile.settings.tutorial}`)
	world.advance(1)
	world.call(State.act, "forfeit")
	world.advance(14)
	at(7)
	assert(State.battle == nil)
	assert(world.call(State.act, "buyUpgrade", "Health"))
	at(8)
	Menu.open("Elements")
	at(0)
	Menu.close()
	world.advance(0.3)
	assert(not card.Visible, "card stays after the end")
	-- Replay from the settings.
	assert(world.call(State.act, "setSetting", { name = "tutorial", value = 1 }))
	at(1)
	assert(card.Visible)
	Tutorial.set(0) -- the Skip button
	at(0)
	assert(server)
end)

T.test("fast graphics switches the costly lighting off and on again", function()
	local world, vm, tree = client()
	local State = vm.require(tree.State)
	local Lighting = world.game:GetService("Lighting")
	assert(Lighting.GlobalShadows == true)
	for _, on in { true, false } do
		assert(world.call(State.act, "setSetting", { name = "fast", value = on }))
		world.advance(1)
		assert(Lighting.GlobalShadows == not on)
		assert(Lighting:FindFirstChildOfClass("DepthOfFieldEffect").Enabled == not on)
	end
end)

T.finish()
