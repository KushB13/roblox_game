--[[
	Owns every body in the game. In the hub a player walks around as their normal avatar while
	their robot stands in their hangar. They can climb in and drive it, and battles always put
	them inside a battle-sized copy.
]]
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local Parts = require(Shared.Parts)
local RobotBuilder = require(Shared.RobotBuilder)
local Stats = require(Shared.Stats)
local Levels = require(Shared.Levels)
local MapBuilder = require(script.Parent.MapBuilder)
local ShapeKit = require(script.Parent.ShapeKit)

local RobotService = { TAG = "ForgeRobot" }

local folder = Instance.new("Folder")
folder.Name = "Robots"
folder.Parent = workspace

local bays = {} -- [index] = bay, built once and reused
local bayOf = {} -- [player] = index
local parked = {} -- [player] = robot standing in the hangar
local modes = {} -- [player] = "avatar" | "robot" | "battle"
local loading = {} -- [player] = true while Roblox is loading their avatar
local pendingDress = {}

local function setMode(player: Player, mode: string)
	modes[player] = mode
	Net.get("Push"):FireClient(player, "mode", { mode = mode })
end

function RobotService.modeOf(player: Player): string?
	return modes[player]
end

function RobotService.isLoading(player: Player): boolean
	return loading[player] == true
end

function RobotService.speedFor(profile): number
	return Stats.compute(profile.equipped, profile.parts, profile.upgrades).speed
end

---------------------------------------------------------------- hangars

local function robotTouched(player: Player, index: number)
	if bayOf[player] == index then
		if parked[player] and modes[player] == "avatar" then
			Net.get("Push"):FireClient(player, "robotMenu", {})
		end
		return
	end
	for owner, theirs in bayOf do
		if theirs == index then
			Net.get("Push"):FireClient(player, "notice", `This is {owner.DisplayName}'s robot. Yours is waiting in your own hangar!`)
		end
	end
end

local function getBay(index: number)
	if not bays[index] then
		local bay = MapBuilder.bay(index)
		local click = Instance.new("ClickDetector")
		click.MaxActivationDistance = 70
		click.MouseClick:Connect(function(player)
			robotTouched(player, index)
		end)
		click.Parent = bay.touch
		local point = Instance.new("Attachment")
		point.Position = Vector3.new(0, -8, -11)
		point.Parent = bay.touch
		local prompt = Instance.new("ProximityPrompt")
		prompt.ObjectText = "Giant robot"
		prompt.ActionText = "Open"
		prompt.MaxActivationDistance = 22
		prompt.RequiresLineOfSight = false
		prompt.Triggered:Connect(function(player)
			robotTouched(player, index)
		end)
		prompt.Parent = point
		bay.prompt = prompt
		bays[index] = bay
	end
	return bays[index]
end

-- Built up front so the island never has gaps where hangars should be.
function RobotService.buildHangars()
	for index = 1, MapBuilder.BayCount do
		getBay(index)
	end
end

function RobotService.assign(player: Player)
	local index = 1
	local taken = {}
	for _, other in bayOf do
		taken[other] = true
	end
	while taken[index] do
		index += 1
	end
	bayOf[player] = index
	local bay = getBay(index)
	bay.setOwner(player.DisplayName)
	bay.prompt.ObjectText = `{player.DisplayName}'s robot`
	player.RespawnLocation = bay.spawn
end

local function unpark(player: Player)
	if parked[player] then
		parked[player]:Destroy()
		parked[player] = nil
	end
end

function RobotService.park(player: Player, profile)
	unpark(player)
	local bay = bays[bayOf[player]]
	if not bay then
		return
	end
	local model = RobotBuilder.create(profile, `{player.DisplayName}'s robot`, Config.HubRobotScale)
	model:SetAttribute("OwnerId", player.UserId)
	model:PivotTo(bay.robotFrame * CFrame.new(0, RobotBuilder.FootOffset * Config.HubRobotScale, 0));
	(model.PrimaryPart :: BasePart).Anchored = true;
	(model.PrimaryPart :: BasePart).CanQuery = false
	parked[player] = model
	model.Parent = bay.model
	CollectionService:AddTag(model, RobotService.TAG)
end

---------------------------------------------------------------- bodies

local function robotCharacter(player: Player, profile, at: CFrame, scale: number): Model
	local old = player.Character
	local model = RobotBuilder.create(profile, player.Name, scale)
	model:SetAttribute("FighterId", player.UserId)
	model:SetAttribute("Title", player.DisplayName)
	model:PivotTo(at)
	player.Character = model
	model.Parent = folder
	CollectionService:AddTag(model, RobotService.TAG)
	local root = model.PrimaryPart :: BasePart
	pcall(function()
		root:SetNetworkOwner(player)
	end)
	if old then
		old:Destroy()
	end
	return model
end

-- Battle robot: replaces whatever body the player has.
function RobotService.spawn(player: Player, profile, at: CFrame): Model
	local model = robotCharacter(player, profile, at, 1)
	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	humanoid.WalkSpeed = RobotService.speedFor(profile)
	setMode(player, "battle")
	return model
end

