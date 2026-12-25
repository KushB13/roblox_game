--[[
	Loads and saves profiles with session locking: a profile is owned by one server at a
	time, so joining a second server before the first has saved cannot duplicate Scrap.

	If data cannot be loaded, the player is asked to rejoin. They are never given a blank
	profile that could overwrite their real one. The exception is Studio without API access,
	where a temporary profile is used and never saved.
]]
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")
local ProfileLogic = require(script.Parent.Parent.Logic.ProfileLogic)

local STORE = "RobotForgeProfiles_v1"
local LOCK_EXPIRES = 600
local AUTOSAVE = 120
local LOAD_ATTEMPTS = 6

local DataService = { onRelease = nil }
local sessions = {} -- [player] = { profile, temporary, saving }
local serverId = HttpService:GenerateGUID(false)

local store
local storeOk = pcall(function()
	store = DataStoreService:GetDataStore(STORE)
end)

local function keyFor(player: Player): string
	return "player_" .. player.UserId
end

-- "ok", profile | "locked" | "error"
local function tryLoad(player: Player)
	local status, profile = "error", nil
	local ok, err = pcall(function()
		store:UpdateAsync(keyFor(player), function(record)
			record = record or {}
			local lock = record.lock
			if lock and lock.server ~= serverId and os.time() - lock.time < LOCK_EXPIRES then
				status = "locked"
				return nil
			end
			status = "ok"
			profile = ProfileLogic.sanitize(record.profile)
			record.profile = profile
			record.lock = { server = serverId, time = os.time() }
			return record
		end)
	end)
	if not ok then
		warn("[Data] load failed:", err)
		return "error"
	end
	return status, profile
end

function DataService.load(player: Player): (any?, string?)
	if not storeOk then
		if RunService:IsStudio() then
			sessions[player] = { profile = ProfileLogic.newProfile(), temporary = true }
			return sessions[player].profile
		end
		return nil, "Saved data is unavailable right now. Please rejoin in a minute."
	end
	local status, profile
	for attempt = 1, LOAD_ATTEMPTS do
		status, profile = tryLoad(player)
		if status == "ok" then
			break
		end
		if status == "error" and RunService:IsStudio() then
			sessions[player] = { profile = ProfileLogic.newProfile(), temporary = true }
			return sessions[player].profile
		end
		task.wait(math.min(2 * attempt, 6))
		if not player.Parent then
			return nil, "left"
		end
	end
	if status == "locked" then
		return nil, "Your robot is still being saved on another server. Please rejoin in a minute."
	elseif status ~= "ok" then
		return nil, "Your saved robot could not be loaded, so nothing was changed. Please rejoin."
	end
	sessions[player] = { profile = profile, temporary = false }
	if not player.Parent then
		-- Left while loading: give the lock back immediately.
		DataService.release(player)
		return nil, "left"
	end
	return profile
end

function DataService.get(player: Player)
	local session = sessions[player]
	return session and session.profile
end

function DataService.isTemporary(player: Player): boolean
	local session = sessions[player]
	return session ~= nil and session.temporary
end

-- "ok" | "lost" (another server owns the profile now) | "error"
local function write(player: Player, session, release: boolean): string
	if session.temporary then
		return "ok"
	end
	local attempts = if release then 4 else 1
	for attempt = 1, attempts do
		local result = "ok"
		local ok, err = pcall(function()
			store:UpdateAsync(keyFor(player), function(record)
				if not record or not record.lock or record.lock.server ~= serverId then
					result = "lost"
					return nil
				end
				result = "ok"
				record.profile = session.profile
				record.lock = if release then nil else { server = serverId, time = os.time() }
				return record
			end)
		end)
		if ok then
			return result
		end
		warn("[Data] save failed:", err)
		if attempt < attempts then
			task.wait(attempt)
		end
	end
	return "error"
end

function DataService.release(player: Player)
	local session = sessions[player]
	if not session then
		return
	end
	sessions[player] = nil
	write(player, session, true)
end

function DataService.start()
	task.spawn(function()
		while true do
			task.wait(AUTOSAVE)
			for player, session in table.clone(sessions) do
				task.spawn(function()
					if sessions[player] == session and write(player, session, false) == "lost" then
						sessions[player] = nil
						player:Kick("Your robot was loaded on another server.")
					end
				end)
				task.wait(0.2)
			end
		end
	end)
end

-- Saves everyone in parallel; Roblox allows 30 seconds before the server closes.
function DataService.shutdown()
	local waiting = 0
	for player in table.clone(sessions) do
		waiting += 1
		task.spawn(function()
			DataService.release(player)
			waiting -= 1
		end)
	end
	local started = os.clock()
	while waiting > 0 and os.clock() - started < 25 do
		task.wait(0.1)
	end
end

return DataService
