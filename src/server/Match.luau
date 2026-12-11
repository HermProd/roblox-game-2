-- One round of MIDDLE WORD: Practice, the Daily Puzzle, a 1v1 Duel, 2v2 Teams or Free For All.
-- Every player in a match gets the same secret word and the same two starting words, but has their
-- own guesses, guess counter and starting words that move. The server checks every guess, works out
-- every distance, decides the winner and gives out rewards. Players only ever get told distances.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Server = script.Parent
local Dictionary = require(Server.Dictionary)
local Puzzle = require(Server.Puzzle)
local PlayerData = require(Server.PlayerData)
local Remotes = require(Server.Remotes)
local Bot = require(Server.Bot)

local Match = {}
Match.__index = Match

local active = {} -- [player] = the match they're in
local nextId = 0
local hooks = {} -- set by Main: OnWin(player, data), OnDaily(player, guesses, seconds), OnWinner(info), Lobby(player), OnGameOver(player, result)

function Match.SetHooks(newHooks)
	hooks = newHooks
end

-- Matchmaking uses this if a match failed to start, so nobody gets stuck "in a round" that doesn't exist
function Match.Forget(player)
	local match = active[player]
	if match then
		match.Ended = true
		active[player] = nil
	end
end

function Match.Of(player)
	return active[player]
end

local function word(index)
	return string.upper(Dictionary.WordAt(index))
end

local function isSolo(self)
	return self.Info.Solo == true
end

-- How close someone is, 0..1, from their best guess (shown to opponents; gives nothing away)
local function closeness(state)
	if state.Round.Solved then
		return 1
	end
	local best = state.Round.Best
	if not best then
		return 0
	end
	return math.clamp(1 - math.log(best + 1) / math.log(state.StartGap + 1), 0, 0.97)
end

local function publicState(state)
	return {
		UserId = state.UserId,
		Name = state.Name,
		Team = state.Team,
		Count = state.Round.Count,
		Solved = state.Round.Solved,
		Time = state.SolveTime,
		Progress = closeness(state),
		Gone = state.Gone,
		GaveUp = state.GaveUp,
	}
end

function Match:Broadcast(remote, ...)
	for _, state in self.States do
		if not state.Gone and state.Player.Parent then
			remote:FireClient(state.Player, ...)
		end
	end
end

function Match:SendProgress(state)
	local info = publicState(state)
	self:Broadcast(Remotes.Progress, self.Id, info)
	if self.Arena then
		self.Arena:Update(state.Player, info)
	end
end

