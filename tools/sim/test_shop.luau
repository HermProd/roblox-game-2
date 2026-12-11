-- Crates, chair skins, the Store/Inventory screens, and sitting in a table chair to queue.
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
SIDE = "server"
local gui = p1.PlayerGui.MiddleWordUI
local function find(cls, pred) for _, d in gui:GetDescendants() do if d.ClassName == cls and (not pred or pred(d)) then return d end end end
local function named(name) return find("TextButton", function(b) return b.Name == name end) end
local Request = game:GetService("ReplicatedStorage").Remotes.Request
local function ask(p, ...) return Request.OnServerInvoke(p, ...) end
local Server = game:GetService("ServerScriptService").Server
local PlayerData = SIM.req(Server.PlayerData)
local Match = SIM.req(Server.Match)
local MM = SIM.req(Server.Matchmaking)
local Crates = SIM.req(game:GetService("ReplicatedStorage").Shared.Crates)

-- Store through the screens: icon -> PURCHASE -> reel -> result
named("StoreIcon").Activated:Fire()
SIM.advance(0.5)
local store = find("Frame", function(f) return f.Name == "Store" end)
print("store open:", store.Visible)
print("coins before:", PlayerData.Get(p1).Coins)
named("FirstPurchase").Activated:Fire()
SIM.advance(1)
local overlayNow = find("Frame", function(f) return f.Name == "CrateOpening" end)
print("crate shaking: overlay", overlayNow.Visible, "skip shown", named("SkipOpening").Visible, "again hidden", not named("OpenAnother").Visible)
SIM.advance(9)
local owned = {}
for id in PlayerData.Get(p1).Inventory do table.insert(owned, id) end
print("after 1 crate: coins", PlayerData.Get(p1).Coins, "owned", table.concat(owned, ","))
local reel = find("Frame", function(f) return f.Name == "CrateOpening" end)
print("reel shown:", reel.Visible, "again button:", named("OpenAnother").Visible)
-- no coins left: refused, no skin
local r = ask(p1, "BuyCrate", "Tier1")
print("broke:", r.Ok, r.Error)
print("bad crate:", ask(p1, "BuyCrate", "Diamond").Error)

-- lots of crates: coins math adds up (price each, refund back for duplicates), tier skins come from that tier
local data = PlayerData.Get(p1)
for _, crate in Crates.List do
	data.Coins = crate.Price * 20
	local dups, news, wrongTier = 0, 0, 0
	for _ = 1, 20 do
		SIM.advance(0.5)
		local res = ask(p1, "BuyCrate", crate.Id)
		assert(res.Ok, res.Error)
		if res.New then news += 1 else dups += 1 end
		if Crates.Skins[res.Skin].Tier ~= crate.Tier then wrongTier += 1 end
	end
	print(crate.Name, crate.Price, ": new", news, "dupes", dups, "coins ok", data.Coins == dups * crate.Refund, "wrong tier", wrongTier)
end
SIM.advance(0.5)
data.Coins = 900
print("tier 3 with 900 coins:", ask(p1, "BuyCrate", "Tier3").Error)

-- equip
local some = nil
for id in data.Inventory do some = id break end
SIM.advance(0.5)
print("equip owned:", ask(p1, "EquipSkin", some).Ok, "attribute", p1:GetAttribute("ChairSkin") == some)
local missing = nil
for id in Crates.Skins do if id ~= "Classic" and not data.Inventory[id] then missing = id break end end
SIM.advance(0.5)
print("equip not owned:", missing and ask(p1, "EquipSkin", missing).Error or "(owns everything)")
SIM.advance(0.5)
print("equip fake:", ask(p1, "EquipSkin", "Hacker").Error)

-- inventory screen: equipped button says EQUIPPED
named("InventoryIcon").Activated:Fire()
SIM.advance(0.5)
local equippedShown = find("TextButton", function(b) return b.Name == "Equip" and b.Text == "EQUIPPED" and b.Visible end) ~= nil
print("inventory shows EQUIPPED:", equippedShown)

-- roll odds (Red crate): about 4% legendary
local rng = Random.new(5)
local legend = 0
for _ = 1, 20000 do
	if Crates.Skins[Crates.Roll(Crates.ById.Tier1, rng)].Rarity == "Legendary" then legend += 1 end
end
print("legendary rate %:", legend / 200)

-- ===== sitting in table chairs =====
local lobby = workspace:FindFirstChild("Lobby")
local chairs = {}
for _, d in lobby:GetDescendants() do
	if d.ClassName == "Seat" and d.Name == "Chair" then table.insert(chairs, d) end
