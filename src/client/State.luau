-- Client copy of the player's profile plus helpers for talking to the server.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Net = require(ReplicatedStorage.Shared.Net)

local State = {
	profile = nil :: any,
	mode = "avatar", -- "avatar", "robot" (driving in the hub) or "battle"
	battle = nil :: any,
	queued = false,
}

local listeners = {}

function State.onChange(f)
	table.insert(listeners, f)
end

function State.changed()
	for _, f in listeners do
		task.spawn(f)
	end
end

State.notify = function(_text: string, _good: boolean?) end -- replaced by the menu

-- Runs a server action and shows its message. Returns ok, extra.
local busy = false
function State.act(name: string, payload: any?): (boolean, any)
	if busy then
		return false, nil
	end
	busy = true
	local success, ok, message, extra = pcall(function()
		return (Net.get("Action") :: RemoteFunction):InvokeServer(name, payload)
	end)
	busy = false
	if not success then
		State.notify("Connection problem. Please try again.", false)
		return false, nil
	end
	if message and message ~= "" then
		State.notify(message, ok)
	end
	return ok, extra
end

return State
