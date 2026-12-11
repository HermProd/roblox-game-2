-- Hints: Daily 50 coins each (start with 100), Practice free, none online.
local got = {}
CLIENT_EVENTS = setmetatable({}, { __index = function(_, name) return function(player, ...) got[name .. ":" .. player.Name] = table.pack(...) end end })
SIDE = "server"
SIM.runScript("src/server/Main.server.luau")
SIM.advance(1)
local p1 = SIM.newPlayer(101, "Jace")
LOCAL_PLAYER = p1
SIM.Players.LocalPlayer = p1
SIM.Players.PlayerAdded:Fire(p1)
SIM.advance(1)
SIDE = "client"
SIM.runScript("src/client/Main.client.luau")
SIM.advance(1)
local gui = p1.PlayerGui.MiddleWordUI
local function find(cls, pred) for _, d in gui:GetDescendants() do if d.ClassName == cls and (not pred or pred(d)) then return d end end end
local function btn(prefix) return find("TextButton", function(b) return b.Text:sub(1, #prefix) == prefix end) end
local Request = game:GetService("ReplicatedStorage").Remotes.Request
local function ask(...) return Request.OnServerInvoke(p1, ...) end
local Server = game:GetService("ServerScriptService").Server
local Match = SIM.req(Server.Match)
local Dictionary = SIM.req(Server.Dictionary)
local PlayerData = SIM.req(Server.PlayerData)

-- Practice: free hints, one press, no coins taken
ask("Practice", "Easy")
SIM.advance(0.5)
btn("GOT IT").Activated:Fire()
SIM.advance(0.3)
local free = btn("FREE HINT")
print("practice free hint button visible:", free ~= nil and free.Visible)
local before = PlayerData.Get(p1).Coins
free.Activated:Fire()
SIM.advance(0.3)
local r1 = ask("Hint")
print("practice hints:", r1.Ok, r1.Hint, "coins unchanged:", PlayerData.Get(p1).Coins == before)
ask("GiveUp") SIM.advance(2) btn("LOBBY").Activated:Fire() SIM.advance(0.5)

-- Daily
print("daily", ask("Daily", "Easy").Ok)
SIM.advance(0.5)
local m = Match.Of(p1)
print("answer", Dictionary.WordAt(m.Puzzle.Answer), "coins", PlayerData.Get(p1).Coins)
local hb = btn("HINT")
print("hint button:", hb and hb.Visible, hb and hb.Text)
hb.Activated:Fire() SIM.advance(0.2)
print("after 1 press:", hb.Text, "coins", PlayerData.Get(p1).Coins)
hb.Activated:Fire() SIM.advance(0.5)
local secret = find("TextLabel", function(l) return l.Text:find("_") ~= nil and l.Text:find(" ") ~= nil and #l.Text < 30 end)
print("after buy: coins", PlayerData.Get(p1).Coins, "shows", secret and secret.Text)
hb.Activated:Fire() SIM.advance(0.2) hb.Activated:Fire() SIM.advance(0.5)
print("second: coins", PlayerData.Get(p1).Coins, "shows", secret and secret.Text)
local r = ask("Hint")
print("third (no coins):", r.Ok, r.Error, "coins", PlayerData.Get(p1).Coins)
-- leave and rejoin: hints kept, not charged again
ask("Guess", Dictionary.WordAt(m.Puzzle.Answer + 40))
SIM.advance(0.5)
p1.Parent = nil
SIM.Players.PlayerRemoving:Fire(p1)
SIM.advance(1)
p1.Parent = SIM.Players
SIM.Players.PlayerAdded:Fire(p1)
SIM.advance(1)
print("rejoin daily", ask("Daily", "Easy").Ok)
local s = got["MatchStart:Jace"][1]
print("restored hint", s.Hint, "count", s.Count, "coins", PlayerData.Get(p1).Coins)
local m2 = Match.Of(p1)
SIM.advance(0.5)
ask("Guess", Dictionary.WordAt(m2.Puzzle.Answer))
SIM.advance(3)
local e = got["MatchEnd:Jace"][1]
print("result hints", e.Share.Hints, "coins won", e.Coins)
btn("SHARE").Activated:Fire() SIM.advance(0.2)
for _, l in SIM.LOG do if l:find("^CHAT") then print(l) end end
-- max hints: can't reveal the whole word
local Puzzle = SIM.req(Server.Puzzle)
print("errors:", ERRORS or 0)
