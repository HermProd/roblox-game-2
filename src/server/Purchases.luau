-- Robux purchases: coin packs (Developer Products) and game passes (2x Coins, VIP).
-- Roblox tells the SERVER when someone pays; the client only opens Roblox's own buy window. Coins are
-- only given here, once per purchase (purchase IDs are saved), and passes are checked with Roblox.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Crates = require(ReplicatedStorage.Shared.Crates)
local Format = require(ReplicatedStorage.Shared.Format)
local PlayerData = require(script.Parent.PlayerData)
local Remotes = require(script.Parent.Remotes)

local Purchases = {}

local KEEP_RECEIPTS = 50

local packById = {} -- [productId] = coin pack
for _, pack in Config.CoinPacks do
	if pack.Id ~= 0 then
		packById[pack.Id] = pack
	end
end
local passKeyById = {} -- [gamePassId] = "DoubleCoins" / "VIP"
for key, pass in Config.GamePasses do
	if pass.Id ~= 0 then
		passKeyById[pass.Id] = key
	end
end

-- Turns a pass on for this player (attributes set by the server can't be faked by the client)
local function givePass(player, key, justBought)
	player:SetAttribute(key, true)
	local data = PlayerData.WaitFor(player)
	if data then
		for id, skin in Crates.Skins do
			if skin.Pass == key and not data.Inventory[id] then
				data.Inventory[id] = true
			end
		end
		PlayerData.Send(player)
	end
	if justBought then
		local pass = Config.GamePasses[key]
		Remotes.Announce:FireClient(player, "THANK YOU!", pass.Name .. " is yours forever!")
	end
end

-- On join: ask Roblox which passes they own
function Purchases.CheckPasses(player)
	for id, key in passKeyById do
		task.spawn(function()
			local ok, owns = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, id)
			if ok and owns == true and player.Parent then
				givePass(player, key, false)
			end
		end)
	end
end

-- Roblox calls this after someone pays for a coin pack (and again later until we say it's done)
local function processReceipt(info)
	local player = Players:GetPlayerByUserId(info.PlayerId)
	local pack = packById[info.ProductId]
	if not player or not pack then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local data = PlayerData.WaitFor(player)
	if not data then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local purchaseId = tostring(info.PurchaseId)
	if not table.find(data.Receipts, purchaseId) then
		data.Coins += pack.Coins
		table.insert(data.Receipts, purchaseId)
		while #data.Receipts > KEEP_RECEIPTS do
			table.remove(data.Receipts, 1)
		end
		PlayerData.Send(player)
		Remotes.Announce:FireClient(player, "THANK YOU!", "+" .. Format.Number(pack.Coins) .. " coins!")
	end
	-- only tell Roblox it's done once it's saved (if saving fails, Roblox asks again later and the saved
	-- purchase ID stops it paying twice). Studio without saving: test purchases just count.
	if PlayerData.Save(player) or (RunService:IsStudio() and not PlayerData.CanSave(player)) then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	return Enum.ProductPurchaseDecision.NotProcessedYet
end

function Purchases.Start()
	MarketplaceService.ProcessReceipt = processReceipt
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
		local key = passKeyById[passId]
		if purchased and key then
			givePass(player, key, true)
		end
	end)
end

Purchases.ProcessReceipt = processReceipt -- (for tests)
return Purchases