-- options: { Difficulty, Seed, Teams = { [player] = 1 or 2 }, Arena, Daily = day number, Restore = { words } }
function Match.new(mode, players, options)
	options = options or {}
	nextId += 1
	local info = Config.Modes[mode]
	local seed = options.Seed or Random.new():NextInteger(1, 2 ^ 30)
	local puzzle = Puzzle.Generate(seed, options.Difficulty or "Normal")
	local self = setmetatable({
		Id = nextId,
		Mode = mode,
		Info = info,
		Puzzle = puzzle,
		States = {},
		Arena = options.Arena,
		Daily = options.Daily,
		Difficulty = options.Difficulty or "Normal",
		Ended = false,
		TimeLimit = info.TimeLimit,
		VsBot = false, -- a bot is playing (smaller rewards, no rating, no leaderboard)
	}, Match)

	local delay = self.Arena and Config.MatchStartDelay or 0
	self.StartClock = os.clock() + delay
	local startGap = math.min(puzzle.Answer - puzzle.Left, puzzle.Right - puzzle.Answer)
	for _, player in players do
		local state = {
			Player = player,
			UserId = player.UserId,
			Name = player.DisplayName,
			Team = options.Teams and options.Teams[player] or nil,
			Round = Puzzle.NewRound(puzzle),
			StartGap = startGap,
			LastGuess = 0,
			Gone = false,
			GaveUp = false,
			SolveTime = nil,
			Hints = 0, -- letters of the answer shown (Daily: bought with coins; Practice: free)
		}
		self.States[player] = state
		active[player] = self
		if Bot.Is(player) then
			self.VsBot = true
		end
	end

	-- Daily: carry on where they left off (if they left mid-puzzle), clock included
	local restored = {}
	if options.Restore and #players == 1 then
		local state = self.States[players[1]]
		for _, guess in options.Restore.Words or {} do
			local result = Puzzle.Guess(state.Round, guess)
			if result.Ok then
				table.insert(restored, { Word = result.Word, Distance = result.Distance })
			end
		end
		self.StartClock = os.clock() - math.max(0, os.time() - (options.Restore.StartedAt or os.time()))
		state.Hints = options.Restore.Hints or 0 -- (hints already paid for stay)
	end

	if self.Arena then
		self.Arena:Seat(players, options.Teams)
		self.Arena:SetMode(info.Name .. " · " .. self.Difficulty)
	end
	local roster = {}
	for _, state in self.States do
		table.insert(roster, { UserId = state.UserId, Name = state.Name, Team = state.Team })
	end
	for _, state in self.States do
		if Bot.Is(state.Player) then
			continue -- (bots have no screen)
		end
		Remotes.MatchStart:FireClient(state.Player, {
			Id = self.Id,
			Mode = mode,
			ModeName = info.Name,
			Difficulty = self.Difficulty,
			Daily = self.Daily,
			Left = word(state.Round.Left),
			Right = word(state.Round.Right),
			LeftDistance = math.abs(state.Round.Left - state.Round.Answer),
			RightDistance = math.abs(state.Round.Right - state.Round.Answer),
			Countdown = delay,
			TimeLimit = self.TimeLimit,
			Elapsed = math.max(0, os.clock() - self.StartClock),
			Players = roster,
			Team = state.Team,
			Log = restored,
			Count = state.Round.Count,
			Hint = self:HintPattern(state),
			HintCost = self:HintCost(),
		})
	end
	if self.Arena then
		for _, state in self.States do
			self.Arena:Update(state.Player, publicState(state))
		end
	end

	-- bots start "thinking" (they wait for the 3, 2, 1 like everyone else)
	for player in self.States do
		if Bot.Is(player) then
			task.spawn(Bot.Play, self, player)
		end
	end

	-- the clock
	if self.TimeLimit then
		task.spawn(function()
			while not self.Ended do
				task.wait(0.5)
				if not self.Ended and os.clock() - self.StartClock >= self.TimeLimit then
					self:Finish()
				end
			end
		end)
	end
	return self
end

-- Is anyone still able to change the result?
function Match:CheckEnd()
	if self.Ended then
		return
	end
	local stillPlaying, bestSolved = {}, math.huge
	for _, state in self.States do
		if state.Round.Solved then
			bestSolved = math.min(bestSolved, state.Round.Count)
		elseif not state.Gone and not state.GaveUp then
			table.insert(stillPlaying, state)
		end
	end
	if #stillPlaying == 0 then
		return self:Finish()
	end
	-- against a bot: once no real player is still playing or has solved, there's nobody left to play for
	if self.VsBot then
		local humanLeft = false
		for _, state in self.States do
			if not Bot.Is(state.Player) and (state.Round.Solved or (not state.Gone and not state.GaveUp)) then
				humanLeft = true
			end
		end
		if not humanLeft then
			return self:Finish()
		end
	end
	-- 1v1: once the other player can't beat the solver (even tying on guesses loses on time), it's over
	if self.Mode == "Duel" and bestSolved < math.huge then
		for _, state in stillPlaying do
			if state.Round.Count < bestSolved then
				return
			end
		end
		return self:Finish()
	end
	-- 1v1 where the other player left or gave up: the one left playing can still solve for rewards
end

