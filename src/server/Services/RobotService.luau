-- Owns the physical robots. A player's Character *is* their robot.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RobotBuilder = require(ReplicatedStorage.Shared.RobotBuilder)
local Stats = require(ReplicatedStorage.Shared.Stats)
local MapBuilder = require(script.Parent.MapBuilder)

local RobotService = { TAG = "ForgeRobot" }

local folder = Instance.new("Folder")
folder.Name = "Robots"
folder.Parent = workspace

local pendingDress = {}

function RobotService.hubSpawn(): CFrame
	return MapBuilder.HubSpawn * CFrame.new(math.random(-14, 14), 0, math.random(-6, 10))
end

function RobotService.speedFor(profile): number
	return Stats.compute(profile.equipped, profile.parts, profile.upgrades).speed
end

-- Creates (or replaces) the player's robot character.
function RobotService.spawn(player: Player, profile, at: CFrame): Model
	local old = player.Character
	local model = RobotBuilder.create(profile, player.Name)
	model:SetAttribute("FighterId", player.UserId)
	model:SetAttribute("Title", player.DisplayName)
	model:PivotTo(at)
	player.Character = model
	model.Parent = folder
	CollectionService:AddTag(model, RobotService.TAG)
	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	humanoid.WalkSpeed = RobotService.speedFor(profile)
	local root = model.PrimaryPart :: BasePart
	pcall(function()
		root:SetNetworkOwner(player)
	end)
	if old then
		old:Destroy()
	end
	return model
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
		local model = player.Character
		if model and model.Parent and model:FindFirstChild("HumanoidRootPart") then
			RobotBuilder.dress(model, profile)
			local humanoid = model:FindFirstChildOfClass("Humanoid")
			if humanoid and not model:GetAttribute("InMatch") then
				humanoid.WalkSpeed = RobotService.speedFor(profile)
			end
		end
	end)
end

return RobotService