-- Puts the player in front of their hangar as their Roblox avatar. Yields while it loads.
function RobotService.spawnAvatar(player: Player)
	if loading[player] or not player.Parent then
		return
	end
	loading[player] = true
	local old = player.Character
	local ok, err = pcall(function()
		player:LoadCharacterAsync()
	end)
	loading[player] = nil
	if not player.Parent then
		return
	end
	if not ok then
		warn("[RobotService] avatar failed to load:", err)
	end
	if old and old ~= player.Character then
		old:Destroy()
	end
	setMode(player, "avatar")
	local character = player.Character
	local bay = bays[bayOf[player]]
	if character and bay then
		local root = character:WaitForChild("HumanoidRootPart", 5)
		if root and player.Character == character and modes[player] == "avatar" then
			character:PivotTo(bay.spawn.CFrame * CFrame.new(0, 3.5, 0))
		end
	end
end

-- Climb in: the parked robot becomes the player's body and can stomp around the island.
function RobotService.pilot(player: Player, profile): (boolean, string)
	if modes[player] ~= "avatar" or loading[player] or not parked[player] then
		return false, "Your robot is not ready yet."
	end
	local bay = bays[bayOf[player]]
	unpark(player)
	local scale = Config.HubRobotScale
	local model = robotCharacter(player, profile, bay.robotFrame * CFrame.new(0, RobotBuilder.FootOffset * scale + 0.3, 0), scale)
	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	humanoid.WalkSpeed = RobotService.speedFor(profile) * Config.HubDriveSpeed
	setMode(player, "robot")
	return true, ""
end

function RobotService.exitRobot(player: Player, profile): (boolean, string)
	if modes[player] ~= "robot" or loading[player] then
		return false, "You are not in your robot."
	end
	RobotService.spawnAvatar(player)
	RobotService.park(player, profile)
	return true, ""
end

-- After a battle, or after a fall.
function RobotService.returnToHub(player: Player, profile)
	RobotService.spawnAvatar(player)
	if player.Parent and modes[player] == "avatar" then
		RobotService.park(player, profile)
	end
end

function RobotService.spawnBot(build, id: number, name: string, at: CFrame): Model
	local model = RobotBuilder.create(build, name)
	model:SetAttribute("FighterId", id)
	model:SetAttribute("Title", name)
	model:PivotTo(at)
	model.Parent = folder
	CollectionService:AddTag(model, RobotService.TAG)
	local root = model.PrimaryPart :: BasePart
	pcall(function()
		root:SetNetworkOwner(nil)
	end)
	return model
end

-- Rebuilds the visible parts in place. Several changes in a row cause one rebuild.
function RobotService.redress(player: Player, profile)
	if pendingDress[player] then
		return
	end
	pendingDress[player] = true
	task.delay(0.15, function()
		pendingDress[player] = nil
		if parked[player] and parked[player].Parent then
			RobotBuilder.dress(parked[player], profile)
		elseif modes[player] == "robot" and player.Character and player.Character:FindFirstChild("HumanoidRootPart") then
			RobotBuilder.dress(player.Character, profile)
			local humanoid = player.Character:FindFirstChildOfClass("Humanoid")
			if humanoid then
				humanoid.WalkSpeed = RobotService.speedFor(profile) * Config.HubDriveSpeed
			end
		end
	end)
end

function RobotService.release(player: Player)
	unpark(player)
	local bay = bays[bayOf[player]]
	if bay then
		bay.setOwner(nil)
		bay.prompt.ObjectText = "Giant robot"
	end
	bayOf[player], modes[player], loading[player], pendingDress[player] = nil, nil, nil, nil
	if player.Character then
		player.Character:Destroy()
	end
end

-- A golden statue for the fountain, wearing one of each fancy part.
function RobotService.statue()
	local equipped, owned = {}, {}
	for slot, id in { Head = "WardenHelm", Chassis = "TitanKeel", Arms = "ColossusArms", Legs = "PillarLegs", Armor = "AegisSuit", Weapon = "QuakeMaul", Core = "ForgeStar", Cosmetic = "ChampionCape" } do
		equipped[slot] = if Parts.byId[id] then id else Parts.starters[slot]
	end
	local scale = 1.7
	local model = RobotBuilder.create({ equipped = equipped, parts = owned, paint = { primary = 1, secondary = 1, glow = 1 }, loadout = {}, upgrades = {} }, "Statue", scale)
	local root = model.PrimaryPart :: BasePart
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and part ~= root and part.Transparency < 0.9 then
			local dark = part:GetAttribute("Role") == "D" or part:GetAttribute("Role") == "K"
			part.Material = Enum.Material.Metal
			part.Reflectance = 0.12
			part.Color = if dark then Color3.fromRGB(176, 118, 36) else Color3.fromRGB(255, 200, 70)
			part.Transparency = 0
		end
	end
	model:PivotTo(MapBuilder.StatueFrame * CFrame.new(0, RobotBuilder.FootOffset * scale, 0))
	root.Anchored = true
	model.Parent = workspace:FindFirstChild("Hub")
end

-- Level shown over the hangar door.
function RobotService.label(player: Player, profile)
	local bay = bays[bayOf[player]]
	if bay then
		bay.prompt.ObjectText = `{player.DisplayName}'s robot (level {(Levels.fromXP(profile.xp))})`
	end
end

RobotService.kitReady = function()
	return ShapeKit.ready
end

return RobotService
