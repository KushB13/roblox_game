-- The only remotes in the game.
--   Action  RemoteFunction  client -> server  (name, payload) -> ok, message, extra
--   Cast    RemoteEvent     client -> server  (slot, aimPoint)
--   Push    RemoteEvent     server -> client  (kind, data)
local RunService = game:GetService("RunService")

local Net = {}

function Net.createServer(parent: Instance)
	local folder = Instance.new("Folder")
	folder.Name = "Net"
	for name, class in { Action = "RemoteFunction", Cast = "RemoteEvent", Push = "RemoteEvent" } do
		local remote = Instance.new(class)
		remote.Name = name
		remote.Parent = folder
	end
	folder.Parent = parent
	Net.folder = folder
	return folder
end

function Net.get(name: string)
	local folder = Net.folder
	if not folder then
		assert(RunService:IsClient(), "Net.createServer must run first")
		folder = game:GetService("ReplicatedStorage"):WaitForChild("Net")
		Net.folder = folder
	end
	return folder:WaitForChild(name)
end

return Net
