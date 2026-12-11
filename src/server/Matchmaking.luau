-- Matchmaking queues for 1v1 Duels, 2v2 Teams and Free For All, one queue per difficulty (Easy/Hard),
-- so players only get matched with others who picked the same difficulty. When a queue has enough
-- players, they're sent to a free arena and the match starts. Free For All starts with 8 players, or
-- with 2+ after a short countdown. A player can only be in one queue, and never while in a match.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Server = script.Parent
local Match = require(Server.Match)
local Arena = require(Server.Arena)
local Remotes = require(Server.Remotes)

local Matchmaking = {}

local QUEUE_MODES = { "Duel", "Teams", "FFA" }
local queues = {} -- ["Duel:Easy"] = { players }
for _, mode in QUEUE_MODES do
	for _, difficulty in Config.ModeDifficulties[mode] do
		queues[mode .. ":" .. difficulty] = {}
	end
end
local queuedIn = {} -- [player] = queue key ("FFA:Hard")
local ffaCountdownStarted = {} -- [queue key] = when the Free For All countdown started
local startedAt = {} -- [queue key] = when its last match started (the lobby tables show "MATCH STARTING!")

local function split(key)
	return string.match(key, "^(%a+):(%a+)$")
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
		if player.Parent then
			Remotes.QueueStatus:FireClient(player, nil)
		end
	end
end

function Matchmaking.Join(player, mode, difficulty)
	local key = tostring(mode) .. ":" .. tostring(difficulty or "Easy")
	if not queues[key] then
		return false, "That mode doesn't exist."
	end
	if Match.Of(player) then
		return false, "Finish your current round first!"
	end
	if queuedIn[player] == key then
		return true
	end
	Matchmaking.Leave(player)
	table.insert(queues[key], player)
	queuedIn[player] = key
	return true
end

function Matchmaking.QueuedIn(player)
	return queuedIn[player]
end

local function start(key, players)
	local mode, difficulty = split(key)
	startedAt[key] = os.clock()
	for _, player in players do
		removeFrom(queues[key], player)
		queuedIn[player] = nil
		Remotes.QueueStatus:FireClient(player, nil)
	end
	local teams = nil
	if mode == "Teams" then
		teams = {}
		for i, player in players do
			teams[player] = i <= #players / 2 and 1 or 2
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
	for key, list in queues do
		local mode = split(key)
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
			})
		end
	end
end

-- What the lobby's matchmaking tables show: { Count, Needed, Max, StartsIn, Starting } for a queue key
function Matchmaking.Status(mode, difficulty)
	local key = tostring(mode) .. ":" .. tostring(difficulty)
	local list = queues[key]
	if not list then
		return nil
	end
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
