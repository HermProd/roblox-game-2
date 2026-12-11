-- First join: the Daily Rewards window pops up, claiming works, then the tutorial points to the Daily booth.
CLIENT_EVENTS = setmetatable({}, { __index = function() return function() end end })
SIDE = "server"
SIM.runScript("src/server/Main.server.luau")
SIM.advance(1)
local p1 = SIM.newPlayer(101, "Newbie")
LOCAL_PLAYER = p1
SIM.Players.LocalPlayer = p1
SIM.Players.PlayerAdded:Fire(p1)
SIM.advance(1)
SIDE = "client"
SIM.runScript("src/client/Main.client.luau")
SIDE = "server"
local gui = p1.PlayerGui.MiddleWordUI
local function find(cls, pred) for _, d in gui:GetDescendants() do if d.ClassName == cls and (not pred or pred(d)) then return d end end end
local function frame(name) return find("Frame", function(f) return f.Name == name end) end
local function named(name) return find("TextButton", function(b) return b.Name == name end) end
local Server = game:GetService("ServerScriptService").Server
local PlayerData = SIM.req(Server.PlayerData)
local Request = game:GetService("ReplicatedStorage").Remotes.Request

SIM.advance(0.5)
print("rewards before delay:", frame("DailyRewards").Visible, "tutorial:", frame("TutorialBanner").Visible)
SIM.advance(1.5)
print("rewards popped up:", frame("DailyRewards").Visible, "tutorial waits:", frame("TutorialBanner").Visible)
print("new player tutorial done?", PlayerData.Get(p1).TutorialDone)
print("gift badge:", find("Frame", function(f) return f.Parent and f.Parent.Name == "GiftIcon" and f.BackgroundTransparency ~= 1 and f.Size ~= nil and f.ZIndex == 3 end) ~= nil)
local coins = PlayerData.Get(p1).Coins
named("ClaimReward").Activated:Fire()
SIM.advance(0.3)
print("claimed coins +", PlayerData.Get(p1).Coins - coins, "button:", named("ClaimReward").Text)
SIM.advance(2)
print("rewards closed:", not frame("DailyRewards").Visible)
SIM.advance(1)
print("tutorial banner:", frame("TutorialBanner").Visible)
print("beam made:", p1.Character and p1.Character:FindFirstChild("TutorialBeam", true) ~= nil, "arrow:", p1.PlayerGui:FindFirstChild("TutorialArrow") ~= nil)
-- starting the Daily finishes it (saved)
SIM.advance(1)
local r = Request.OnServerInvoke(p1, "Daily", "Easy")
SIM.advance(1)
print("daily started:", r.Ok, r.Error, "tutorial done:", PlayerData.Get(p1).TutorialDone, "banner hidden:", not frame("TutorialBanner").Visible)
-- reopen via the Gift button: says come back tomorrow
named("GiftIcon").Activated:Fire()
SIM.advance(0.5)
print("gift reopened:", frame("DailyRewards").Visible, named("ClaimReward").Text)

-- an old player (already played before this update) never sees the tutorial
local Config = SIM.req(game:GetService("ReplicatedStorage").Shared.Config)
game:GetService("DataStoreService"):GetDataStore(Config.SaveKey):SetAsync("u_102", { Coins = 5, Solves = 3 })
local p2 = SIM.newPlayer(102, "Veteran")
SIM.Players.PlayerAdded:Fire(p2)
SIM.advance(1)
print("old player tutorial done:", PlayerData.Get(p2).TutorialDone, "coins kept:", PlayerData.Get(p2).Coins)
print("errors:", ERRORS or 0)
