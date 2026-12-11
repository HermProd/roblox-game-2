-- MIDDLE WORD server: starts everything and handles every request from players' games.
-- Players can only ASK for things (guess this word, join that queue); the server decides.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Server = script.Parent
local Dictionary = require(Server.Dictionary)
local Puzzle = require(Server.Puzzle)
local PlayerData = require(Server.PlayerData)
local Remotes = require(Server.Remotes)
local Match = require(Server.Match)
local Matchmaking = require(Server.Matchmaking)
local Lobby = require(Server.Lobby)
local Leaderboards = require(Server.Leaderboards)
local Quests = require(Server.Quests)
local Reminders = require(Server.Reminders)
PlayerData.SetQuestSummary(Quests.Summary)
local Shop = require(Server.Shop)
local Purchases = require(Server.Purchases)
local Crates = require(ReplicatedStorage.Shared.Crates)

Dictionary.Load() -- (so the first guess of the day isn't slow)

local function toast(player, text, kind)
	Remotes.Toast:FireClient(player, text, kind)
end

local function busy(player)
	if Match.Of(player) then
		return "Finish your current round first!"
	end
	return nil
end

local function startPractice(player, difficulty)
	if not Config.Difficulty[difficulty] then
		difficulty = "Normal"
	end
	local reason = busy(player)
	if reason then
		return { Ok = false, Error = reason }
	end
	Matchmaking.Leave(player)
	Match.new("Practice", { player }, { Difficulty = difficulty })
	return { Ok = true }
end

local function startDaily(player, difficulty)
	if difficulty ~= "Hard" then
		difficulty = "Easy"
	end
	local data = PlayerData.Get(player)
	if not data then
		return { Ok = false, Error = "Still loading your data..." }
	end
	local day = Puzzle.Today()
	local record = PlayerData.DailyRecord(data, difficulty)
	if record.Today and record.Today.Day == day then
		return { Ok = false, Error = "You've already played today's " .. difficulty .. " Daily! A new one comes at midnight UTC." }
	end
	local reason = busy(player)
	if reason then
		return { Ok = false, Error = reason }
	end
	Matchmaking.Leave(player)
	local restore = nil
	if record.InProgress and record.InProgress.Day == day then
		restore = record.InProgress
	else
		record.InProgress = nil
	end
	Match.new("Daily", { player }, { Seed = Puzzle.DailySeed(day, difficulty), Difficulty = difficulty, Daily = day, Restore = restore })
	PlayerData.FinishTutorial(player)
	return { Ok = true }
end

local function claimLogin(player)
	local ok, coins = PlayerData.ClaimLogin(player)
	if ok then
		local data = PlayerData.Get(player)
		Remotes.Announce:FireClient(player, "DAILY REWARD!", "+" .. coins .. " coins  ·  Day " .. data.Login.Streak .. " streak")
		return { Ok = true, Coins = coins }
	end
	toast(player, "You already claimed today's reward. Come back tomorrow!", "info")
	return { Ok = false }
end

-- Every request from a player goes through here
local actions = {}
actions.Guess = function(player, text)
	local match = Match.Of(player)
	if not match then
		return { Ok = false, Error = "You're not in a round." }
	end
	return match:Guess(player, text)
end
actions.Hint = function(player)
	local match = Match.Of(player)
	if not match then
		return { Ok = false, Error = "You're not in a round." }
	end
	return match:Hint(player)
end
actions.GiveUp = function(player)
	local match = Match.Of(player)
	return { Ok = match ~= nil and match:GiveUp(player) }
end
actions.Queue = function(player, mode, difficulty)
	local ok, err = Matchmaking.Join(player, mode, difficulty)
	return { Ok = ok, Error = err }
end
actions.LeaveQueue = function(player)
	Matchmaking.Leave(player)
	Lobby.Unseat(player.Character) -- (get up from the table chair too)
	return { Ok = true }
end
actions.BuyCrate = Shop.BuyCrate
actions.ClaimQuest = Quests.Claim

-- ===== Admin tools (only for admins; checked here on the server every time) =====
local function isAdmin(player)
	if table.find(Config.Admins, player.UserId) or RunService:IsStudio() then
		return true
	end
	if game.CreatorType == Enum.CreatorType.User then
		return player.UserId == game.CreatorId
	end
	local ok, rank = pcall(player.GetRankInGroup, player, game.CreatorId)
	return ok and rank == 255 -- (a group game: the group's owner)
end
local function adminTarget(admin, userId)
	if not isAdmin(admin) then
		return nil, "Admins only."
	end
	local target = Players:GetPlayerByUserId(tonumber(userId) or 0)
	if not target or not PlayerData.Get(target) then
		return nil, "That player isn't in this server."
	end
	return target
end
actions.AdminPlayers = function(admin)
	if not isAdmin(admin) then
		return { Ok = false, Error = "Admins only." }
	end
	local list = {}
	for _, p in Players:GetPlayers() do
		local data = PlayerData.Get(p)
		table.insert(list, { UserId = p.UserId, Name = p.Name, DisplayName = p.DisplayName, Coins = data and data.Coins or 0 })
	end
	return { Ok = true, Players = list }
end
actions.AdminGiveCoins = function(admin, userId, amount)
	local target, err = adminTarget(admin, userId)
	if not target then
		return { Ok = false, Error = err }
	end
	amount = math.floor(tonumber(amount) or 0)
	if amount == 0 or math.abs(amount) > 10000000 then
		return { Ok = false, Error = "Pick an amount between -10,000,000 and 10,000,000." }
	end
	local data = PlayerData.Get(target)
	data.Coins = math.max(0, data.Coins + amount)
	PlayerData.Send(target)
	print("[Middle Word] admin " .. admin.Name .. " gave " .. amount .. " coins to " .. target.Name)
	if target ~= admin then
		toast(target, (amount > 0 and ("An admin gave you " .. amount .. " coins!") or ("An admin took " .. -amount .. " coins.")), "good")
	end
	return { Ok = true, Coins = data.Coins }
end
actions.AdminGiveSkin = function(admin, userId, skinId)
	local target, err = adminTarget(admin, userId)
	if not target then
		return { Ok = false, Error = err }
	end
	local data = PlayerData.Get(target)
	local given = 0
	if skinId == "ALL" then
		for id in Crates.Skins do
			if id ~= Crates.Default and not data.Inventory[id] then
				data.Inventory[id] = true
				given += 1
			end
		end
	elseif type(skinId) == "string" and Crates.Skins[skinId] and skinId ~= Crates.Default then
		if not data.Inventory[skinId] then
			data.Inventory[skinId] = true
			given = 1
		end
	else
		return { Ok = false, Error = "That skin doesn't exist." }
	end
	PlayerData.Send(target)
	print("[Middle Word] admin " .. admin.Name .. " gave " .. tostring(skinId) .. " to " .. target.Name)
	if target ~= admin and given > 0 then
		toast(target, "An admin gave you " .. (skinId == "ALL" and "every chair skin" or ("the " .. Crates.Skins[skinId].Name .. " chair")) .. "! Check your ITEMS.", "good")
	end
	return { Ok = true, Given = given }
end
actions.EquipSkin = Shop.Equip
actions.Practice = startPractice
actions.Daily = startDaily
actions.ClaimLogin = claimLogin
actions.SkipTutorial = function(player)
	PlayerData.FinishTutorial(player)
	return { Ok = true }
end
actions.Profile = function(player)
	PlayerData.Send(player)
	return { Ok = true }
end

local lastRequests = {} -- [player] = { count, windowStart } (simple spam limit)
Remotes.Request.OnServerInvoke = function(player, action, ...)
	local now = os.clock()
	local window = lastRequests[player]
	if not window or now - window[2] > 1 then
		window = { 0, now }
		lastRequests[player] = window
	end
	window[1] += 1
	if window[1] > 12 then
		return { Ok = false, Error = "Slow down a little!" }
	end
	local handler = type(action) == "string" and actions[action]
	if not handler or not PlayerData.Get(player) then
		return { Ok = false, Error = "Not ready yet." }
	end
	local ok, result = pcall(handler, player, ...)
	if not ok then
		warn("[Middle Word] " .. tostring(action) .. " failed:", result)
		return { Ok = false, Error = "Something went wrong, try again." }
	end
	return result
end

-- Name, level and title over everyone's head
local function nameplate(player, character)
	local head = character:WaitForChild("Head", 10)
	local humanoid = character:WaitForChild("Humanoid", 10)
	if not head or not humanoid then
		return
	end
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	local gui = Instance.new("BillboardGui")
	gui.Name = "Nameplate"
	gui.Size = UDim2.fromOffset(220, 56)
	gui.StudsOffset = Vector3.new(0, 2.6, 0)
	gui.MaxDistance = 90
	gui.Parent = head
	local function line(y, height, color)
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency = 1
		l.Size = UDim2.new(1, 0, height, 0)
		l.Position = UDim2.fromScale(0, y)
		l.Font = Enum.Font.FredokaOne
		l.TextScaled = true
		l.TextColor3 = color
		local stroke = Instance.new("UIStroke")
		stroke.Thickness = 2
		stroke.Color = Color3.fromRGB(35, 30, 55)
		stroke.Parent = l
		l.Parent = gui
		return l
	end
	local name = line(0, 0.55, Color3.new(1, 1, 1))
	local info = line(0.56, 0.42, Color3.fromRGB(255, 215, 80))
	local function update()
		local vip = player:GetAttribute("VIP") == true
		name.Text = vip and ("[VIP] " .. player.DisplayName) or player.DisplayName
		name.TextColor3 = vip and Color3.fromRGB(120, 235, 255) or Color3.new(1, 1, 1)
		local level = player:GetAttribute("Level")
		info.Text = level and ("Lv " .. level .. "  ·  " .. (player:GetAttribute("Title") or "")) or ""
	end
	update()
	player:GetAttributeChangedSignal("Level"):Connect(update)
	player:GetAttributeChangedSignal("Title"):Connect(update)
	player:GetAttributeChangedSignal("VIP"):Connect(update)
end

local function onPlayerAdded(player)
	player:SetAttribute("IsAdmin", isAdmin(player)) -- (shows the ADMIN button; the server still checks every admin action)
	player.CharacterAdded:Connect(function(character)
		task.spawn(nameplate, player, character)
	end)
	if player.Character then
		task.spawn(nameplate, player, player.Character)
	end
	Purchases.CheckPasses(player) -- (2x Coins / VIP: asks Roblox, turns them on once their data loads)
	task.spawn(Reminders.PlayerJoined, player) -- (they're back: cancel any streak reminder)
	PlayerData.Load(player)
	-- top 3 on last week's Wins board: pay their prize (once)
	local data = PlayerData.Get(player)
	if data then
		local place, week = Leaderboards.LastWeekPlace(player.UserId)
		if place and week and data.WeeklyPrize ~= week and player.Parent then
			data.WeeklyPrize = week
			local coins = Config.WeeklyPrizes[place] or 0
			PlayerData.AddCoins(player, coins)
			PlayerData.Send(player)
			local places = { "1ST", "2ND", "3RD" }
			Remotes.Announce:FireClient(player, "YOU FINISHED " .. places[place] .. " LAST WEEK!", "+" .. coins .. " coins for the weekly Wins board 🏆")
		end
	end
end

Lobby.Build({
	-- the Daily Puzzle and Practice booths: each window starts that game straight away
	Play = function(player, mode, difficulty)
		local result = (mode == "Daily" and startDaily or startPractice)(player, difficulty)
		if not result.Ok then
			toast(player, result.Error or "Couldn't start.", "error")
		end
	end,
	ClaimLogin = claimLogin,
	-- the matchmaking tables: sitting in a chair queues you for that table, standing up leaves.
	-- side = 1 (blue chair) or 2 (red chair) at the 2v2 tables, so you play for that team.
	Sit = function(player, mode, difficulty, tableId, side)
		if Match.Of(player) then
			return
		end
		local ok, err = Matchmaking.Join(player, mode, difficulty, tableId, side)
		if ok then
			toast(player, "Queued for " .. Config.Modes[mode].Name .. " (" .. difficulty .. ")! Stay seated...", "good")
		else
			toast(player, err or "Couldn't join.", "error")
		end
	end,
	Stand = function(player, mode, difficulty, tableId)
		if Matchmaking.QueuedIn(player) == Matchmaking.Key(mode, difficulty, tableId) then
			Matchmaking.Leave(player)
			toast(player, "You got up, so you left the queue.", "info")
		end
	end,
	QueueStatus = Matchmaking.Status,
})

Shop.OnEquip(Lobby.RefreshSkin)

Match.SetHooks({
	OnWin = Leaderboards.RecordWin,
	OnDaily = Leaderboards.RecordDaily,
	OnWinner = function(info)
		local winner = info.Winners[1]
		local names = {}
		for _, w in info.Winners do
			table.insert(names, w.Name)
		end
		for _, player in Players:GetPlayers() do
			toast(player, table.concat(names, " & ") .. " won " .. info.Mode .. " in " .. winner.Guesses .. " guesses!", "gold")
		end
	end,
	Lobby = Lobby.SendToLobby,
	OnGameOver = Quests.Record,
})

Matchmaking.Start()
Purchases.Start()
Reminders.Start()
Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end
Players.PlayerRemoving:Connect(function(player)
	Matchmaking.Leave(player)
	local match = Match.Of(player)
	if match then
		match:PlayerLeft(player) -- (counts as a loss in a match; the Daily keeps their guesses)
	end
	lastRequests[player] = nil
	task.spawn(Reminders.PlayerLeft, player) -- (Daily streak reminder for later, if they have a streak)
	PlayerData.SaveAndRelease(player)
end)
game:BindToClose(PlayerData.SaveAll)

-- autosave every 2 minutes
task.spawn(function()
	while true do
		task.wait(120)
		for _, player in Players:GetPlayers() do
			task.spawn(PlayerData.Save, player)
		end
	end
end)

print(Config.GameName .. ": server started")
