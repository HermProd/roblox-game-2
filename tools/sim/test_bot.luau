-- 1v1 bot: joins after the countdown, plays real guesses, smaller rewards, no rating; lonely players pair up
local got = {}
local statuses = {}
CLIENT_EVENTS = setmetatable({}, { __index = function(_, name) return function(player, ...)
	if type(player) ~= "table" or player.UserId < 0 then
		ERRORS = (ERRORS or 0) + 1
		print("ERROR: fired " .. name .. " at a bot (Roblox would error)")
	end
	got[name .. ":" .. player.Name] = table.pack(...)
	if name == "QueueStatus" then statuses[player.Name] = (...) end
end end })
SIDE = "server"
SIM.runScript("src/server/Main.server.luau")
SIM.advance(1)
local Server = game:GetService("ServerScriptService").Server
local Match = SIM.req(Server.Match)
local Matchmaking = SIM.req(Server.Matchmaking)
local PlayerData = SIM.req(Server.PlayerData)
local Bot = SIM.req(Server.Bot)
local Dictionary = SIM.req(Server.Dictionary)
local Request = game:GetService("ReplicatedStorage").Remotes.Request

local p1 = SIM.newPlayer(101, "Jace")
SIM.Players.PlayerAdded:Fire(p1)
SIM.advance(2)
local data = PlayerData.Get(p1)
local rating0, coins0 = data.Rating, data.Coins

-- sit at 1v1 Easy table 3 alone
assert(Matchmaking.Join(p1, "Duel", "Easy", 3, 1))
SIM.advance(5)
local st = statuses.Jace
print("countdown after 5s:", st and st.BotIn)
assert(st and st.BotIn and st.BotIn >= 14 and st.BotIn <= 16, "bot countdown missing")
local sign = Matchmaking.Status("Duel", "Easy", 3)
print("table sign BotIn:", sign.BotIn)
assert(sign.BotIn)
SIM.advance(10)
assert(not Match.Of(p1), "bot joined too early")
SIM.advance(7)
local m = Match.Of(p1)
assert(m, "bot never joined")
assert(m.VsBot, "not marked as a bot match")
local bot
for player in m.States do if player ~= p1 then bot = player end end
assert(Bot.Is(bot) and not Bot.Is(p1))
print("bot joined:", bot.DisplayName, "difficulty", m.Difficulty)
-- the player guesses a few far-off words; the bot plays
local botState = m.States[bot]
SIM.advance(60)
print("bot guesses after 60s:", botState.Round.Count, "solved", botState.Round.Solved)
assert(botState.Round.Count >= 3, "bot isn't guessing")
for _, entry in botState.Round.Log do assert(Dictionary.IndexOf(entry.Word), "bot guessed a non-word") end
-- player solves it straight away now
local r = Request.OnServerInvoke(p1, "Guess", Dictionary.WordAt(m.Puzzle.Answer))
print("player guess:", r and r.Ok, r and r.Solved)
SIM.advance(3)
local e = got["MatchEnd:Jace"] and got["MatchEnd:Jace"][1]
assert(e, "no results")
print("won:", e.Won, "coins:", e.Coins, "xp:", e.XP, "rating change:", e.RatingChange)
if botState.Round.Solved and botState.Round.Count < 1 then error("impossible") end
assert(data.Rating == rating0, "rating changed against a bot")
if e.Won then assert(e.Coins <= 40, "bot win paid full coins") end
SIM.advance(12)
assert(not Match.Of(p1), "still stuck in the match")

-- giving up against a bot ends the match straight away
assert(Matchmaking.Join(p1, "Duel", "Hard", 7, 1))
SIM.advance(22)
local m2 = Match.Of(p1)
assert(m2 and m2.VsBot and m2.Difficulty == "Hard")
SIM.advance(10)
got["MatchEnd:Jace"] = nil
Request.OnServerInvoke(p1, "GiveUp")
SIM.advance(1)
assert(got["MatchEnd:Jace"], "give up didn't end the bot match")
print("give up ends it: ok")
SIM.advance(12)

-- two people alone at different 1v1 tables play each other instead of two bots
local p2 = SIM.newPlayer(202, "Sam")
SIM.Players.PlayerAdded:Fire(p2)
SIM.advance(2)
assert(Matchmaking.Join(p1, "Duel", "Easy", 1, 1))
SIM.advance(3)
assert(Matchmaking.Join(p2, "Duel", "Easy", 4, 1))
SIM.advance(20)
local m3 = Match.Of(p1)
assert(m3 and Match.Of(p2) == m3 and not m3.VsBot, "lonely players weren't paired")
print("lonely players paired: ok")

-- bot skill (same numbers as Config): average guesses over many puzzles
local Puzzle = SIM.req(Server.Puzzle)
local Config = SIM.req(game:GetService("ReplicatedStorage").Shared.Config)
for _, diff in { "Easy", "Hard" } do
	local skill = Config.Bot[diff]
	local rng = Random.new(3)
	local total, n = 0, 600
	for k = 1, n do
		local round = Puzzle.NewRound(Puzzle.Generate(k * 17 + 1, diff))
		while not round.Solved and round.Count < 80 do
			local res = Puzzle.Guess(round, Bot.PickWord(round, skill.Aim, rng, skill.Common))
			assert(res.Ok, res.Error)
		end
		total += round.Count
	end
	print(diff .. " bot average guesses:", string.format("%.1f", total / n))
end
print("errors:", ERRORS or 0)
