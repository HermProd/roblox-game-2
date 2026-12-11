-- Play a full Daily Puzzle: server + one player's screens.
local got = {} -- [remote] = last payload for p1
CLIENT_EVENTS = setmetatable({}, { __index = function(_, name) return function(player, ...) got[name .. ":" .. player.Name] = table.pack(...) end end })

SIDE = "server"
SIM.runScript("src/server/Main.server.luau")
SIM.advance(1)
local p1 = SIM.newPlayer(101, "Jace")
LOCAL_PLAYER = p1
SIM.Players.LocalPlayer = p1
SIM.Players.PlayerAdded:Fire(p1)
SIM.advance(1)
assert(got["Profile:Jace"], "no profile sent")
print("profile coins", got["Profile:Jace"][1].Coins)

-- start the client
SIDE = "client"
local clientMain = SIM.scripts["src/client/Main.client.luau"]
SIM.runScript("src/client/Main.client.luau")
SIM.advance(1)
local gui = p1.PlayerGui.MiddleWordUI
assert(gui, "no UI")

local function find(cls, pred)
	for _, d in gui:GetDescendants() do
		if d.ClassName == cls and (not pred or pred(d)) then return d end
	end
end
local function button(text) return find("TextButton", function(b) return b.Text == text end) end

-- open PLAY, click PLAY DAILY
assert(button("PLAY"), "no PLAY button")
button("PLAY").Activated:Fire()
SIM.advance(0.5)
local function dailyBtn(text)
	for _, d in gui:GetDescendants() do
		if d.ClassName == "TextButton" and d.Text == text then
			for _, sib in d.Parent:GetChildren() do
				if sib.ClassName == "TextLabel" and sib.Text == "DAILY PUZZLE" then return d end
			end
		end
	end
end
local daily = dailyBtn("EASY")
assert(daily, "no EASY daily button")
daily.Activated:Fire()
SIM.advance(0.5)
local start = got["MatchStart:Jace"]
assert(start, "Daily didn't start")
local info = start[1]
do local ok = nil for _, d in gui:GetDescendants() do if d.ClassName == "TextButton" and d.Text == "GOT IT!" then ok = d end end assert(ok, "no help") print("help shown") ok.Activated:Fire() SIM.advance(0.3) end
print("DAILY", info.Left, "...", info.Right, "countdown", info.Countdown)

-- peek at the answer (test only)
local Server = game:GetService("ServerScriptService").Server
local Match = SIM.req(Server.Match)
local Dictionary = SIM.req(Server.Dictionary)
local m = Match.Of(p1)
assert(m, "player not in a match")
local answer = Dictionary.WordAt(m.Puzzle.Answer)
print("answer is", answer)

local box = find("TextBox")
local function guess(w)
	box.Text = w
	box.FocusLost:Fire(true)
	SIM.advance(0.6)
	local err = find("TextLabel", function(l) return l.TextColor3 ~= nil and l.Text ~= "" and l.Position ~= nil and l.Name == "TextLabel" and l.Text:find("dictionary") end)
	return err
end
guess("zzqx")
guess("aardvark") -- farther than both words: not accepted
local far = Request and nil
guess(Dictionary.WordAt(m.Puzzle.Answer + 120))
guess(Dictionary.WordAt(m.Puzzle.Answer + 120)) -- duplicate
guess(Dictionary.WordAt(m.Puzzle.Answer + 37))
guess(Dictionary.WordAt(m.Puzzle.Answer - 300)) -- farther than both now: not accepted
guess(Dictionary.WordAt(m.Puzzle.Answer - 3))
guess(answer)
SIM.advance(3)
local finish = got["MatchEnd:Jace"]
assert(finish, "no results")
local r = finish[1]
print("RESULT solved", r.Solved, "guesses", r.Guesses, "coins", r.Coins, "xp", r.XP, "streak", r.DailyStreak, "answer", r.Answer)
assert(not Match.Of(p1), "still stuck in match")
-- results screen visible?
local results = gui:FindFirstChild("Results")
print("results visible", results and results.Visible)
local share = button("SHARE")
assert(share and share.Visible, "no share")
share.Activated:Fire()
SIM.advance(0.2)
for _, l in SIM.LOG do if l:find("^CHAT") then print(l) end end
button("LOBBY").Activated:Fire()
SIM.advance(0.5)


local Request = game:GetService("ReplicatedStorage").Remotes.Request
local function ask(player, ...) return Request.OnServerInvoke(player, ...) end
local r2 = ask(p1, "Daily")
print("daily again:", r2.Ok, r2.Error)
assert(not r2.Ok)

-- the lobby pad prompt
local lobby = workspace:FindFirstChild("Lobby")
local function findPrompt(objectText)
	for _, d in lobby:GetDescendants() do
		if d.ClassName == "ProximityPrompt" and d.ObjectText == objectText then return d end
	end
