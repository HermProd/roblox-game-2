-- Global leaderboards (saved with OrderedDataStores, shared by every server):
--   Most Wins (all time) and Today's Daily (fewest guesses, then fastest time).
-- Boards in the lobby refresh every minute.
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")

local Leaderboards = {}

local WINS_KEY = "MW_Wins_v1"
local DAILY_KEY = "MW_Daily_v1_" -- .. day number (Easy Daily)
local DAILY_HARD_KEY = "MW_DailyHard_v1_" -- .. day number
local ROWS = 10

local winsStore = nil
pcall(function()
	winsStore = DataStoreService:GetOrderedDataStore(WINS_KEY)
end)
local function dailyStore(day, hard)
	local ok, result = pcall(function()
		return DataStoreService:GetOrderedDataStore((hard and DAILY_HARD_KEY or DAILY_KEY) .. day)
	end)
	return ok and result or nil
end

local pendingWins = {} -- [userId] = wins (written in batches so we don't hit DataStore limits)
local names = {} -- [userId] = name
local boards = {} -- { kind = "Wins" | "Daily", rows = { TextLabel }, empty = TextLabel }

local function nameOf(userId)
	if names[userId] then
		return names[userId]
	end
	local player = Players:GetPlayerByUserId(userId)
	if player then
		names[userId] = player.DisplayName
		return names[userId]
	end
	local ok, name = pcall(function()
		return Players:GetNameFromUserIdAsync(userId)
	end)
	names[userId] = ok and name or ("Player " .. userId)
	return names[userId]
end

function Leaderboards.RecordWin(player, data)
	pendingWins[player.UserId] = data.Wins
end

-- Lower is better: guesses first, then seconds
function Leaderboards.RecordDaily(player, guesses, seconds, difficulty)
	local store = dailyStore(os.time() // 86400, difficulty == "Hard")
	if not store then
		return
	end
	local score = guesses * 10000 + math.clamp(math.floor(seconds), 0, 9999)
	pcall(function()
		store:UpdateAsync(tostring(player.UserId), function(old)
			if old and old <= score then
				return nil -- keep their better score
			end
			return score
		end)
	end)
end

function Leaderboards.AddBoard(kind, rows, empty)
	table.insert(boards, { kind = kind, rows = rows, empty = empty })
end

local function fetch(kind)
	local store = kind == "Wins" and winsStore or dailyStore(os.time() // 86400, kind == "DailyHard")
	if not store then
		return nil
	end
	local ok, pages = pcall(function()
		return store:GetSortedAsync(kind ~= "Wins", ROWS) -- wins: highest first; daily: lowest first
	end)
	if not ok then
		return nil
	end
	local list = {}
	for _, entry in pages:GetCurrentPage() do
		local userId = tonumber(entry.key)
		if userId then
			table.insert(list, { name = nameOf(userId), value = entry.value })
		end
	end
	return list
end

local function refresh()
	for _, kind in { "Wins", "Daily", "DailyHard" } do
		local list = fetch(kind)
		for _, board in boards do
			if board.kind == kind then
				for i, row in board.rows do
					local entry = list and list[i]
					if entry then
						local value
						if kind == "Wins" then
							value = entry.value .. (entry.value == 1 and " win" or " wins")
						else
							local guesses, seconds = entry.value // 10000, entry.value % 10000
							value = guesses .. " guesses  ·  " .. string.format("%d:%02d", seconds // 60, seconds % 60)
						end
						row.Text = i .. ".  " .. entry.name .. "  —  " .. value
					else
						row.Text = ""
					end
				end
				board.empty.Visible = not list or #list == 0
			end
		end
	end
end

function Leaderboards.Start()
	task.spawn(function()
		while true do
			-- save pending win counts
			if winsStore then
				for userId, wins in pendingWins do
					pendingWins[userId] = nil
					pcall(function()
						winsStore:SetAsync(tostring(userId), wins)
					end)
				end
			end
			refresh()
			task.wait(60)
		end
	end)
end

return Leaderboards
