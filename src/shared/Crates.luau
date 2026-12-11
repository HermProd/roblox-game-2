-- Chair skins and the crates they come from. Shared by the server (rolls, saving) and the client
-- (the Store and Inventory screens). Crates cost coins; every roll happens on the server.
--
-- A chair skin changes how a lobby table chair looks while you sit in it: the seat, the back,
-- the material, and for the best ones a glow, sparkles or fire.
local Crates = {}

Crates.Price = 100 -- coins per crate
Crates.DuplicateRefund = 25 -- coins back when you roll a skin you already have
Crates.Default = "Classic" -- everyone has this one (the table's own colors)

Crates.Rarities = {
	Common = { Order = 1, Weight = 55, Color = Color3.fromRGB(170, 175, 190) },
	Rare = { Order = 2, Weight = 28, Color = Color3.fromRGB(60, 150, 255) },
	Epic = { Order = 3, Weight = 13, Color = Color3.fromRGB(170, 90, 255) },
	Legendary = { Order = 4, Weight = 4, Color = Color3.fromRGB(255, 190, 40) },
}

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

-- Seat / Back = colors, Material = the seat's material name, Effect = "Glow" | "Sparkles" | "Fire" | nil
Crates.Skins = {
	Classic = { Name = "Classic", Rarity = "Common", Seat = rgb(165, 105, 60), Back = rgb(125, 78, 45), Material = "SmoothPlastic" },

	-- Red crate
	Tomato = { Name = "Tomato", Rarity = "Common", Seat = rgb(235, 70, 60), Back = rgb(70, 160, 60), Material = "SmoothPlastic" },
	Brick = { Name = "Brick", Rarity = "Common", Seat = rgb(170, 80, 60), Back = rgb(140, 60, 45), Material = "Brick" },
	Lava = { Name = "Lava", Rarity = "Rare", Seat = rgb(255, 110, 30), Back = rgb(60, 40, 40), Material = "Neon" },
	Ruby = { Name = "Ruby", Rarity = "Epic", Seat = rgb(220, 20, 60), Back = rgb(255, 120, 150), Material = "Glass", Effect = "Glow" },
	Inferno = { Name = "Inferno", Rarity = "Legendary", Seat = rgb(255, 80, 20), Back = rgb(255, 200, 40), Material = "Neon", Effect = "Fire" },

	-- Green crate
	Leafy = { Name = "Leafy", Rarity = "Common", Seat = rgb(100, 200, 70), Back = rgb(70, 150, 50), Material = "Grass" },
	Mossy = { Name = "Mossy Stone", Rarity = "Common", Seat = rgb(120, 140, 110), Back = rgb(90, 160, 80), Material = "Slate" },
	Jungle = { Name = "Jungle", Rarity = "Rare", Seat = rgb(40, 130, 60), Back = rgb(255, 200, 60), Material = "SmoothPlastic" },
	Emerald = { Name = "Emerald", Rarity = "Epic", Seat = rgb(30, 200, 110), Back = rgb(150, 255, 190), Material = "Glass", Effect = "Glow" },
	Toxic = { Name = "Toxic", Rarity = "Legendary", Seat = rgb(140, 255, 40), Back = rgb(40, 40, 40), Material = "Neon", Effect = "Sparkles" },

	-- Yellow crate
	Banana = { Name = "Banana", Rarity = "Common", Seat = rgb(255, 225, 70), Back = rgb(120, 90, 40), Material = "SmoothPlastic" },
	Sandy = { Name = "Sandy", Rarity = "Common", Seat = rgb(225, 200, 140), Back = rgb(200, 170, 110), Material = "Sand" },
	Honey = { Name = "Honey", Rarity = "Rare", Seat = rgb(255, 170, 20), Back = rgb(40, 30, 20), Material = "SmoothPlastic", Effect = "Glow" },
	Golden = { Name = "Golden", Rarity = "Epic", Seat = rgb(255, 200, 40), Back = rgb(255, 230, 120), Material = "Foil" },
	SunKing = { Name = "Sun King", Rarity = "Legendary", Seat = rgb(255, 235, 90), Back = rgb(255, 140, 30), Material = "Neon", Effect = "Sparkles" },

	-- Mystery crate only
	Frosty = { Name = "Frosty", Rarity = "Rare", Seat = rgb(190, 235, 255), Back = rgb(240, 250, 255), Material = "Ice" },
	Midnight = { Name = "Midnight", Rarity = "Epic", Seat = rgb(40, 30, 90), Back = rgb(255, 230, 120), Material = "SmoothPlastic", Effect = "Glow" },
	Galaxy = { Name = "Galaxy", Rarity = "Legendary", Seat = rgb(120, 60, 255), Back = rgb(255, 90, 220), Material = "Neon", Effect = "Sparkles" },
}

-- In the order they show in the Store
Crates.List = {
	{ Id = "Red", Name = "Red Chairs", Color = rgb(230, 60, 55), Dark = rgb(150, 30, 30), Skins = { "Tomato", "Brick", "Lava", "Ruby", "Inferno" } },
	{ Id = "Green", Name = "Green Chairs", Color = rgb(80, 200, 80), Dark = rgb(35, 120, 45), Skins = { "Leafy", "Mossy", "Jungle", "Emerald", "Toxic" } },
	{ Id = "Mystery", Name = "Mystery Chairs", Color = rgb(240, 140, 50), Dark = rgb(160, 80, 25), Mystery = true, Skins = {
		"Tomato", "Brick", "Lava", "Ruby", "Inferno", "Leafy", "Mossy", "Jungle", "Emerald", "Toxic",
		"Banana", "Sandy", "Honey", "Golden", "SunKing", "Frosty", "Midnight", "Galaxy",
	} },
	{ Id = "Yellow", Name = "Yellow Chairs", Color = rgb(255, 200, 40), Dark = rgb(180, 120, 20), Skins = { "Banana", "Sandy", "Honey", "Golden", "SunKing" } },
}
Crates.ById = {}
for _, crate in Crates.List do
	Crates.ById[crate.Id] = crate
end

-- Every skin's sort order: rarest first, then by name
function Crates.SortedSkinIds()
	local ids = {}
	for id in Crates.Skins do
		table.insert(ids, id)
	end
	table.sort(ids, function(a, b)
		local ra, rb = Crates.Rarities[Crates.Skins[a].Rarity].Order, Crates.Rarities[Crates.Skins[b].Rarity].Order
		if ra ~= rb then
			return ra > rb
		end
		return Crates.Skins[a].Name < Crates.Skins[b].Name
	end)
	return ids
end

-- Chance (0-1) of each skin in a crate: rarity weight shared by the skins of that rarity
function Crates.Chances(crate)
	local perRarity = {}
	for _, id in crate.Skins do
		local rarity = Crates.Skins[id].Rarity
		perRarity[rarity] = (perRarity[rarity] or 0) + 1
	end
	local total = 0
	for rarity in perRarity do
		total += Crates.Rarities[rarity].Weight
	end
	local chances = {}
	for _, id in crate.Skins do
		local rarity = Crates.Skins[id].Rarity
		chances[id] = Crates.Rarities[rarity].Weight / total / perRarity[rarity]
	end
	return chances
end

-- Picks a skin from a crate (rng: a Random)
function Crates.Roll(crate, rng)
	local chances = Crates.Chances(crate)
	local roll = rng:NextNumber()
	local sum = 0
	for _, id in crate.Skins do
		sum += chances[id]
		if roll <= sum then
			return id
		end
	end
	return crate.Skins[#crate.Skins]
end

return Crates
