-- Navigation: each side button opens the right window (and only that one); the Shop has crates then
-- Robux items and nothing to equip; the Inventory has only owned things and nothing to buy; a crate card
-- opens its details and OPEN buys it; purchases show the confirmation.
CLIENT_EVENTS = setmetatable({}, { __index = function() return function() end end })
SIDE = "server"
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = SIM.req(Shared.Config)
local MPS = game:GetService("MarketplaceService")
local prompts = {}
MPS.UserOwnsGamePassAsync = function() return false end
MPS.GetProductInfo = function(_, id) return { PriceInRobux = 99 } end
MPS.PromptProductPurchase = function(_, player, id) table.insert(prompts, "product " .. id) end
MPS.PromptGamePassPurchase = function(_, player, id) table.insert(prompts, "pass " .. id) end
SIM.runScript("src/server/Main.server.luau")
SIM.advance(1)
local p1 = SIM.newPlayer(101, "Jace")
LOCAL_PLAYER = p1
SIM.Players.LocalPlayer = p1
SIM.Players.PlayerAdded:Fire(p1)
SIM.advance(2)
SIDE = "client"
SIM.runScript("src/client/Main.client.luau")
SIM.advance(3)
SIDE = "server"
local gui = p1.PlayerGui.MiddleWordUI
local function find(cls, pred, root) for _, d in (root or gui):GetDescendants() do if d.ClassName == cls and (not pred or pred(d)) then return d end end end
local function named(name, root) return find("TextButton", function(b) return b.Name == name end, root) end
local function frame(name) return find("Frame", function(f) return f.Name == name end) end
local PlayerData = SIM.req(game:GetService("ServerScriptService").Server.PlayerData)
local store, inventory, stats, rewards = frame("Store"), frame("Inventory"), frame("Stats"), frame("DailyRewards")
local function shown() return string.format("store=%s inventory=%s stats=%s daily=%s", tostring(store.Visible), tostring(inventory.Visible), tostring(stats.Visible), tostring(rewards.Visible)) end
-- close the daily popup that opens on join
if rewards.Visible then named("CloseRewards").Activated:Fire() SIM.advance(0.5) end

named("StoreIcon").Activated:Fire() SIM.advance(0.5)
print("Shop button ->", shown())
named("InventoryIcon").Activated:Fire() SIM.advance(0.5)
print("Items button ->", shown())
named("StatsIcon").Activated:Fire() SIM.advance(0.5)
print("Stats button ->", shown())
named("GiftIcon").Activated:Fire() SIM.advance(0.5)
print("Daily button ->", shown())
named("CloseRewards").Activated:Fire() SIM.advance(0.5)

-- what's inside each window
local function count(root, pred) local n = 0 for _, d in root:GetDescendants() do if pred(d) then n += 1 end end return n end
local robuxNames = { PassDoubleCoins = true, PassVIP = true, CoinPack1 = true, CoinPack2 = true, CoinPack3 = true, CoinPack4 = true }
print("shop: crate cards", count(store, function(d) return d.Name:match("^Crate%d$") ~= nil end),
	"purchase buttons", count(store, function(d) return d.Name == "FirstPurchase" or d.Name:match("^Purchase%d$") ~= nil end),
	"robux buttons", count(store, function(d) return robuxNames[d.Name] == true end),
	"equip buttons", count(store, function(d) return d.Name == "Equip" end))
local data = PlayerData.Get(p1)
data.Skins = data.Skins or {}
print("inventory: robux buttons", count(inventory, function(d) return robuxNames[d.Name] == true end),
	"purchase buttons", count(inventory, function(d) return d.Name:match("Purchase") ~= nil or d.Name:match("^Crate%d$") ~= nil end))
local function visibleCards() return count(inventory, function(d) return d.Name == "Equip" and d.Parent.Visible end) end
print("inventory chairs shown (owns only Classic):", visibleCards())

-- a crate: click the card -> details -> OPEN buys and opens it
data.Coins = 5000
PlayerData.Send(p1)
SIM.advance(0.5)
named("StoreIcon").Activated:Fire() SIM.advance(0.5)
named("Crate1").Activated:Fire() SIM.advance(0.5)
local details = find("TextButton", function(b) return b.Name == "CrateDetails" end)
print("crate details open:", details.Visible, "open button:", named("OpenCrate").Text)
named("OpenCrate").Activated:Fire()
SIM.advance(10)
print("bought from details: coins", data.Coins, "details closed:", not details.Visible)
local owned = 0
for _ in data.Inventory do owned += 1 end
SIM.advance(0.5)
named("DoneOpening").Activated:Fire() SIM.advance(0.5)
named("InventoryIcon").Activated:Fire() SIM.advance(0.5)
print("inventory chairs now:", visibleCards(), "owned:", owned, "store hidden:", not store.Visible)

-- Robux: price buttons prompt Roblox's buy window; a finished purchase shows the confirmation
named("StoreIcon").Activated:Fire() SIM.advance(0.5)
named("CoinPack1").Activated:Fire()
named("PassVIP").Activated:Fire()
SIM.advance(0.5)
print("prompts:", table.concat(prompts, " | "))
MPS.PromptProductPurchaseFinished:Fire(101, Config.CoinPacks[1].Id, true)
SIM.advance(0.6)
local confirm = frame("PurchaseConfirm")
print("confirmation:", confirm.Visible, find("TextLabel", function(l) return l.Text == "+500 coins!" end) ~= nil)
named("ConfirmOk").Activated:Fire() SIM.advance(0.3)
print("confirmation closed:", not confirm.Visible)
-- Quests: the 5th button opens the quests window; a finished quest can be claimed from it
local questsPanel = frame("Quests")
named("QuestsIcon").Activated:Fire() SIM.advance(0.5)
print("quests open:", questsPanel.Visible, "store closed:", not store.Visible)
assert(questsPanel.Visible and not store.Visible)
local qPlayerData = SIM.req(game:GetService("ServerScriptService").Server.PlayerData)
local qd = qPlayerData.Get(p1)
qd.Quests.List[2].Progress = 99
qPlayerData.Send(p1)
SIM.advance(0.5)
local claimButton = named("Claim2")
print("claim button:", claimButton.Text)
assert(claimButton.Text:find("^CLAIM"), "claim button not ready")
local badge = 0
for _, d in named("QuestsIcon"):GetDescendants() do if d.ClassName == "TextLabel" and d.Text == "1" and d.Parent.Visible then badge += 1 end end
assert(badge == 1, "no badge on the Quests button")
local before = qd.Coins
claimButton.Activated:Fire() SIM.advance(0.5)
print("claimed:", qd.Coins - before, "button:", claimButton.Text)
assert(qd.Coins > before and claimButton.Text == "✓ CLAIMED")
named("CloseQuests").Activated:Fire() SIM.advance(0.3)
assert(not questsPanel.Visible)
SIM.advance(2)
print("errors:", ERRORS or 0)