function Match:Guess(player, text)
	local state = self.States[player]
	if not state or self.Ended then
		return { Ok = false, Error = "This round is over." }
	end
	if os.clock() < self.StartClock then
		return { Ok = false, Error = "Get ready..." }
	end
	if state.Round.Solved or state.GaveUp then
		return { Ok = false, Error = "You're done this round!" }
	end
	if os.clock() - state.LastGuess < 0.25 then
		return { Ok = false, Error = "Slow down a little!" }
	end
	state.LastGuess = os.clock()
	local result = Puzzle.Guess(state.Round, text)
	if not result.Ok then
		return result
	end
	if result.Solved then
		state.SolveTime = math.floor((os.clock() - self.StartClock) * 10) / 10
		if not isSolo(self) then
			self:Broadcast(Remotes.Toast, state.Name .. " solved it in " .. state.Round.Count .. " guesses!", "gold")
		end
	end
	-- Daily: remember the guesses so leaving and coming back doesn't reset them
	if self.Daily then
		local data = PlayerData.Get(player)
		if data then
			table.insert(self:DailyProgress(data).Words, result.Word)
		end
	end
	self:SendProgress(state)
	local reply = {
		Ok = true,
		Word = string.upper(result.Word),
		Distance = result.Distance,
		Replaced = result.Replaced,
		Left = word(state.Round.Left),
		Right = word(state.Round.Right),
		LeftDistance = math.abs(state.Round.Left - state.Round.Answer),
		RightDistance = math.abs(state.Round.Right - state.Round.Answer),
		Count = state.Round.Count,
		Solved = result.Solved,
		Time = state.SolveTime,
	}
	task.defer(function()
		if result.Solved and isSolo(self) then
			self:Finish()
		else
			self:CheckEnd()
		end
	end)
	return reply
end

-- The saved Daily progress (guesses and hints so far), created when first needed
function Match:DailyProgress(data)
	local record = PlayerData.DailyRecord(data, self.Difficulty)
	record.InProgress = record.InProgress or { Day = self.Daily, StartedAt = os.time() - math.floor(os.clock() - self.StartClock), Words = {}, Hints = 0 }
	return record.InProgress
end

-- What the player sees of the answer: "S _ _ _ _" after a hint, "_ _ _ _ _" on Easy (nil = nothing)
function Match:HintPattern(state)
	local showLength = (Config.Difficulty[self.Difficulty] or {}).ShowLength
	if state.Hints <= 0 and not showLength then
		return nil
	end
	local answer = word(self.Puzzle.Answer)
	local letters = {}
	for i = 1, #answer do
		letters[i] = i <= state.Hints and string.sub(answer, i, i) or "_"
	end
	return table.concat(letters, " ")
end

-- What a hint costs here: coins in the Daily Puzzle, free in Practice, and none in online matches.
function Match:HintCost()
	if self.Daily then
		return Config.HintCost
	elseif self.Mode == "Practice" then
		return 0
	end
	return nil
end

-- Get a hint (Daily: pay coins; Practice: free): see one more letter of the secret word. Never the whole word.
function Match:Hint(player)
	local state = self.States[player]
	local cost = self:HintCost()
	if not state or self.Ended or not cost then
		return { Ok = false, Error = "Hints are only for the Daily Puzzle and Practice." }
	end
	if state.Round.Solved or state.GaveUp then
		return { Ok = false, Error = "You're done this round!" }
	end
	if state.Hints >= #word(self.Puzzle.Answer) - 1 then
		return { Ok = false, Error = "No more hints: you've got every letter but the last!" }
	end
	local data = PlayerData.Get(player)
	if not data or data.Coins < cost then
		return { Ok = false, Error = "You need " .. cost .. " coins for a hint." }
	end
	state.Hints += 1
	if cost > 0 then
		data.Coins -= cost
		self:DailyProgress(data).Hints = state.Hints
		PlayerData.Send(player)
	end
	return { Ok = true, Hint = self:HintPattern(state), Hints = state.Hints, Coins = data.Coins }
end

