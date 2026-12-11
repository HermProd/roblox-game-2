-- Global leaderboards (saved with OrderedDataStores, shared by every server):
--   Most Wins (all time), Wins This Week (resets every Monday 00:00 UTC; the top 3 get coins the next
--   time they join) and Today's Daily (fewest guesses, then fastest time).
-- Boards in the lobby refresh every minute. The wins board switches between all-time and this week.
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")

local Leaderboards = {}

local WINS_KEY = "MW_Wins_v1"
local DAILY_KEY = "MW_Daily_v1_" -- .. day number (Easy Daily)
local DAILY_HARD_KEY = "MW_DailyHard_v1_" -- .. day number
local WEEKLY_KEY = "MW_Weekly_v1_" -- .. week number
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

-- Week number: weeks start on Monday 00:00 UTC (day 0, 1 Jan 1970, was a Thursday)
function Leaderboards.Week(time)
	return ((time or os.time()) // 86400 + 3) // 7
end
-- Seconds until this week's board resets
function Leaderboards.WeekLeft()
	return ((Leaderboards.Week() + 1) * 7 - 3) * 86400 - os.time()
end
local function weeklyStore(week)
	local ok, result = pcall(function()
		return DataStoreService:GetOrderedDataStore(WEEKLY_KEY .. week)
	end)
	return ok and result or nil
end

local pendingWins = {} -- [userId] = wins (written in batches so we don't hit DataStore limits)
local pendingWeekly = {} -- [week] = { [userId] = wins to add }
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
	local week = Leaderboards.Week()
	pendingWeekly[week] = pendingWeekly[week] or {}
	pendingWeekly[week][player.UserId] = (pendingWeekly[week][player.UserId] or 0) + 1
end

-- Where a player finished on last week's board (1-3), or nil. Cached for 10 minutes (last week's board
-- only changes in the first minute or two of the new week, while servers save their last wins).
local lastWeekTop = {} -- [week] = { userIds in order }
local lastWeekFetched = {} -- [week] = os.clock() when fetched
function Leaderboards.LastWeekPlace(userId)
	local week = Leaderboards.Week() - 1
	if not lastWeekTop[week] or os.clock() - lastWeekFetched[week] > 600 then
		local store = weeklyStore(week)
		local ok, pages = pcall(function()
			return store:GetSortedAsync(false, 3)
		end)
		if not ok or not pages then
			return nil -- (try again next time)
		end
		local top = {}
		for _, entry in pages:GetCurrentPage() do
			table.insert(top, tonumber(entry.key))
		end
		lastWeekTop[week] = top
		lastWeekFetched[week] = os.clock()
	end
	return table.find(lastWeekTop[week], userId), week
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

function Leaderboards.AddBoard(kind, rows, empty, title, prize)
	table.insert(boards, { kind = kind, rows = rows, empty = empty, title = title, prize = prize })
end

local function fetch(kind)
	local store
	if kind == "Wins" then
		store = winsStore
	elseif kind == "Weekly" then
		store = weeklyStore(Leaderboards.Week())
	else
		store = dailyStore(os.time() // 86400, kind == "DailyHard")
	end
	if not store then
		return nil
	end
	local ok, pages = pcall(function()
		return store:GetSortedAsync(kind ~= "Wins" and kind ~= "Weekly", ROWS) -- wins: highest first; daily: lowest first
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

local lists = {} -- [kind] = the last rows fetched
local function show(board, kind)
	local list = lists[kind]
	for i, row in board.rows do
		local entry = list and list[i]
		if entry then
			local value
			if kind == "Wins" or kind == "Weekly" then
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

local function weekLeftText()
	local left = Leaderboards.WeekLeft()
	local days, hours = left // 86400, (left % 86400) // 3600
	return days > 0 and (days .. "d " .. hours .. "h") or (hours .. "h " .. (left % 3600) // 60 .. "m")
end

local showingWeekly = false
local function redraw()
	for _, board in boards do
		if board.kind == "Wins" then
			-- the wins board takes turns: this week (with the reset timer), then all time
			local kind = showingWeekly and "Weekly" or "Wins"
			if board.title then
				board.title.Text = showingWeekly and ("WINS THIS WEEK  ·  resets in " .. weekLeftText()) or "MOST WINS (ALL TIME)"
			end
			if board.prize then
				board.prize.Visible = showingWeekly
			end
			board.empty.Text = showingWeekly and "No wins this week yet: top 3 win coins!" or "No wins yet: be the first!"
			show(board, kind)
		else
			show(board, board.kind)
		end
	end
end

local function refresh()
	for _, kind in { "Wins", "Weekly", "Daily", "DailyHard" } do
		lists[kind] = fetch(kind)
	end
	redraw()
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
			for week, list in pendingWeekly do
				pendingWeekly[week] = nil
				local store = weeklyStore(week)
				for userId, add in list do
					pcall(function()
						store:IncrementAsync(tostring(userId), add)
					end)
				end
			end
			refresh()
			-- switch the wins board between this week and all time every 10 seconds until the next refresh
			for _ = 1, 6 do
				showingWeekly = not showingWeekly
				redraw()
				task.wait(10)
			end
		end
	end)
end

return Leaderboards
