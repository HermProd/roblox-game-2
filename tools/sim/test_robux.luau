-- Robux shop: coin packs (receipts pay once), 2x Coins and VIP passes, the ROBUX tab.
CLIENT_EVENTS = setmetatable({}, { __index = function() return function() end end })
SIDE = "server"
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = SIM.req(Shared.Config)
Config.CoinPacks[2].Id = 222
Config.GamePasses.DoubleCoins.Id = 333
Config.GamePasses.VIP.Id = 444
Config.IconImages.Shop = "rbxassetid://111"
Config.CrateImages.Tier3 = "rbxassetid://333"
local MPS = game:GetService("MarketplaceService")
local prompts = {}
MPS.UserOwnsGamePassAsync = function(_, userId, passId) return userId == 102 and passId == 444 end
MPS.GetProductInfo = function(_, id) return { PriceInRobux = id == 222 and 70 or 199 } end
MPS.PromptProductPurchase = function(_, player, id) table.insert(prompts, "product " .. id .. " " .. player.Name) end
MPS.PromptGamePassPurchase = function(_, player, id) table.insert(prompts, "pass " .. id .. " " .. player.Name) end
SIM.runScript("src/server/Main.server.luau")
SIM.advance(1)
local p1 = SIM.newPlayer(101, "Jace")
local p2 = SIM.newPlayer(102, "Vip")
LOCAL_PLAYER = p1
SIM.Players.LocalPlayer = p1
SIM.Players.PlayerAdded:Fire(p1)
SIM.Players.PlayerAdded:Fire(p2)
SIM.advance(2)
SIDE = "client"
SIM.runScript("src/client/Main.client.luau")
SIM.advance(1)
SIDE = "server"
local gui = p1.PlayerGui.MiddleWordUI
local function find(cls, pred) for _, d in gui:GetDescendants() do if d.ClassName == cls and (not pred or pred(d)) then return d end end end
local function named(name) return find("TextButton", function(b) return b.Name == name end) end
local Server = game:GetService("ServerScriptService").Server
local PlayerData = SIM.req(Server.PlayerData)
local Purchases = SIM.req(Server.Purchases)
local Request = game:GetService("ReplicatedStorage").Remotes.Request

-- passes owned before joining
print("p2 VIP on join:", p2:GetAttribute("VIP"), "diamond chair:", PlayerData.Get(p2).Inventory.DiamondVIP, "p1 VIP:", p1:GetAttribute("VIP"))

-- the ROBUX tab
named("StoreIcon").Activated:Fire()
SIM.advance(0.5)
named("RobuxTab").Activated:Fire()
SIM.advance(0.5)
local title = find("TextLabel", function(l) return l.Text == "ROBUX SHOP" end)
print("robux tab open:", title ~= nil, "page shown:", find("Frame", function(f) return f.Name == "RobuxPage" end).Visible)
print("pack 1 (no id):", named("CoinPack1").Text, " pack 2:", named("CoinPack2").Text, " 2x:", named("PassDoubleCoins").Text)
named("CoinPack1").Activated:Fire()
named("CoinPack2").Activated:Fire()
named("PassDoubleCoins").Activated:Fire()
SIM.advance(0.5)
print("prompts:", table.concat(prompts, " | "))

