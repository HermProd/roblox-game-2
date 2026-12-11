-- Loads and saves each player's progress: coins, XP and level, match stats, ranked rating,
-- Daily Puzzle record, login streak, chair skins. Only the server changes any of it.
local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Crates = require(ReplicatedStorage.Shared.Crates)
local Remotes = require(script.Parent.Remotes)

local PlayerData = {}

local store = nil
pcall(function()
	store = DataStoreService:GetDataStore(Config.SaveKey)
end)

local profiles = {} -- [player] = data
local questSummary = nil -- set by Main (Quests.Summary): what goes on the Quests screen

function PlayerData.SetQuestSummary(fn)
	questSummary = fn
end
local canSave = {} -- [player] = true once their save loaded fine (never overwrite a save we couldn't read)
local warned = false

local function today()
	return os.time() // 86400
end

local function newData()
	return {
		Coins = Config.StartingCoins,
		XP = 0, -- XP into the current level
		Level = 1,
		Wins = 0,
		Losses = 0,
		Games = 0,
		WinStreak = 0,
		BestStreak = 0,
		WinGuesses = 0, -- total guesses in all your wins (for the average)
		BestGuesses = 0, -- fewest guesses you've ever solved a match puzzle in (0 = none yet)
		Solves = 0, -- every puzzle you've solved, all modes
		Rating = Config.StartRating,
		Daily = { LastDay = -1, Streak = 0, Best = 0, Wins = 0, Today = nil, InProgress = nil }, -- the Easy Daily
		DailyHard = { LastDay = -1, Streak = 0, Best = 0, Wins = 0, Today = nil, InProgress = nil }, -- the Hard Daily
		Login = { LastDay = -1, Streak = 0, Claimed = -1 },
		Practice = { Day = -1, Rewarded = 0 },
		Inventory = {}, -- chair skins owned: { [skinId] = true }
		Equipped = { Chair = Crates.Default },
		TutorialDone = false, -- the first-time arrow to the Daily Puzzle booth
		Quests = { Day = -1, List = {} }, -- today's daily quests (see Quests.luau)
		WeeklyPrize = -1, -- the last week whose weekly-board prize they got
		Receipts = {}, -- the last Robux purchase IDs we gave coins for (so a purchase never pays twice)
	}
end

-- Fills in anything missing or broken (old saves, bad data)
local function normalize(data)
	local fresh = newData()
	if type(data) ~= "table" then
		return fresh
	end
	if data.TutorialDone == nil then
		data.TutorialDone = (tonumber(data.Solves) or 0) > 0 or (tonumber(data.Games) or 0) > 0 -- (old saves: players who already played skip it)
	end
	for key, value in fresh do
		if type(data[key]) ~= type(value) then
			data[key] = value
		end
	end
	for _, key in { "Daily", "DailyHard", "Login", "Practice" } do
		for k, v in fresh[key] do
			if type(data[key][k]) ~= type(v) and v ~= nil then
				data[key][k] = v
			end
		end
	end
	-- chair skins: only real skins, and the equipped one must be owned
	for id in data.Inventory do
		if type(id) ~= "string" or not Crates.Skins[id] then
			data.Inventory[id] = nil
		end
	end
	local chair = data.Equipped.Chair
	if type(chair) ~= "string" or not Crates.Skins[chair] or (chair ~= Crates.Default and not data.Inventory[chair]) then
		data.Equipped.Chair = Crates.Default
	end
	for i = #data.Receipts, 1, -1 do
		if type(data.Receipts[i]) ~= "string" then
			table.remove(data.Receipts, i)
		end
	end
	data.Level = math.max(1, math.floor(data.Level))
	data.Coins = math.max(0, math.floor(data.Coins))
	return data
end

local function save(player)
	local data = profiles[player]
	if not data or not canSave[player] or not store then
		return false
	end
	local ok, err = pcall(function()
		store:UpdateAsync("u_" .. player.UserId, function()
			return data
		end)
	end)
	if not ok then
		warn("[Middle Word] Could not save " .. player.Name .. ": " .. tostring(err))
	end
	return ok
end

function PlayerData.Load(player)
	local data, loadedOk = nil, false
	if store then
		local ok, result = pcall(function()
			return store:GetAsync("u_" .. player.UserId)
		end)
		if ok then
			data, loadedOk = result, true
		end
	end
	if not loadedOk and not warned then
		warned = true
		warn("[Middle Word] Saving is OFF (Studio without API access). Turn on Game Settings > Security > Enable Studio Access to API Services.")
	end
	if not player.Parent then
		return
	end
	profiles[player] = normalize(data)
	canSave[player] = loadedOk
	PlayerData.Send(player)
end

function PlayerData.Get(player)
	return profiles[player]
end

function PlayerData.WaitFor(player)
	local waited = 0
	while not profiles[player] and player.Parent and waited < 20 do
		waited += task.wait(0.2)
	end
	return profiles[player]
end

function PlayerData.Save(player)
	return save(player)
end

-- False when this player's save couldn't be read (or saving is off in Studio), so nothing of theirs gets saved
function PlayerData.CanSave(player)
	return canSave[player] == true and store ~= nil
end

function PlayerData.SaveAndRelease(player)
	save(player)
	profiles[player] = nil
	canSave[player] = nil
end

function PlayerData.SaveAll()
	local pending = 0
	for player in profiles do
		pending += 1
		task.spawn(function()
			save(player)
			pending -= 1
		end)
	end
	local started = os.clock()
	while pending > 0 and os.clock() - started < 25 do
		task.wait(0.1)
	end
end

-- The Easy Daily record lives in data.Daily (from before there was a Hard one), the Hard one in data.DailyHard
function PlayerData.DailyRecord(data, difficulty)
	return difficulty == "Hard" and data.DailyHard or data.Daily
end

function PlayerData.DailySummary(data, difficulty, day)
	local record = PlayerData.DailyRecord(data, difficulty)
	local done = record.Today ~= nil and record.Today.Day == day
	return {
		Streak = (record.LastDay >= day - 1) and record.Streak or 0,
		Best = record.Best,
		Wins = record.Wins,
		Done = done,
		Today = done and record.Today or nil,
	}
end

function PlayerData.Title(data)
	return Config.TitleForLevel(data.Level)
end

-- What the player's own screen shows (never anything secret)
function PlayerData.Send(player)
	local data = profiles[player]
	if not data then
		return
	end
	local day = today()
	local wins = data.Wins
	local quests, questsReset = nil, nil
	if questSummary then
		quests, questsReset = questSummary(player, data)
	end
	Remotes.Profile:FireClient(player, {
		Coins = data.Coins,
		Level = data.Level,
		XP = data.XP,
		XPNeeded = Config.XPForLevel(data.Level),
		Title = PlayerData.Title(data),
		Wins = wins,
		Losses = data.Losses,
		Games = data.Games,
		WinStreak = data.WinStreak,
		BestStreak = data.BestStreak,
		AverageGuesses = wins > 0 and math.floor(data.WinGuesses / wins * 10 + 0.5) / 10 or 0,
		BestGuesses = data.BestGuesses,
		Solves = data.Solves,
		Rating = data.Rating,
		Dailies = {
			Easy = PlayerData.DailySummary(data, "Easy", day),
			Hard = PlayerData.DailySummary(data, "Hard", day),
		},
		LoginStreak = data.Login.Streak,
		CanClaimLogin = data.Login.Claimed ~= day,
		-- which day of the 7-day calendar the next gift is (and the one claimed today)
		LoginDay = data.Login.Claimed == day and data.Login.Streak or (data.Login.LastDay == day - 1 and data.Login.Streak + 1 or 1),
		TutorialDone = data.TutorialDone,
		Skins = data.Inventory,
		ChairSkin = data.Equipped.Chair,
		Quests = quests,
		QuestsReset = questsReset,
	})
	-- what other players see over your head
	player:SetAttribute("Level", data.Level)
	player:SetAttribute("Title", PlayerData.Title(data))
	player:SetAttribute("Wins", data.Wins)
	player:SetAttribute("ChairSkin", data.Equipped.Chair) -- (the lobby chairs read this when you sit down)
end

function PlayerData.FinishTutorial(player)
	local data = profiles[player]
	if data and not data.TutorialDone then
		data.TutorialDone = true
		PlayerData.Send(player)
	end
end

function PlayerData.AddCoins(player, amount)
	local data = profiles[player]
	if not data then
		return
	end
	data.Coins = math.max(0, data.Coins + math.floor(amount))
end

-- Coins won by playing (matches, the Daily, practice): doubled for owners of the 2x Coins pass.
-- Returns how many coins they actually got. (The DoubleCoins attribute is only ever set by the server.)
function PlayerData.AddEarnedCoins(player, amount)
	amount = math.floor(amount)
	if player:GetAttribute("DoubleCoins") == true then
		amount *= 2
	end
	PlayerData.AddCoins(player, amount)
	return amount
end

-- Adds XP and handles level ups. Returns how many levels were gained.
function PlayerData.AddXP(player, amount)
	local data = profiles[player]
	if not data then
		return 0
	end
	data.XP += math.floor(amount)
	local gained = 0
	while data.XP >= Config.XPForLevel(data.Level) do
		data.XP -= Config.XPForLevel(data.Level)
		data.Level += 1
		gained += 1
	end
	if gained > 0 then
		Remotes.Announce:FireClient(player, "LEVEL UP!", "Level " .. data.Level .. "  ·  " .. PlayerData.Title(data))
	end
	return gained
end

-- Daily login reward: once per UTC day, bigger for every day in a row
function PlayerData.ClaimLogin(player)
	local data = profiles[player]
	local day = today()
	if not data or data.Login.Claimed == day then
		return false, 0
	end
	if data.Login.LastDay == day - 1 then
		data.Login.Streak += 1
	else
		data.Login.Streak = 1
	end
	data.Login.LastDay = day
	data.Login.Claimed = day
	local coins = Config.LoginRewards[math.min(data.Login.Streak, #Config.LoginRewards)]
	if player:GetAttribute("VIP") == true then
		coins *= 2 -- (VIP pass)
	end
	PlayerData.AddCoins(player, coins)
	PlayerData.Send(player)
	return true, coins
end

return PlayerData
