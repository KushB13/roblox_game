-- Global top lists, stored in OrderedDataStores and refreshed every two minutes.
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")

local LeaderboardService = {
	boards = {
		{ id = "Wins", title = "Arena Wins", rows = {} },
		{ id = "Compounds", title = "Compounds Forged", rows = {} },
		{ id = "Hits", title = "Hits Landed", rows = {} },
	},
	onRefresh = nil,
}

local stores = {}
for _, board in LeaderboardService.boards do
	pcall(function()
		stores[board.id] = DataStoreService:GetOrderedDataStore("RobotForge_" .. board.id .. "_v1")
	end)
end

local names = {}
local function nameOf(userId: number): string
	if not names[userId] then
		local ok, name = pcall(function()
			return Players:GetNameFromUserIdAsync(userId)
		end)
		if not ok then
			return "Player " .. userId
		end
		names[userId] = name
	end
	return names[userId]
end

function LeaderboardService.submit(userId: number, values)
	for id, value in values do
		if stores[id] and value > 0 and userId > 0 then
			pcall(function()
				stores[id]:SetAsync(tostring(userId), math.floor(value))
			end)
		end
	end
end

local function refresh()
	for _, board in LeaderboardService.boards do
		local store = stores[board.id]
		local ok, page = pcall(function()
			return store:GetSortedAsync(false, 10):GetCurrentPage()
		end)
		if ok then
			local rows = {}
			for _, entry in page do
				table.insert(rows, { name = nameOf(tonumber(entry.key) or 0), value = entry.value })
			end
			board.rows = rows
		end
	end
	if LeaderboardService.onRefresh then
		LeaderboardService.onRefresh(LeaderboardService.boards)
	end
end

function LeaderboardService.start()
	task.spawn(function()
		while true do
			refresh()
			task.wait(120)
		end
	end)
end

return LeaderboardService
