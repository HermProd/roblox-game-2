local got = {}
CLIENT_EVENTS = setmetatable({}, { __index = function(_, name) return function(player, ...) got[name .. ":" .. player.Name] = table.pack(...) end end })
LAST_INPUT = "Gamepad1"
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
local Begin = Enum.UserInputState.Begin
-- Enum values in the sim are new tables each time; compare by name
local y = SIM.boundActions.MW_Play
assert(y, "Y not bound")
-- the binding compares state == Enum.UserInputState.Begin; give it the same object it will compare with
local playMenu = find("Frame", function(f) return f.Name == "PlayMenu" end)
print("play menu visible before Y:", playMenu.Visible)
y(nil, Begin)
SIM.advance(0.5)
print("play menu visible after Y:", playMenu.Visible)
-- choose Daily (A on the selected button = Activated)
local function dailyBtn(text)
	for _, d in gui:GetDescendants() do
		if d.ClassName == "TextButton" and d.Text == text then
			for _, sib in d.Parent:GetChildren() do
				if sib.ClassName == "TextLabel" and sib.Text == "DAILY PUZZLE" then return d end
			end
		end
	end
end
dailyBtn("EASY").Activated:Fire()
SIM.advance(0.5)
do local ok = nil for _, d in gui:GetDescendants() do if d.ClassName == "TextButton" and d.Text == "GOT IT!" then ok = d end end assert(ok, "no help") print("help shown") ok.Activated:Fire() SIM.advance(0.3) end
print("in game:", got["MatchStart:Jace"] ~= nil)
local Server = game:GetService("ServerScriptService").Server
local Match = SIM.req(Server.Match)
local Dictionary = SIM.req(Server.Dictionary)
local m = Match.Of(p1)
local box = find("TextBox", function(b) return b.Name ~= "AdminAmount" end)
-- X to type, then the Xbox keyboard closes (enterPressed = false)
local x = SIM.boundActions.MW_Type
x(nil, Begin)
box.Text = Dictionary.WordAt(m.Puzzle.Answer + 100)
box.FocusLost:Fire(false)
SIM.advance(0.6)
x(nil, Begin)
box.Text = Dictionary.WordAt(m.Puzzle.Answer)
box.FocusLost:Fire(false)
SIM.advance(3)
local e = got["MatchEnd:Jace"]
print("xbox daily solved:", e and e[1].Solved, e and e[1].Guesses)
-- B closes results
local results = gui:FindFirstChild("Results")
print("results open:", results.Visible)

-- FFA with 3 players
SIDE = "server"
local Request = game:GetService("ReplicatedStorage").Remotes.Request
local others = {}
for i = 1, 2 do local p = SIM.newPlayer(500 + i, "P" .. i) SIM.Players.PlayerAdded:Fire(p) table.insert(others, p) end
SIM.advance(1)
find("TextButton", function(b) return b.Text:find("^LOBBY") end).Activated:Fire()
SIM.advance(0.5)
print("ffa q", Request.OnServerInvoke(p1, "Queue", "FFA").Ok, Request.OnServerInvoke(others[1], "Queue", "FFA").Ok, Request.OnServerInvoke(others[2], "Queue", "FFA").Ok)
SIM.advance(25)
local fm = Match.Of(p1)
print("ffa started:", fm ~= nil)
SIM.advance(5)
for _, p in others do Request.OnServerInvoke(p, "GiveUp") end
SIM.advance(0.5)
x(nil, Begin)
box.Text = Dictionary.WordAt(fm.Puzzle.Answer)
box.FocusLost:Fire(false)
SIM.advance(3)
local fe = got["MatchEnd:Jace"][1]
print("ffa end won:", fe.Won, "coins", fe.Coins, "results", #fe.Results)
SIM.advance(70)
print("errors:", ERRORS or 0)