-- buying a coin pack
local data = PlayerData.Get(p1)
local before = data.Coins
local r = Purchases.ProcessReceipt({ PlayerId = 101, ProductId = 222, PurchaseId = "abc" })
print("receipt:", tostring(r), "coins +", data.Coins - before)
r = Purchases.ProcessReceipt({ PlayerId = 101, ProductId = 222, PurchaseId = "abc" })
print("same receipt again:", tostring(r), "coins +", data.Coins - before)
print("unknown product:", tostring(Purchases.ProcessReceipt({ PlayerId = 101, ProductId = 999, PurchaseId = "x" })))
print("player not here:", tostring(Purchases.ProcessReceipt({ PlayerId = 555, ProductId = 222, PurchaseId = "y" })))
-- rejoin: the saved receipt still stops a repeat
PlayerData.SaveAndRelease(p1)
PlayerData.Load(p1)
data = PlayerData.Get(p1)
local after = data.Coins
r = Purchases.ProcessReceipt({ PlayerId = 101, ProductId = 222, PurchaseId = "abc" })
print("after rejoin: receipts", #data.Receipts, "replay:", tostring(r), "coins +", data.Coins - after, "kept coins", after - before)

-- 2x Coins pass
MPS.PromptGamePassPurchaseFinished:Fire(p1, 333, false)
print("cancelled pass:", p1:GetAttribute("DoubleCoins"))
print("earned without pass:", PlayerData.AddEarnedCoins(p1, 60))
MPS.PromptGamePassPurchaseFinished:Fire(p1, 333, true)
SIM.advance(0.5)
print("bought 2x:", p1:GetAttribute("DoubleCoins"), "earned:", PlayerData.AddEarnedCoins(p1, 60), "button:", named("PassDoubleCoins").Text)
-- VIP: double daily gift
local p2coins = PlayerData.Get(p2).Coins
local ok, coins = PlayerData.ClaimLogin(p2)
print("VIP daily gift:", ok, coins, "got", PlayerData.Get(p2).Coins - p2coins)
local ok1, coins1 = PlayerData.ClaimLogin(p1)
print("normal daily gift:", ok1, coins1)
-- the new chair models: sitting in a Galaxy chair builds a Cosmic Throne (and no legs: it hovers)
local seat
for _, d in workspace:GetDescendants() do if d.Name == "Chair" and d.ClassName == "Seat" then seat = d break end end
local function hiddenLegs() local n = 0 for _, d in workspace:GetDescendants() do if d.Name == "ChairLegs" and d.Transparency == 1 then n += 1 end end return n end
data.Inventory.Galaxy = true
Request.OnServerInvoke(p1, "EquipSkin", "Galaxy")
SIM.sit(p1, seat)
SIM.advance(0.5)
local model = seat:FindFirstChild("SkinEffect")
local function count(m) local n = 0 for _, c in m:GetChildren() do if c.ClassName == "Part" then n += 1 end end return n end
print("galaxy chair model parts:", model and model.ClassName, model and count(model), "hidden legs:", hiddenLegs())
SIM.sit(p1, nil)
SIM.advance(0.5)
print("stood up: model gone", seat:FindFirstChild("SkinEffect") == nil, "hidden legs:", hiddenLegs())
-- with the Blender meshes imported (ReplicatedStorage.ChairMeshes), the fancy chairs use them
local Instance = { new = SIM.newInstance }
local meshes = Instance.new("Model")
meshes.Name = "ChairMeshes"
for _, name in { "PodShell", "PodCushion", "ThroneBody", "ThroneTrim", "Wing", "Halo", "HoverRing", "Diamond" } do
	local m = Instance.new("MeshPart")
	m.Name = name
	m.Parent = meshes
end
meshes.Parent = game:GetService("ReplicatedStorage")
local function meshNames(m) local out = {} for _, c in m:GetChildren() do if c.ClassName == "MeshPart" then table.insert(out, c.Name) end end table.sort(out) return table.concat(out, ",") end
SIM.sit(p1, seat)
SIM.advance(0.5)
model = seat:FindFirstChild("SkinEffect")
print("galaxy with meshes:", meshNames(model), "seat hidden:", seat.Transparency)
data.Inventory.Nebula = true
Request.OnServerInvoke(p1, "EquipSkin", "Nebula")
SIM.advance(0.5)
model = seat:FindFirstChild("SkinEffect")
print("nebula with meshes:", meshNames(model), "seat hidden:", seat.Transparency)
SIM.sit(p1, nil)
SIM.advance(0.5)
print("stood up: seat back:", seat.Transparency, "model gone:", seat:FindFirstChild("SkinEffect") == nil)
local storeIcon = named("StoreIcon")
local img = nil
for _, d in storeIcon:GetDescendants() do if d.ClassName == "ImageLabel" then img = d.Image end end
local crateImg = find("ImageLabel", function(l) return l.Image == "rbxassetid://333" end)
print("uploaded pictures used: shop icon", img, "galaxy crate", crateImg ~= nil)
print("errors:", ERRORS or 0)