function Match:GiveUp(player)
	local state = self.States[player]
	if not state or self.Ended or state.Round.Solved then
		return false
	end
	state.GaveUp = true
	self:SendProgress(state)
	if isSolo(self) then
		self:Finish()
	else
		self:CheckEnd()
	end
	return true
end

-- Records a finished multiplayer game in a player's stats. Returns coins, xp.
local function recordGame(self, state, won, place, solverRank, solverCount)
	local data = PlayerData.Get(state.Player)
	if not data then
		return 0, 0
	end
	local rewards = Config.Rewards
	local coins, xp
	data.Games += 1
	if won then
		data.Wins += 1
		data.WinStreak += 1
		data.BestStreak = math.max(data.BestStreak, data.WinStreak)
		data.WinGuesses += state.Round.Count
		coins, xp = rewards.Win.Coins, rewards.Win.XP
		if self.Mode == "FFA" then
			coins, xp = rewards.FFAFirst.Coins, rewards.FFAFirst.XP
		end
		coins += math.min(data.WinStreak * rewards.StreakBonusPerWin, rewards.StreakBonusMax)
	else
		data.Losses += 1
		data.WinStreak = 0
		if state.Round.Solved then
			coins, xp = rewards.Loss.Coins, rewards.Loss.XP
			if self.Mode == "FFA" and solverRank and solverCount > 1 then
				-- FFA pays by placement among the solvers
				local share = (solverCount - solverRank) / (solverCount - 1)
				coins = math.floor(rewards.Loss.Coins + (rewards.FFAFirst.Coins - rewards.Loss.Coins) * share * 0.6)
				xp = math.floor(rewards.Loss.XP + (rewards.FFAFirst.XP - rewards.Loss.XP) * share * 0.6)
			end
		else
			coins, xp = rewards.Unsolved.Coins, rewards.Unsolved.XP
		end
	end
	if state.Round.Solved then
		data.Solves += 1
		if data.BestGuesses == 0 or state.Round.Count < data.BestGuesses then
			data.BestGuesses = state.Round.Count
		end
	end
	if self.VsBot then
		-- (bot games pay less and don't count on the Wins leaderboard, so bots can't be farmed)
		coins = math.floor(coins * Config.Bot.RewardScale + 0.5)
		xp = math.floor(xp * Config.Bot.RewardScale + 0.5)
	end
	coins = PlayerData.AddEarnedCoins(state.Player, coins)
	PlayerData.AddXP(state.Player, xp)
	if won and hooks.OnWin and not self.VsBot then
		task.spawn(hooks.OnWin, state.Player, data)
	end
	return coins, xp
end

-- Ranked rating change for a 1v1 (Elo). Returns { [state] = change }
local function rate(winner, loser)
	local a, b = PlayerData.Get(winner.Player), PlayerData.Get(loser.Player)
	if not a or not b then
		return {}
	end
	local expected = 1 / (1 + 10 ^ ((b.Rating - a.Rating) / 400))
	local change = math.max(1, math.floor(Config.RatingK * (1 - expected) + 0.5))
	a.Rating += change
	b.Rating = math.max(0, b.Rating - change)
	return { [winner] = change, [loser] = -change }
end

-- Fewest guesses wins; ties go to the faster time. Players who didn't solve come after, closest first.
local function sortStandings(states)
	table.sort(states, function(a, b)
		if a.Round.Solved ~= b.Round.Solved then
			return a.Round.Solved
		end
		if a.Round.Solved then
			if a.Round.Count ~= b.Round.Count then
				return a.Round.Count < b.Round.Count
			end
			return (a.SolveTime or math.huge) < (b.SolveTime or math.huge)
		end
		if a.Gone ~= b.Gone then
			return b.Gone
		end
		return (a.Round.Best or math.huge) < (b.Round.Best or math.huge)
	end)
end

