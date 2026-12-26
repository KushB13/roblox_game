-- Server entry point: builds the world, handles joins and leaves, routes client actions.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
Net.createServer(ReplicatedStorage)
Players.CharacterAutoLoads = false

local Logic = require(script.Parent.Logic.ProfileLogic)
local Services = script.Parent.Services
local DataService = require(Services.DataService)
local MapBuilder = require(Services.MapBuilder)
local RobotService = require(Services.RobotService)
local MatchService = require(Services.MatchService)
local ShapeKit = require(Services.ShapeKit)
local LeaderboardService = require(Services.LeaderboardService)

local pushRemote = Net.get("Push")

---------------------------------------------------------------- profile replication

local pendingPush = {}

local function updateLeaderstats(player: Player, profile)
	local stats = player:FindFirstChild("leaderstats")
	if not stats then
		stats = Instance.new("Folder")
		stats.Name = "leaderstats"
		for _, name in { "Level", "Wins" } do
			local value = Instance.new("IntValue")
			value.Name = name
			value.Parent = stats
		end
		stats.Parent = player
	end
	stats.Level.Value = Logic.level(profile)
	stats.Wins.Value = profile.stats.wins
end

-- Sends the whole profile once per frame at most, however many changes happened.
local function profileChanged(player: Player)
	if pendingPush[player] then
		return
	end
	pendingPush[player] = true
	task.defer(function()
		pendingPush[player] = nil
		local profile = DataService.get(player)
		if profile and player.Parent then
			pushRemote:FireClient(player, "profile", profile)
			updateLeaderstats(player, profile)
			RobotService.label(player, profile)
		end
	end)
end
MatchService.onProfileChanged = profileChanged

---------------------------------------------------------------- client actions

-- look = the robot's appearance changed; free = allowed during a battle
local actions = {
	buyPart = { run = function(_, p, x) return Logic.buyPart(p, x) end },
	equipPart = { look = true, run = function(_, p, x) return Logic.equipPart(p, x) end },
	upgradePart = { look = true, run = function(_, p, x) return Logic.upgradePart(p, x) end },
	setPaint = { look = true, run = function(_, p, x) return Logic.setPaint(p, x.role, x.index) end },
	saveBlueprint = { run = function(_, p, x) return Logic.saveBlueprint(p, x) end },
	loadBlueprint = { look = true, run = function(_, p, x) return Logic.loadBlueprint(p, x) end },
	buyUpgrade = { look = true, run = function(_, p, x) return Logic.buyUpgrade(p, x) end },
	repairPart = { look = true, run = function(_, p, x) return Logic.repairPart(p, x) end },
	repairAll = { look = true, run = function(_, p) return Logic.repairAll(p) end },
	patch = { look = true, run = function(_, p) return Logic.patch(p) end },
	setElementTarget = { run = function(_, p, x) return Logic.setElementTarget(p, x) end },
	craft = { look = true, run = function(_, p, x) return Logic.craft(p, x) end },
	equipCompound = { look = true, run = function(_, p, x) return Logic.equipCompound(p, x.slot, x.id) end },
	claimDaily = { run = function(_, p) return Logic.claimDaily(p, os.time()) end },
	claimChallenge = { run = function(_, p, x) return Logic.claimChallenge(p, x) end },
	claimAchievement = { run = function(_, p, x) return Logic.claimAchievement(p, x) end },
	setSetting = { free = true, run = function(_, p, x) return Logic.setSetting(p, x.name, x.value) end },
	joinQueue = { run = function(player) return MatchService.joinQueue(player) end },
	leaveQueue = { run = function(player) return MatchService.leaveQueue(player) end },
	practice = { run = function(player) return MatchService.practice(player) end },
	pilot = { run = function(player, p) return RobotService.pilot(player, p) end },
	exitRobot = { run = function(player, p) return RobotService.exitRobot(player, p) end },
	forfeit = { free = true, run = function(player) return MatchService.forfeit(player) end },
	leaderboards = { free = true, run = function() return true, "", LeaderboardService.boards end },
}
local TABLE_PAYLOAD = { setPaint = true, equipCompound = true, setSetting = true }

-- Token buckets: a short burst is fine, a flood is ignored.
local buckets = {}
local function allow(player: Player, kind: string, perSecond: number, burst: number): boolean
	local mine = buckets[player]
	if not mine then
		return false
	end
	local now = os.clock()
	local bucket = mine[kind] or { tokens = burst, at = now }
	mine[kind] = bucket
	bucket.tokens = math.min(burst, bucket.tokens + (now - bucket.at) * perSecond)
	bucket.at = now
	if bucket.tokens < 1 then
		return false
	end
	bucket.tokens -= 1
	return true