end
local prompt = findPrompt("PRACTICE · Easy")
assert(prompt, "no Easy window on the practice booth")
prompt.Triggered:Fire(p1)
SIM.advance(0.5)
assert(not gui:FindFirstChild("PlayMenu").Visible, "booth opened the menu instead of starting")
assert(Match.Of(p1), "practice didn't start")
print("booth windows:", findPrompt("PRACTICE · Normal") ~= nil, findPrompt("PRACTICE · Hard") ~= nil, findPrompt("DAILY PUZZLE · Easy") ~= nil, findPrompt("DAILY PUZZLE · Hard") ~= nil)
print("practice via pad ok:", got["MatchStart:Jace"][1].ModeName)
-- give up practice
button("GIVE UP").Activated:Fire()
button("GIVE UP")
local gu = find("TextButton", function(b) return b.Text == "SURE?" end)
gu.Activated:Fire()
SIM.advance(2)
print("after give up in match:", Match.Of(p1) ~= nil, "result solved", got["MatchEnd:Jace"][1].Solved)
button("LOBBY").Activated:Fire()
SIM.advance(0.5)

-- 1v1 between p1 and p2
local p2 = SIM.newPlayer(202, "Rival")
SIM.Players.PlayerAdded:Fire(p2)
SIM.advance(1)
print("queue p1", ask(p1, "Queue", "Duel").Ok, "queue p2", ask(p2, "Queue", "Duel").Ok)
SIM.advance(2)
local m2 = Match.Of(p1)
assert(m2 and Match.Of(p2) == m2, "duel didn't start")
print("duel started, arena", m2.Arena ~= nil, "countdown", got["MatchStart:Jace"][1].Countdown)
local early = ask(p1, "Guess", "apple")
print("guess during countdown:", early.Ok, early.Error)
SIM.advance(5)
local ans2 = Dictionary.WordAt(m2.Puzzle.Answer)
local g1 = ask(p2, "Guess", Dictionary.WordAt(m2.Puzzle.Answer - 30)).Ok SIM.advance(0.5) print("p2 guess", g1, ask(p2, "Guess", Dictionary.WordAt(m2.Puzzle.Answer + 25)).Ok)
SIM.advance(0.5)
guess(Dictionary.WordAt(m2.Puzzle.Answer + 2))
guess(ans2)
SIM.advance(1)
-- p2 has 2 guesses, best 2: still can win with a 2nd... p2 count 2 == best 2 -> can't beat -> should end
SIM.advance(2)
local e = got["MatchEnd:Jace"][1]
print("duel end: won", e.Won, "rating", e.RatingChange, "coins", e.Coins, "winner", e.WinnerName)
local e2 = got["MatchEnd:Rival"][1]
print("rival: won", e2.Won, "rating", e2.RatingChange)
SIM.advance(12)
print("back in lobby: p1 match", Match.Of(p1) ~= nil, "arena free", m2.Arena == nil)