end
print("table chairs:", #chairs)
local p2 = SIM.newPlayer(102, "Bo")
SIM.Players.PlayerAdded:Fire(p2)
SIM.advance(1)
-- skin shows while sitting, goes back when standing
local plain = chairs[1].Color
SIM.sit(p1, chairs[1])
SIM.advance(0.5)
print("sat: queued", MM.QueuedIn(p1), "chair shows skin:", chairs[1].Color == Crates.Skins[some].Seat)
SIM.sit(p1, nil)
SIM.advance(0.5)
print("stood: queued", MM.QueuedIn(p1), "chair back to normal:", chairs[1].Color == plain)
-- two players sit at the same 1v1 table: match starts
SIM.sit(p1, chairs[1])
SIM.sit(p2, chairs[2])
SIM.advance(2)
print("1v1 by sitting:", Match.Of(p1) ~= nil and Match.Of(p1) == Match.Of(p2), Match.Of(p1) and Match.Of(p1).Mode)
ask(p1, "GiveUp") ask(p2, "GiveUp")
SIM.advance(15)
SIM.sit(p1, nil) SIM.sit(p2, nil)

-- 2v2: chairs 21-24 are the first Easy 2v2 table (blue, red, blue, red): teams follow the chair colors
local players = { p1, p2 }
for i = 3, 4 do
	local p = SIM.newPlayer(100 + i, "P" .. i)
	SIM.Players.PlayerAdded:Fire(p)
	table.insert(players, p)
end
SIM.advance(1)
for i, p in players do
	SIM.sit(p, chairs[20 + i])
end
SIM.advance(2)
local m = Match.Of(p1)
local teamsOk = m ~= nil and m.Mode == "Teams"
if m then
	for i, p in players do
		local want = i % 2 == 1 and 1 or 2
		if m.States[p].Team ~= want then teamsOk = false end
	end
end
print("2v2 teams follow chair colors:", teamsOk)

-- animated skins: a tier 3 chair keeps changing color while someone sits in it
for _, p in players do SIM.sit(p, nil) end
local mm = Match.Of(p1)
if mm and not mm.Ended then mm:Finish() end
SIM.advance(15)
data.Inventory.Galaxy = true
SIM.advance(0.5)
ask(p1, "EquipSkin", "Galaxy")
SIM.sit(p1, chairs[40])
SIM.advance(0.3)
local c1 = chairs[40].Color
SIM.advance(1)
local c2 = chairs[40].Color
local hasStars = false
for _, ch in chairs[40]:GetChildren() do if ch.Name == "SkinEffect" and ch.ClassName == "ParticleEmitter" then hasStars = true end end
-- (colors are stand-ins in this simulator, so check the color-cycling math with numbers)
local function num(v) return { v = v, Lerp = function(a, b, t) return a.v + (b.v - a.v) * t end } end
local fake = { Cycle = { num(0), num(10), num(20) }, Speed = 3 }
print("cycle math:", Crates.ColorAt(fake, 0), Crates.ColorAt(fake, 0.5), Crates.ColorAt(fake, 1.5), Crates.ColorAt(fake, 0, 0.5))
print("galaxy chair: stars", hasStars, c1 ~= nil and c2 ~= nil)
SIM.sit(p1, nil)

-- admin: give coins and skins to someone else
SIM.advance(1)
local before = PlayerData.Get(p2).Coins
print("admin coins:", ask(p1, "AdminGiveCoins", p2.UserId, 5000).Ok, PlayerData.Get(p2).Coins - before)
SIM.advance(0.5)
print("admin skin:", ask(p1, "AdminGiveSkin", p2.UserId, "CosmicKing").Ok, PlayerData.Get(p2).Inventory.CosmicKing)
SIM.advance(0.5)
local all = ask(p1, "AdminGiveSkin", p2.UserId, "ALL")
local count = 0 for _ in PlayerData.Get(p2).Inventory do count += 1 end
print("admin all skins:", all.Ok, all.Given, "now owns", count)
SIM.advance(0.5)
print("admin take:", ask(p1, "AdminGiveCoins", p2.UserId, -100000000).Error)
-- the panel through the screen
local adminButton = named("AdminButton")
print("admin button visible:", adminButton and adminButton.Visible)
adminButton.Activated:Fire()
SIM.advance(0.5)
print("admin panel lists players:", #(function() local t = {} for _, d in gui:GetDescendants() do if d.Name == "AdminPlayer" then table.insert(t, d) end end return t end)())
-- not an admin (outside Studio, not the owner): refused
game:GetService("RunService").IsStudio = function() return false end
SIM.advance(1)
print("non-admin refused:", ask(p2, "AdminGiveCoins", p2.UserId, 100).Error)
print("errors:", ERRORS or 0)