function Match:Finish()
	if self.Ended then
		return
	end
	self.Ended = true
	local answer = word(self.Puzzle.Answer)
	local standings = {}
	for _, state in self.States do
		table.insert(standings, state)
	end
	sortStandings(standings)

	local results = {} -- [state] = { Won, Coins, XP, RatingChange }
	for _, state in standings do
		results[state] = { Won = false, Coins = 0, XP = 0 }
	end
	local winnerName, teamWon = nil, nil

	if self.Mode == "Practice" then
		local state = standings[1]
		local data = PlayerData.Get(state.Player)
		if data and state.Round.Solved then
			data.Solves += 1
			local day = Puzzle.Today()
			if data.Practice.Day ~= day then
				data.Practice.Day, data.Practice.Rewarded = day, 0
			end
			if data.Practice.Rewarded < Config.Rewards.PracticeDailyCap then
				data.Practice.Rewarded += 1
				results[state].Coins, results[state].XP = Config.Rewards.Practice.Coins, Config.Rewards.Practice.XP
				results[state].Coins = PlayerData.AddEarnedCoins(state.Player, results[state].Coins)
				PlayerData.AddXP(state.Player, results[state].XP)
			end
		end
		results[state].Won = state.Round.Solved
	elseif self.Mode == "Daily" then
		local state = standings[1]
		local data = PlayerData.Get(state.Player)
		if data then
			local day = self.Daily
			local record = PlayerData.DailyRecord(data, self.Difficulty)
			local log = {}
			for _, entry in state.Round.Log do
				table.insert(log, entry.Distance)
			end
			record.InProgress = nil
			record.Today = { Day = day, Solved = state.Round.Solved, Guesses = state.Round.Count, Time = state.SolveTime or 0, Distances = log, Hints = state.Hints }
			if state.Round.Solved then
				data.Solves += 1
				record.Wins += 1
				record.Streak = (record.LastDay == day - 1) and record.Streak + 1 or 1
				record.LastDay = day
				if record.Best == 0 or state.Round.Count < record.Best then
					record.Best = state.Round.Count
				end
				local rewards = Config.Rewards
				local coins = rewards.Daily.Coins + math.min((record.Streak - 1) * rewards.DailyStreakBonusPerDay, rewards.DailyStreakBonusMax)
				coins = PlayerData.AddEarnedCoins(state.Player, coins)
				results[state].Coins, results[state].XP = coins, rewards.Daily.XP
				PlayerData.AddXP(state.Player, rewards.Daily.XP)
				if hooks.OnDaily then
					task.spawn(hooks.OnDaily, state.Player, state.Round.Count, state.SolveTime or 0, self.Difficulty)
				end
			else
				record.Streak = 0
			end
		end
		results[state].Won = state.Round.Solved
	elseif self.Mode == "Teams" then
		-- each team's score = its players' guesses added up (someone who didn't solve counts as a lot)
		local score, time = { 0, 0 }, { 0, 0 }
		local anySolved = { false, false }
		for _, state in standings do
			local team = state.Team or 1
			if state.Round.Solved then
				score[team] += state.Round.Count
				time[team] += state.SolveTime or 0
				anySolved[team] = true
			else
				score[team] += math.max(state.Round.Count, Config.UnsolvedGuessPenalty) + 5
				time[team] += self.TimeLimit or 0
			end
		end
		if anySolved[1] or anySolved[2] then
			if score[1] ~= score[2] then
				teamWon = score[1] < score[2] and 1 or 2
			else
				teamWon = time[1] <= time[2] and 1 or 2
			end
		end
		for _, state in standings do
			results[state].Won = teamWon ~= nil and state.Team == teamWon
		end
	else -- Duel and FFA
		local first = standings[1]
		if first and first.Round.Solved then
			results[first].Won = true
			winnerName = first.Name
		end
	end

	-- multiplayer: stats, coins, XP, rating (players who left were already counted as a loss)
	local ratingChange = {}
	if not isSolo(self) then
		local solverCount, solverRank = 0, {}
		for _, state in standings do
			if state.Round.Solved then
				solverCount += 1
				solverRank[state] = solverCount
			end
		end
		if self.Info.Ranked and #standings == 2 and not self.VsBot then
			local a, b = standings[1], standings[2]
			if results[a].Won then
				ratingChange = rate(a, b)
			elseif results[b].Won then
				ratingChange = rate(b, a)
			end
		end
		for _, state in standings do
			if not state.Gone then
				local coins, xp = recordGame(self, state, results[state].Won, nil, solverRank[state], solverCount)
				results[state].Coins, results[state].XP = coins, xp
			end
		end
		if hooks.OnWinner and not self.VsBot then
			local winners = {}
			for _, state in standings do
				if results[state].Won then
					table.insert(winners, { UserId = state.UserId, Name = state.Name, Guesses = state.Round.Count })
				end
			end
			if #winners > 0 then
				task.spawn(hooks.OnWinner, { Mode = self.Info.Name, Winners = winners })
			end
		end
	end

	-- results screen
	local list = {}
	for place, state in standings do
		local entry = publicState(state)
		entry.Place = place
		entry.Won = results[state].Won
		entry.Coins = results[state].Coins
		table.insert(list, entry)
	end
	for _, state in standings do
		local data = PlayerData.Get(state.Player)
		if not state.Gone and state.Player.Parent then
			local mine = results[state]
			if hooks.OnGameOver then
				hooks.OnGameOver(state.Player, { Mode = self.Mode, Difficulty = self.Difficulty, Won = mine.Won, Solved = state.Round.Solved, Guesses = state.Round.Count })
			end
			local share = nil
			if self.Daily then
				share = data and PlayerData.DailyRecord(data, self.Difficulty).Today
			end
			Remotes.MatchEnd:FireClient(state.Player, {
				Id = self.Id,
				Mode = self.Mode,
				ModeName = self.Info.Name,
				Answer = answer,
				Results = list,
				Won = mine.Won,
				Solved = state.Round.Solved,
				Guesses = state.Round.Count,
				Time = state.SolveTime,
				Coins = mine.Coins,
				XP = mine.XP,
				RatingChange = ratingChange[state],
				Rating = data and data.Rating,
				WinStreak = data and data.WinStreak,
				WinnerName = winnerName,
				TeamWon = teamWon,
				Team = state.Team,
				Daily = self.Daily,
				DailyStreak = data and self.Daily and PlayerData.DailyRecord(data, self.Difficulty).Streak,
				Difficulty = self.Difficulty,
				Share = share,
				Solo = isSolo(self),
				ResultsTime = isSolo(self) and 0 or Config.ResultsTime,
			})
			PlayerData.Send(state.Player)
		end
	end

	-- back to the lobby after the results
	local function release()
		for _, state in self.States do
			if active[state.Player] == self then
				active[state.Player] = nil
			end
		end
		if self.Arena then
			local arena = self.Arena
			self.Arena = nil
			arena:Release()
			if hooks.Lobby then
				for _, state in self.States do
					if not state.Gone and state.Player.Parent then
						hooks.Lobby(state.Player)
					end
				end
			end
		end
	end
	if isSolo(self) then
		release()
	else
		task.delay(Config.ResultsTime, release)
	end
end

-- A player left the game mid-round
function Match:PlayerLeft(player)
	local state = self.States[player]
	if not state or self.Ended then
		return
	end
	state.Gone = true
	if not isSolo(self) and not state.Round.Solved then
		-- leaving a match counts as a loss
		local data = PlayerData.Get(player)
		if data then
			data.Games += 1
			data.Losses += 1
			data.WinStreak = 0
		end
	end
	if self.Arena then
		self.Arena:Update(player, publicState(state))
	end
	self:Broadcast(Remotes.Progress, self.Id, publicState(state))
	if isSolo(self) then
		self.Ended = true -- (the Daily keeps their guesses so far; nothing else to do)
		active[player] = nil
	else
		self:CheckEnd()
	end
	active[player] = nil
end

return Match