-- leave mid-daily on a new day, come back: guesses kept
SIM.setNow(SIM.now() + 86400)
local p3 = SIM.newPlayer(303, "Leaver")
SIM.Players.PlayerAdded:Fire(p3)
SIM.advance(1)
print("p3 daily", ask(p3, "Daily").Ok)
local m3 = Match.Of(p3)
local a1 = ask(p3, "Guess", Dictionary.WordAt(m3.Puzzle.Answer + 40)).Ok SIM.advance(0.5) print("p3 guesses", a1, ask(p3, "Guess", Dictionary.WordAt(m3.Puzzle.Answer - 40)).Ok)
SIM.advance(1)
p3.Parent = nil
SIM.Players.PlayerRemoving:Fire(p3)
SIM.advance(1)
p3.Parent = SIM.Players
SIM.Players.PlayerAdded:Fire(p3)
SIM.advance(1)
print("p3 daily again", ask(p3, "Daily").Ok)
local back = got["MatchStart:Leaver"][1]
print("restored count", back.Count, "log", #back.Log)

-- login gift
print("claim", ask(p1, "ClaimLogin").Ok, "claim twice", ask(p1, "ClaimLogin").Ok)
SIM.advance(65)
local warns = 0
for _, l in SIM.LOG do if l:find("^WARN") then warns += 1 print(l) end end
print("errors:", ERRORS or 0, "warnings:", warns)

-- A-Z order and distances: lots of random guesses on fresh practice puzzles
local Puzzle = SIM.req(Server.Puzzle)
local bad, total = 0, 0
for seed = 1, 300 do
	for _, diff in { "Easy", "Normal", "Hard" } do
		local pz = Puzzle.Generate(seed, diff)
		local round = Puzzle.NewRound(pz)
		local rng = Random.new(seed)
		for _ = 1, 15 do
			local w = Dictionary.WordAt(math.clamp(round.Answer + rng:NextInteger(-600, 600), 1, Dictionary.Count()))
			local index = Dictionary.IndexOf(w)
			local wasBetween = index > round.Left and index < round.Right
			local res = Puzzle.Guess(round, w)
			if not res.Ok and wasBetween and not round.Used[index] and #w > 1 then bad += 1 end -- a word in between was refused
			if res.Ok then
				total += 1
				if not round.Solved and not (round.Left < round.Answer and round.Answer < round.Right) then bad += 1 end -- answer no longer between
				if not wasBetween and index ~= round.Answer then bad += 1 end -- a word outside was accepted
			end
		end
	end
end
print("rule broken (answer not between, outside word accepted, or in-between word refused):", bad, "of", total, "accepted guesses")
local samples = {}
for seed = 1, 12 do table.insert(samples, Dictionary.WordAt(Puzzle.Generate(Puzzle.DailySeed(20430 + seed), "Easy").Answer)) end
print("next easy dailies:", table.concat(samples, " "))
samples = {}
for seed = 1, 12 do table.insert(samples, Dictionary.WordAt(Puzzle.Generate(Puzzle.DailySeed(20430 + seed, "Hard"), "Hard").Answer)) end
print("next hard dailies:", table.concat(samples, " "))
-- Hard daily + Easy daily on the same day, separate records
SIM.setNow(SIM.now() + 86400)
print("easy daily", ask(p1, "Daily", "Easy").Ok)
local me = Match.Of(p1)
for _, l in gui:GetDescendants() do if l.ClassName == "TextButton" and l.Text == "GOT IT!" then l.Activated:Fire() end end
SIM.advance(0.5)
guess(Dictionary.WordAt(me.Puzzle.Answer))
SIM.advance(3)
print("easy result", got["MatchEnd:Jace"][1].Difficulty, got["MatchEnd:Jace"][1].Solved)
button("LOBBY").Activated:Fire()
SIM.advance(0.5)
print("hard daily", ask(p1, "Daily", "Hard").Ok, "easy again", ask(p1, "Daily", "Easy").Ok)
local mh = Match.Of(p1)
print("hard and easy puzzles differ:", mh.Puzzle.Answer ~= me.Puzzle.Answer)
-- pad opens the play menu
ask(p1, "GiveUp") SIM.advance(3) button("LOBBY").Activated:Fire() SIM.advance(0.5)
local tablePrompt = findPrompt("1V1 · Easy")
assert(tablePrompt, "no 1v1 easy table")
tablePrompt.Triggered:Fire(p1)
SIM.advance(1.5)
local MM = SIM.req(Server.Matchmaking)
print("table join:", MM.QueuedIn(p1))
local sign, lantern
for _, d in lobby:GetDescendants() do
	if d.ClassName == "TextLabel" and d.Text:find("need 1 more") then sign = d.Text end
end
print("table sign:", sign)
tablePrompt.Triggered:Fire(p1)
SIM.advance(1.5)
print("table leave:", MM.QueuedIn(p1))
for _, d in lobby:GetDescendants() do
	if d.Name == "StatusLight" then lantern = d.Color break end
end
print("status light present:", lantern ~= nil)
local counts = {}
for _, d in lobby:GetDescendants() do
	if d.ClassName == "ProximityPrompt" and d.ActionText == "Join / leave queue" then counts[d.ObjectText] = (counts[d.ObjectText] or 0) + 1 end
end
print("tables:", counts["1V1 · Easy"], counts["1V1 · Hard"], counts["2V2 · Easy"], counts["2V2 · Hard"], counts["FREE FOR ALL · Easy"], counts["FREE FOR ALL · Hard"])
for _, name in { "LanternPost", "Lantern", "LookoutDeck", "Podium", "ShowcaseSign" } do
	assert(not lobby:FindFirstChild(name, true), name .. " should be gone")
end
-- someone at a table + someone queueing from the menu: the menu player sits down at that table
tablePrompt.Triggered:Fire(p1)
SIM.advance(1.5)
print("menu joins table", ask(p2, "Queue", "Duel", "Easy").Ok)
SIM.advance(2.5)
print("table + menu matched:", Match.Of(p1) ~= nil and Match.Of(p1) == Match.Of(p2))
ask(p1, "GiveUp") ask(p2, "GiveUp") SIM.advance(4)
for _, pl in { p1, p2 } do local m = Match.Of(pl) if m and not m.Ended then m:Finish() end end
SIM.advance(12) -- (results screen, then back to the lobby)
-- easy vs hard queues don't mix
local qa, qb = ask(p1, "Queue", "Duel", "Easy"), ask(p2, "Queue", "Duel", "Hard")
print("q", qa.Ok, qb.Ok, qa.Error, qb.Error)
SIM.advance(3)
print("mixed difficulties matched (should be false):", Match.Of(p1) ~= nil)
print("q2", ask(p2, "Queue", "Duel", "Easy").Ok)
SIM.advance(3)
print("same difficulty matched:", Match.Of(p1) ~= nil and Match.Of(p1).Difficulty)
print("errors at end:", ERRORS or 0)
