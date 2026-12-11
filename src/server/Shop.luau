-- The Store: buying chair crates with coins and equipping chair skins. Everything is decided here on
-- the server (price, the roll, what you own); the client only shows it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Crates = require(ReplicatedStorage.Shared.Crates)
local PlayerData = require(script.Parent.PlayerData)

local Shop = {}
local rng = Random.new()
local onEquip = nil -- (the lobby repaints the chair you're sitting in)

function Shop.OnEquip(callback)
	onEquip = callback
end

-- Buy and open a crate: { Ok, Skin, New, Refund, Coins } or { Ok = false, Error }
function Shop.BuyCrate(player, crateId)
	local crate = type(crateId) == "string" and Crates.ById[crateId]
	if not crate then
		return { Ok = false, Error = "That crate doesn't exist." }
	end
	local data = PlayerData.Get(player)
	if not data then
		return { Ok = false, Error = "Still loading your data..." }
	end
	if data.Coins < crate.Price then
		return { Ok = false, Error = "You need " .. crate.Price .. " coins for the " .. crate.Name .. ". Play matches to earn more!" }
	end
	data.Coins -= crate.Price
	local skin = Crates.Roll(crate, rng)
	local new = not data.Inventory[skin]
	local refund = 0
	if new then
		data.Inventory[skin] = true
	else
		refund = crate.Refund
		data.Coins += refund
	end
	PlayerData.Send(player)
	return { Ok = true, Skin = skin, New = new, Refund = refund, Coins = data.Coins }
end

function Shop.Equip(player, skinId)
	local data = PlayerData.Get(player)
	if not data then
		return { Ok = false, Error = "Still loading your data..." }
	end
	if type(skinId) ~= "string" or not Crates.Skins[skinId] then
		return { Ok = false, Error = "That skin doesn't exist." }
	end
	if skinId ~= Crates.Default and not data.Inventory[skinId] then
		return { Ok = false, Error = "You don't have that skin yet. Open crates to find it!" }
	end
	data.Equipped.Chair = skinId
	PlayerData.Send(player)
	if onEquip then
		onEquip(player)
	end
	return { Ok = true }
end

return Shop
