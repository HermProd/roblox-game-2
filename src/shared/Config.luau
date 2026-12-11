-- MIDDLE WORD settings. Both the server and players' screens read this. Change numbers here to tune the game.
local Config = {
	GameName = "MIDDLE WORD",
	SaveKey = "MiddleWord_v1", -- DataStore name (change it to wipe everyone's progress)
	-- Classic stud texture (the image uploaded for Roll a Rock; works in your other games too)
	StudTexture = "rbxassetid://104937861276089",
	UseStuds = false, -- the stud look is off (smooth, bright low-poly style); true brings the studs back
	-- How wide one stud bump is on floors and blocks (smaller = finer pattern). Was 4, now a third of that.
	StudSize = 4 / 3,

	-- Puzzle difficulty. Pool = which secret words can come up (Easy = only the most common everyday words,
	-- Hard = rarer words too). Min/Max = how far (in dictionary words) each starting word is from the answer.
	Difficulty = {
		-- Easy: short everyday secret words (4-6 letters), close starting words, and you see how many letters it has
		Easy = { Pool = "Easy", Min = 80, Max = 400, MaxLetters = 6, ShowLength = true },
		Normal = { Pool = "Normal", Min = 1000, Max = 6000 },
		Hard = { Pool = "Hard", Min = 4000, Max = 20000 },
	},
	-- Difficulties you can pick for each mode (Practice has all three; the Daily and online modes have Easy and Hard).
	-- Online players only get matched with others who picked the same difficulty.
	ModeDifficulties = {
		Practice = { "Easy", "Normal", "Hard" },
		Daily = { "Easy", "Hard" },
		Duel = { "Easy", "Hard" },
		Teams = { "Easy", "Hard" },
		FFA = { "Easy", "Hard" },
	},

	-- Game modes. Players = how many a match needs (FFA starts with as few as MinPlayers after a countdown).
	Modes = {
		Duel = { Name = "1v1 Duel", Players = 2, TimeLimit = 300, Ranked = true },
		Teams = { Name = "2v2 Teams", Players = 4, TimeLimit = 300, TeamSize = 2 },
		FFA = { Name = "Free For All", Players = 8, MinPlayers = 2, Countdown = 20, TimeLimit = 300 },
		Practice = { Name = "Practice", Players = 1, Solo = true },
		Daily = { Name = "Daily Puzzle", Players = 1, Solo = true },
	},
	-- Bot opponents (1v1 only): if nobody else sits at your 1v1 table for JoinAfter seconds, a bot joins.
	-- Aim = how sloppy its guesses are (bigger = more guesses). Common = how often it guesses an everyday
	-- word (the rest of the time any dictionary word). Tested on 1500 puzzles each: the Easy bot averages
	-- about 15 guesses (a bit worse than a 13-14 guess player) and the Hard bot about 12.5 (a bit better).
	-- ThinkMin/ThinkMax = seconds it takes per guess. Games against a bot pay RewardScale x the coins and
	-- XP, don't change your 1v1 rating, and don't count on the Wins leaderboard (so bots can't be farmed).
	Bot = {
		JoinAfter = 20,
		Easy = { Aim = 0.62, Common = 0, ThinkMin = 7, ThinkMax = 12 },
		Hard = { Aim = 0.28, Common = 0.5, ThinkMin = 6, ThinkMax = 11 },
		RewardScale = 0.5,
	},
	MatchStartDelay = 4, -- seconds of "3, 2, 1" in the arena before the first guess
	ResultsTime = 10, -- seconds on the results screen before going back to the lobby
	UnsolvedGuessPenalty = 30, -- 2v2: a teammate who doesn't solve counts as this many guesses

	-- Rewards (coins and XP). Winning pays a lot more than losing.
	Rewards = {
		Win = { Coins = 60, XP = 120 },
		Loss = { Coins = 20, XP = 45 }, -- solved, but not first
		Unsolved = { Coins = 10, XP = 25 }, -- played to the end without solving
		FFAFirst = { Coins = 80, XP = 150 }, -- FFA scales from this (1st) down to Loss (last solver)
		StreakBonusPerWin = 10, -- extra coins per win in your current streak
		StreakBonusMax = 50,
		Daily = { Coins = 50, XP = 80 }, -- solving the Daily Puzzle (once a day)
		DailyStreakBonusPerDay = 5,
		DailyStreakBonusMax = 50,
		Practice = { Coins = 5, XP = 15 }, -- per solved practice puzzle...
		PracticeDailyCap = 10, -- ...for the first 10 each day
	},
	StartingCoins = 100, -- new players start with this many coins
	HintCost = 50, -- coins per hint in the Daily Puzzle (free in Practice, none online). Each hint shows one more letter of the secret word.

	-- Daily Puzzle streak reminders (Roblox notifications; see src/server/Reminders.luau for the setup).
	-- StreakMessageId = the Asset ID of your notification string from the Creator Dashboard ("" = off).
	-- Sent HoursBeforeReset hours before the streak would break (the Daily resets at midnight UTC), only
	-- for streaks of MinStreak days or more.
	Notifications = {
		StreakMessageId = "",
		HoursBeforeReset = 6,
		MinStreak = 2,
	},

	-- Daily quests: each player gets 3 of these each day (new ones at midnight UTC). Target = how many times,
	-- Coins = the reward. Add, remove or change them freely (Id must match one the server knows:
	-- PlayOnline, WinOnline, SolveDaily, SolvePractice, SolveAny, SolveHard, FewGuesses).
	Quests = {
		{ Id = "PlayOnline", Text = "Play 3 online matches", Target = 3, Coins = 60 },
		{ Id = "WinOnline", Text = "Win 2 online matches", Target = 2, Coins = 100 },
		{ Id = "SolveDaily", Text = "Solve a Daily Puzzle", Target = 1, Coins = 50 },
		{ Id = "SolvePractice", Text = "Solve 3 Practice puzzles", Target = 3, Coins = 40 },
		{ Id = "SolveAny", Text = "Solve 5 puzzles (any mode)", Target = 5, Coins = 80 },
		{ Id = "SolveHard", Text = "Solve a Hard puzzle", Target = 1, Coins = 60 },
		{ Id = "FewGuesses", Text = "Solve a puzzle in 12 guesses or fewer", Target = 1, Coins = 70 },
	},

	-- Coins for finishing 1st / 2nd / 3rd on the weekly Wins board (paid the next time they join after Monday 00:00 UTC)
	WeeklyPrizes = { 1000, 600, 300 },
	-- Coins for logging in on consecutive days (day 7 and after: the last one)
	LoginRewards = { 25, 35, 50, 65, 80, 100, 150 },

	-- Ranked rating (1v1 Duels): everyone starts here
	StartRating = 1000,
	RatingK = 32,

	-- XP needed to go from level L to L+1 = Base + PerLevel * (L - 1)
	LevelXP = { Base = 100, PerLevel = 40 },
	-- Titles you get from your level (more titles come from achievements)
	LevelTitles = {
		{ Level = 1, Title = "Word Rookie" },
		{ Level = 5, Title = "Page Turner" },
		{ Level = 10, Title = "Word Nerd" },
		{ Level = 20, Title = "Bookworm" },
		{ Level = 30, Title = "Word Wizard" },
		{ Level = 45, Title = "The Professor" },
		{ Level = 60, Title = "Dictionary Demon" },
		{ Level = 80, Title = "Walking Thesaurus" },
		{ Level = 100, Title = "Unbeatable" },
	},
	-- Admins (the ADMIN button: give coins and chair skins). The game's owner is always an admin
	-- (and anyone testing in Roblox Studio). Add more Roblox user IDs here, e.g. { 12345678 }.
	Admins = {},

	-- Background music (loops the whole time; quieter during a puzzle so you can think).
	-- Players can turn it off with the 🔊 button in the top-right corner.
	Music = "rbxassetid://133042737445348",
	MusicVolume = 0.35,
	MusicVolumeInGame = 0.15,

	-- Sounds for opening crates. These are Roblox's built-in sounds; for better ones, find sounds in the
	-- Creator Store (Toolbox > Audio) and paste their IDs here like "rbxassetid://123456".
	Sounds = {
		Tick = "rbxasset://sounds/clickfast.wav", -- the reel clicking past each chair
		Drop = "rbxasset://sounds/swoosh.wav", -- the crate dropping in
		Burst = "rbxasset://sounds/electronicpingshort.wav", -- the crate bursting open
		Win = "rbxasset://sounds/electronicpingshort.wav", -- a Common/Rare prize
		BigWin = "rbxasset://sounds/victory.wav", -- an Epic/Legendary prize
	},

	-- Game sound effects. Id = the sound (Roblox's built-in ones for now: for nicer ones, find sounds in the
	-- Creator Store (Toolbox > Audio) and paste their IDs like "rbxassetid://123456"), Volume 0-1, Pitch = speed
	-- (higher = higher sound). Several share one sound at different pitches so they still sound different.
	GameSounds = {
		Click = { Id = "rbxasset://sounds/clickfast.wav", Volume = 0.35, Pitch = 1.1 }, -- any button
		Closer = { Id = "rbxasset://sounds/electronicpingshort.wav", Volume = 0.5, Pitch = 1.35 }, -- your best guess yet
		Farther = { Id = "rbxasset://sounds/electronicpingshort.wav", Volume = 0.4, Pitch = 0.75 }, -- not your best guess
		Wrong = { Id = "rbxasset://sounds/swoosh.wav", Volume = 0.45, Pitch = 0.7 }, -- a word that doesn't count
		Solve = { Id = "rbxasset://sounds/victory.wav", Volume = 0.6, Pitch = 1 }, -- you found the secret word
		Win = { Id = "rbxasset://sounds/victory.wav", Volume = 0.7, Pitch = 1.1 }, -- you won the match
		Lose = { Id = "rbxasset://sounds/swoosh.wav", Volume = 0.5, Pitch = 0.5 }, -- you lost the match
		Tick = { Id = "rbxasset://sounds/clickfast.wav", Volume = 0.6, Pitch = 0.8 }, -- "3, 2, 1" and the last 10 seconds
		Go = { Id = "rbxasset://sounds/electronicpingshort.wav", Volume = 0.6, Pitch = 1.6 }, -- "GO!"
		OtherSolved = { Id = "rbxasset://sounds/electronicpingshort.wav", Volume = 0.45, Pitch = 1 }, -- an opponent solved it
		Quest = { Id = "rbxasset://sounds/victory.wav", Volume = 0.55, Pitch = 1.3 }, -- a daily quest is done
	},

	-- Store crate pictures (rendered in Blender: assets/crate-tier1/2/3.png). Upload each in Studio
	-- (View > Asset Manager > Images > Bulk Import, then right-click > Copy ID) and paste it here like
	-- "rbxassetid://123456". Empty = the drawn crates are used instead.
	-- The Shop/Items/Stats/Daily button pictures (assets/icon-shop/items/stats/daily.png), uploaded the same way.
	-- Empty = the emoji is used instead.
	IconImages = {
		Shop = "",
		Items = "",
		Stats = "",
		Daily = "",
		Quests = "", -- (no Blender picture yet: shows the 📜 emoji)
	},
	CrateImages = {
		Tier1 = "",
		Tier2 = "",
		Tier3 = "",
	},

	-- ===== Robux shop (the 💎 ROBUX tab in the Store) =====
	-- Make each of these on create.roblox.com > your game > Monetization (Developer Products for the coin
	-- packs, Passes for the passes), then paste its ID number here in place of the 0.
	-- An ID of 0 means "not made yet": its button says SOON and nothing can be bought.
	-- Robux here is only the price shown until Roblox sends the real one (set the real price on the website).
	CoinPacks = {
		{ Id = 3743354085, Coins = 500, Robux = 25, Name = "Pouch of Coins" },
		{ Id = 3743354305, Coins = 1500, Robux = 65, Name = "Bag of Coins" },
		{ Id = 3743354618, Coins = 4000, Robux = 150, Name = "Chest of Coins" },
		{ Id = 3743354925, Coins = 12000, Robux = 400, Name = "Vault of Coins" },
	},
	GamePasses = {
		DoubleCoins = { Id = 2118068844, Robux = 25, Name = "2x Coins", Description = "Double the coins from every match, Daily Puzzle and practice win. Forever!" },
		VIP = { Id = 2118392684, Robux = 99, Name = "VIP", Description = "The animated Diamond VIP chair, a VIP tag over your head and double daily gift coins." },
	},
}

function Config.XPForLevel(level)
	return Config.LevelXP.Base + Config.LevelXP.PerLevel * (level - 1)
end

function Config.TitleForLevel(level)
	local title = Config.LevelTitles[1].Title
	for _, entry in Config.LevelTitles do
		if level >= entry.Level then
			title = entry.Title
		end
	end
	return title
end

return Config
