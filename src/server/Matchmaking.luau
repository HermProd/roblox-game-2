-- Matchmaking queues for 1v1 Duels, 2v2 Teams and Free For All, one queue per difficulty (Easy/Hard),
-- so players only get matched with others who picked the same difficulty. When a queue has enough
-- players, they're sent to a free arena and the match starts. Free For All starts with 8 players, or
-- with 2+ after a short countdown. A player can only be in one queue, and never while in a match.
--
-- Every lobby table has its own queue ("Duel:Easy:3"), so the people sitting at a table play each other.
-- Queueing from the PLAY menu ("Duel:Easy") puts you at a table where someone is already waiting.
-- 1v1: if you're alone in a queue for Config.Bot.JoinAfter seconds, a bot joins (with a countdown).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Server = script.Parent
local Match = require(Server.Match)
local Arena = require(Server.Arena)
local Remotes = require(Server.Remotes)
local Bot = require(Server.Bot)

local Matchmaking = {}

local QUEUE_MODES = { "Duel", "Teams", "FFA" }
local queues = {} -- ["Duel:Easy"] (from the menu) or ["Duel:Easy:3"] (lobby table 3) = { players }
for _, mode in QUEUE_MODES do
	for _, difficulty in Config.ModeDifficulties[mode] do
		queues[mode .. ":" .. difficulty] = {}
	end
end
local queuedIn = {} -- [player] = queue key ("FFA:Hard")
local sideOf = {} -- [player] = 1 or 2: the team of the 2v2 chair they sat in (nil from the menu)
local ffaCountdownStarted = {} -- [queue key] = when the Free For All countdown started
local startedAt = {} -- [queue key] = when its last match started (the lobby tables show "MATCH STARTING!")
local botWaitStarted = {} -- [1v1 queue key] = when its one player started waiting alone (a bot joins after JoinAfter)

local function botIn(key)
	local since = botWaitStarted[key]
	return since and math.max(0, math.ceil(Config.Bot.JoinAfter - (os.clock() - since))) or nil
end

local function split(key)
	return string.match(key, "^(%a+):(%a+)")
end
local function isTable(key)
	return string.match(key, "^%a+:%a+:%d+$") ~= nil
end

