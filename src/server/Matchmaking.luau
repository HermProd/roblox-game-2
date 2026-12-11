-- Matchmaking queues for 1v1 Duels, 2v2 Teams and Free For All. When a queue has enough players,
-- they're sent to a free arena and the match starts. Free For All starts with 8 players, or with
-- 2+ after a short countdown. A player can only be in one queue, and never while in a match.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Server = script.Parent
local Match = require(Server.Match)
local Arena = require(Server.Arena)
local Remotes = require(Server.Remotes)

local Matchmaking = {}

local QUEUE_MODES = { "Duel", "Teams", "FFA" }
local queues = { Duel = {}, Teams = {}, FFA = {} }
local queuedIn = {} -- [player] = mode
local ffaCountdownStarted = nil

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

function Matchmaking.Join(player, mode)
	if not queues[mode] then
		return false, "That mode doesn't exist."
	end
	if Match.Of(player) then
		return false, "Finish your current round first!"
	end
	if queuedIn[player] == mode then
		return true
	end
	Matchmaking.Leave(player)
	table.insert(queues[mode], player)
	queuedIn[player] = mode
	return true
end

function Matchmaking.QueuedIn(player)
	return queuedIn[player]
end

local function start(mode, players)
	for _, player in players do
		removeFrom(queues[mode], player)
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
	Match.new(mode, players, { Arena = Arena.Acquire(), Teams = teams })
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
	local duel, teams, ffa = queues.Duel, queues.Teams, queues.FFA
	while #duel >= Config.Modes.Duel.Players do
		start("Duel", take(duel, Config.Modes.Duel.Players))
	end
	while #teams >= Config.Modes.Teams.Players do
		start("Teams", take(teams, Config.Modes.Teams.Players))
	end
	local ffaInfo = Config.Modes.FFA
	if #ffa >= ffaInfo.Players then
		ffaCountdownStarted = nil
		start("FFA", take(ffa, ffaInfo.Players))
	elseif #ffa >= ffaInfo.MinPlayers then
		ffaCountdownStarted = ffaCountdownStarted or os.clock()
		if os.clock() - ffaCountdownStarted >= ffaInfo.Countdown then
			ffaCountdownStarted = nil
			start("FFA", take(ffa, #ffa))
		end
	else
		ffaCountdownStarted = nil
	end
	-- tell everyone waiting how it's going
	for _, mode in QUEUE_MODES do
		local info = Config.Modes[mode]
		for _, player in queues[mode] do
			local startsIn = nil
			if mode == "FFA" and ffaCountdownStarted then
				startsIn = math.max(0, math.ceil(info.Countdown - (os.clock() - ffaCountdownStarted)))
			end
			Remotes.QueueStatus:FireClient(player, {
				Mode = mode,
				Name = info.Name,
				Count = #queues[mode],
				Needed = mode == "FFA" and info.MinPlayers or info.Players,
				Max = info.Players,
				StartsIn = startsIn,
			})
		end
	end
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
