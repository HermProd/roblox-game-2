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
local daily = button("PLAY DAILY")
assert(daily, "no PLAY DAILY button")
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
guess("apple")
guess("middle")
guess("apple") -- duplicate
guess(Dictionary.WordAt(m.Puzzle.Answer + 37))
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
local pad = lobby:FindFirstChild("Pad_Practice")
local prompt = pad and pad:FindFirstChildOfClass("ProximityPrompt")
assert(prompt, "no prompt on practice pad")
prompt.Triggered:Fire(p1)
SIM.advance(0.5)
assert(Match.Of(p1), "practice pad didn't start practice")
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
local g1 = ask(p2, "Guess", "middle").Ok SIM.advance(0.5) print("p2 guess", g1, ask(p2, "Guess", "apple").Ok)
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
local a1 = ask(p3, "Guess", "apple").Ok SIM.advance(0.5) print("p3 guesses", a1, ask(p3, "Guess", "zebra").Ok)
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