-- the table queue (same mode and difficulty) with the most people waiting that still has room
local function busiestTable(base)
	local mode = split(base)
	local best, bestCount = nil, 0
	for key, list in queues do
		if isTable(key) and string.sub(key, 1, #base + 1) == base .. ":" and #list > bestCount and #list < Config.Modes[mode].Players then
			best, bestCount = key, #list
		end
	end
	return best
end

local function removeFrom(list, player)
	local index = table.find(list, player)
	if index then
		table.remove(list, index)
	end
end

function Matchmaking.Leave(player)
	local mode = queuedIn[player]
	if mode then
		removeFrom(queues[mode], player)
		queuedIn[player] = nil
		sideOf[player] = nil
		if player.Parent then
			Remotes.QueueStatus:FireClient(player, nil)
		end
	end
end

-- The queue key a player would join (tableId = a lobby table's number, or nil from the menu)
function Matchmaking.Key(mode, difficulty, tableId)
	local key = tostring(mode) .. ":" .. tostring(difficulty or "Easy")
	if tableId then
		key ..= ":" .. math.floor(tonumber(tableId) or 0)
	end
	return key
end

function Matchmaking.Join(player, mode, difficulty, tableId, side)
	local base = Matchmaking.Key(mode, difficulty)
	if not queues[base] then
		return false, "That mode doesn't exist."
	end
	if Match.Of(player) then
		return false, "Finish your current round first!"
	end
	local key = tableId and Matchmaking.Key(mode, difficulty, tableId) or busiestTable(base) or base
	queues[key] = queues[key] or {}
	if queuedIn[player] == key then
		return true
	end
	Matchmaking.Leave(player)
	table.insert(queues[key], player)
	queuedIn[player] = key
	sideOf[player] = (side == 1 or side == 2) and side or nil
	return true
end

function Matchmaking.QueuedIn(player)
	return queuedIn[player]
end

local function start(key, players)
	local mode, difficulty = split(key)
	startedAt[key] = os.clock()
	for _, player in players do
		if not Bot.Is(player) then
			removeFrom(queues[key], player)
			queuedIn[player] = nil
			Remotes.QueueStatus:FireClient(player, nil)
		end
	end
	local teams = nil
	if mode == "Teams" then
		-- players keep the team of the chair they sat in; everyone else fills the gaps
		teams = {}
		local size = { 0, 0 }
		local perTeam = #players / 2
		for _, player in players do
			local side = sideOf[player]
			if side and size[side] < perTeam then
				teams[player] = side
				size[side] += 1
			end
		end
		for _, player in players do
			if not teams[player] then
				local side = size[1] < perTeam and 1 or 2
				teams[player] = side
				size[side] += 1
			end
		end
	end
	local arena = Arena.Acquire()
	local ok, err = pcall(Match.new, mode, players, { Arena = arena, Teams = teams, Difficulty = difficulty })
	if not ok then
		-- something went wrong starting the match: free everyone instead of leaving them stuck
		warn("[Middle Word] Couldn't start a " .. mode .. " match:", err)
		arena:Release()
		for _, player in players do
			Match.Forget(player)
			if player.Parent then
				Remotes.Toast:FireClient(player, "Couldn't start the match. Please queue again!", "error")
			end
		end
	end
end

local function take(list, count)
	local picked = {}
	for i = 1, count do
		picked[i] = list[i]
	end
	-- shuffle so teams and booths are random
	local rng = Random.new()
	for i = #picked, 2, -1 do
		local j = rng:NextInteger(1, i)
		picked[i], picked[j] = picked[j], picked[i]
	end
	return picked
end

local function tick()
	-- (drop anyone who left or got into a round some other way)
	for player, mode in queuedIn do
		if not player.Parent or Match.Of(player) then
			removeFrom(queues[mode], player)
			queuedIn[player] = nil
		end
	end
	-- people who queued from the menu sit down at a table where someone is already waiting
	for key, list in queues do
		if not isTable(key) and #list > 0 then
			for _, player in table.clone(list) do
				local target = busiestTable(key)
				if not target then
					break
				end
				removeFrom(list, player)
				table.insert(queues[target], player)
				queuedIn[player] = target
			end
		end
	end
	for key, list in queues do
		local mode, difficulty = split(key)
		local info = Config.Modes[mode]
		if mode == "FFA" then
			if #list >= info.Players then
				ffaCountdownStarted[key] = nil
				start(key, take(list, info.Players))
			elseif #list >= info.MinPlayers then
				ffaCountdownStarted[key] = ffaCountdownStarted[key] or os.clock()
				if os.clock() - ffaCountdownStarted[key] >= info.Countdown then
					ffaCountdownStarted[key] = nil
					start(key, take(list, #list))
				end
			else
				ffaCountdownStarted[key] = nil
			end
		else
			while #list >= info.Players do
				start(key, take(list, info.Players))
			end
			-- 1v1 with nobody to play: a bot takes the empty seat after the countdown
			if mode == "Duel" and #list == 1 then
				botWaitStarted[key] = botWaitStarted[key] or os.clock()
				if os.clock() - botWaitStarted[key] >= Config.Bot.JoinAfter then
					botWaitStarted[key] = nil
					-- (someone else waiting alone at another table of the same kind? play them instead of a bot)
					local base = mode .. ":" .. difficulty
					local partner = nil
					for otherKey, other in queues do
						if otherKey ~= key and #other == 1 and (otherKey == base or string.sub(otherKey, 1, #base + 1) == base .. ":") then
							partner = other[1]
							removeFrom(other, partner)
							queuedIn[partner] = nil
							botWaitStarted[otherKey] = nil
							break
						end
					end
					start(key, { list[1], partner or Bot.New() })
				end
			else
				botWaitStarted[key] = nil
			end
		end
	end
	-- tell everyone waiting how it's going
	for key, list in queues do
		local mode, difficulty = split(key)
		local info = Config.Modes[mode]
		for _, player in list do
			local startsIn = nil
			if ffaCountdownStarted[key] then
				startsIn = math.max(0, math.ceil(info.Countdown - (os.clock() - ffaCountdownStarted[key])))
			end
			Remotes.QueueStatus:FireClient(player, {
				Mode = mode,
				Difficulty = difficulty,
				Name = info.Name .. " (" .. difficulty .. ")",
				Count = #list,
				Needed = mode == "FFA" and info.MinPlayers or info.Players,
				Max = info.Players,
				StartsIn = startsIn,
				BotIn = botIn(key),
			})
		end
	end
end

-- What a lobby table shows: { Count, Needed, Max, StartsIn, Starting }
function Matchmaking.Status(mode, difficulty, tableId)
	if not queues[Matchmaking.Key(mode, difficulty)] then
		return nil
	end
	local key = Matchmaking.Key(mode, difficulty, tableId)
	local list = queues[key] or {}
	local info = Config.Modes[mode]
	local startsIn = nil
	if ffaCountdownStarted[key] then
		startsIn = math.max(0, math.ceil(info.Countdown - (os.clock() - ffaCountdownStarted[key])))
	end
	return {
		Count = #list,
		Needed = mode == "FFA" and info.MinPlayers or info.Players,
		Max = info.Players,
		StartsIn = startsIn,
		BotIn = botIn(key),
		Starting = startedAt[key] ~= nil and os.clock() - startedAt[key] < 5,
	}
end

function Matchmaking.Start()
	Players.PlayerRemoving:Connect(Matchmaking.Leave)
	task.spawn(function()
		while true do
			task.wait(1)
			local ok, err = pcall(tick)
			if not ok then
				warn("[Middle Word] Matchmaking error:", err)
			end
		end
	end)
end

return Matchmaking