end

Net.get("Action").OnServerInvoke = function(player: Player, name, payload)
	local action = type(name) == "string" and actions[name]
	if not action then
		return false, "Unknown action."
	elseif not allow(player, "action", 8, 16) then
		return false, "Slow down a little."
	elseif TABLE_PAYLOAD[name] and type(payload) ~= "table" then
		return false, "Invalid request."
	end
	local profile = DataService.get(player)
	if not profile then
		return false, "Your robot is still loading."
	elseif MatchService.isBusy(player) and not action.free then
		return false, "Finish your battle first."
	end
	Logic.refreshDay(profile, os.time())
	local ok, message, extra = action.run(player, profile, payload)
	if ok and name ~= "leaderboards" then
		profileChanged(player)
		if action.look then
			RobotService.redress(player, profile)
		end
	end
	return ok, message, extra
end

Net.get("Cast").OnServerEvent:Connect(function(player: Player, slot, aim)
	if allow(player, "cast", 20, 20) then
		MatchService.cast(player, slot, aim)
	end
end)

---------------------------------------------------------------- joining and leaving

local function watchCharacter(player: Player)
	player.CharacterAdded:Connect(function(character)
		local humanoid = character:WaitForChild("Humanoid", 10) :: Humanoid?
		if humanoid then
			humanoid.Died:Connect(function()
				task.wait(2)
				local profile = DataService.get(player)
				-- During a battle MatchService handles the missing robot itself.
				if profile and player.Character == character and not MatchService.isBusy(player) then
					RobotService.returnToHub(player, profile)
				end
			end)
		end
	end)
end

local function submitScores(player: Player, profile)
	LeaderboardService.submit(player.UserId, {
		Wins = profile.stats.wins,
		Compounds = Logic.metric(profile, "compounds"),
		Hits = profile.stats.hits,
	})
end

local function joined(player: Player)
	if buckets[player] then
		return
	end
	buckets[player] = {}
	watchCharacter(player)
	RobotService.assign(player)
	-- Walk around straight away; the robot appears once the save has loaded.
	task.spawn(RobotService.spawnAvatar, player)
	local profile, problem = DataService.load(player)
	if not profile then
		if problem ~= "left" then
			player:Kick(problem)
		end
		return
	end
	Logic.refreshDay(profile, os.time())
	profileChanged(player)
	while not RobotService.kitReady() do
		task.wait(0.1)
	end
	if player.Parent and DataService.get(player) and RobotService.modeOf(player) ~= "battle" then
		RobotService.park(player, profile)
	end
	if DataService.isTemporary(player) then
		pushRemote:FireClient(player, "notice", "Studio test mode: progress will not be saved.")
	end
end

local function left(player: Player)
	MatchService.playerLeaving(player)
	local profile = DataService.get(player)
	local temporary = DataService.isTemporary(player)
	DataService.release(player)
	if profile and not temporary then
		submitScores(player, profile)
	end
	RobotService.release(player)
	buckets[player] = nil
end

---------------------------------------------------------------- start

-- Debris made by players' own devices may hit the world, but not robots or other debris.
local PhysicsService = game:GetService("PhysicsService")
for _, group in { "Debris", "Robots" } do
	PhysicsService:RegisterCollisionGroup(group)
	PhysicsService:CollisionGroupSetCollidable("Debris", group, false)
end
MapBuilder.lighting()
local screens = MapBuilder.hub(function(player: Player, page: string)
	if not MatchService.isBusy(player) then
		pushRemote:FireClient(player, "openPage", page)
	end
end)
RobotService.buildHangars()
-- Bevels are carved in the background; robots wait for theirs, scenery is swapped when ready.
task.spawn(function()
	ShapeKit.prepareRobots()
	RobotService.statue()
	local scenery = MapBuilder.polishable
	MapBuilder.polishable = {}
	ShapeKit.polish(scenery)
end)
LeaderboardService.onRefresh = function(boards)
	for index, board in boards do
		local lines = { board.title:upper(), "" }
		for rank = 1, 8 do
			local row = board.rows[rank]
			table.insert(lines, if row then `{rank}. {row.name}  {row.value}` else `{rank}. ---`)
		end
		screens[index].Text = table.concat(lines, "\n")
	end
end

DataService.start()
MatchService.start()
LeaderboardService.start()
Players.PlayerAdded:Connect(joined)
Players.PlayerRemoving:Connect(left)
for _, player in Players:GetPlayers() do
	task.spawn(joined, player)
end
game:BindToClose(function()
	-- PlayerRemoving also runs, but release() only saves once per session.
	DataService.shutdown()
end)
