-- Daily quests: every player gets 3 small goals each UTC day (picked at random from Config.Quests, the
-- same 3 all day even if they rejoin). Playing fills them in; a finished quest is claimed for coins.
-- Everything is checked here on the server: the client only ever asks to claim quest 1, 2 or 3.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Server = script.Parent
local PlayerData = require(Server.PlayerData)
local Remotes = require(Server.Remotes)

local Quests = {}

local COUNT = 3

local function today()
	return os.time() // 86400
end

local function questById(id)
	for _, quest in Config.Quests do
		if quest.Id == id then
			return quest
		end
	end
	return nil
end

-- Makes sure the player has today's quests (new ones every day). Returns their list.
function Quests.Ensure(player, data)
	local day = today()
	local saved = data.Quests
	if type(saved) ~= "table" or saved.Day ~= day or type(saved.List) ~= "table" or #saved.List ~= COUNT then
		local rng = Random.new(day * 7907 + player.UserId)
		local pool = table.clone(Config.Quests)
		local list = {}
		for _ = 1, math.min(COUNT, #pool) do
			local quest = table.remove(pool, rng:NextInteger(1, #pool))
			table.insert(list, { Id = quest.Id, Progress = 0, Claimed = false })
		end
		saved = { Day = day, List = list }
		data.Quests = saved
	end
	-- (drop quests that were removed from Config since)
	for i, entry in saved.List do
		if type(entry) ~= "table" or type(entry.Progress) ~= "number" or not questById(entry.Id) then
			saved.List[i] = { Id = Config.Quests[1].Id, Progress = 0, Claimed = false }
		end
	end
	return saved.List
end

-- What the player's screen shows: { { Text, Progress, Target, Coins, Done, Claimed } }, seconds until new ones
function Quests.Summary(player, data)
	local out = {}
	for _, entry in Quests.Ensure(player, data) do
		local quest = questById(entry.Id)
		table.insert(out, {
			Text = quest.Text,
			Progress = math.min(entry.Progress, quest.Target),
			Target = quest.Target,
			Coins = quest.Coins,
			Done = entry.Progress >= quest.Target,
			Claimed = entry.Claimed,
		})
	end
	return out, (today() + 1) * 86400 - os.time()
end

-- Does a finished game count for this quest?
local function counts(id, result)
	local online = result.Mode == "Duel" or result.Mode == "Teams" or result.Mode == "FFA"
	if id == "PlayOnline" then
		return online
	elseif id == "WinOnline" then
		return online and result.Won
	elseif id == "SolveDaily" then
		return result.Mode == "Daily" and result.Solved
	elseif id == "SolvePractice" then
		return result.Mode == "Practice" and result.Solved
	elseif id == "SolveAny" then
		return result.Solved
	elseif id == "SolveHard" then
		return result.Solved and result.Difficulty == "Hard"
	elseif id == "FewGuesses" then
		return result.Solved and result.Guesses <= 12
	end
	return false
end

-- A player finished a game: { Mode, Difficulty, Won, Solved, Guesses }
function Quests.Record(player, result)
	local data = PlayerData.Get(player)
	if not data then
		return
	end
	local finished = {}
	for _, entry in Quests.Ensure(player, data) do
		local quest = questById(entry.Id)
		if entry.Progress < quest.Target and counts(entry.Id, result) then
			entry.Progress += 1
			if entry.Progress >= quest.Target then
				table.insert(finished, quest)
			end
		end
	end
	for _, quest in finished do
		if player.Parent then
			Remotes.Toast:FireClient(player, "Quest done: " .. quest.Text .. "! Claim " .. quest.Coins .. " coins in Quests 📜", "gold")
		end
	end
end

-- Claim quest number `index` (1-3). Returns { Ok, Coins } or { Ok = false, Error }
function Quests.Claim(player, index)
	local data = PlayerData.Get(player)
	if not data or type(index) ~= "number" then
		return { Ok = false, Error = "Couldn't claim that." }
	end
	local entry = Quests.Ensure(player, data)[math.floor(index)]
	local quest = entry and questById(entry.Id)
	if not quest then
		return { Ok = false, Error = "Couldn't claim that." }
	end
	if entry.Claimed then
		return { Ok = false, Error = "You already claimed that one." }
	end
	if entry.Progress < quest.Target then
		return { Ok = false, Error = "Finish the quest first!" }
	end
	entry.Claimed = true
	PlayerData.AddCoins(player, quest.Coins)
	PlayerData.Send(player)
	return { Ok = true, Coins = quest.Coins }
end

return Quests
