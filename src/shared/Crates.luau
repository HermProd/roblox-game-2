-- Chair skins and the crates they come from. Shared by the server (rolls, saving, the lobby chairs)
-- and the client (the Store and Inventory screens). Crates cost coins; every roll happens on the server.
--
-- Three tiers of crate: the more it costs, the cooler the chairs inside.
--   Tier 1 (100):  bright colors and fun materials.
--   Tier 2 (500):  gems, metals and glowing chairs, some on fire.
--   Tier 3 (1000): galaxy chairs: animated colors, stars, sparkles and flames.
--
-- A chair skin changes how a lobby table chair looks while you sit in it.
-- Tier 2 has animated chairs too; Tier 3 (and VIP) chairs are whole new chair models (ModelName),
-- built from these pieces (Model):
--   "Hover" = no legs, floats on a spinning ring of light   "Orbit" = glowing orbs circling the chair
--   "Throne" = tall crowned back and armrests   "Wings" = flapping wings   "Halo" = a spinning halo
--   "Diamond" = a big floating diamond above it   "Pod" = an egg-shaped pod chair (only with the Blender meshes)
--   Seat / Back = colors, Material = material name,
--   Effects = any of "Glow", "Sparkles", "Fire", "Stars",
--   Cycle = a list of colors the chair keeps fading through (animated), Speed = seconds per loop.
local Crates = {}

Crates.Default = "Classic" -- everyone has this one (the table's own colors)

Crates.Rarities = {
	Common = { Order = 1, Weight = 55, Color = Color3.fromRGB(170, 175, 190) },
	Rare = { Order = 2, Weight = 28, Color = Color3.fromRGB(60, 150, 255) },
	Epic = { Order = 3, Weight = 13, Color = Color3.fromRGB(170, 90, 255) },
	Legendary = { Order = 4, Weight = 4, Color = Color3.fromRGB(255, 190, 40) },
	VIP = { Order = 5, Weight = 0, Color = Color3.fromRGB(110, 235, 255) }, -- (only from the VIP pass, never from a crate)
}

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end
local RAINBOW = { rgb(255, 60, 60), rgb(255, 160, 40), rgb(255, 230, 50), rgb(70, 220, 90), rgb(60, 150, 255), rgb(170, 90, 255) }

Crates.Skins = {
	Classic = { Name = "Classic", Rarity = "Common", Tier = 0, Seat = rgb(165, 105, 60), Back = rgb(125, 78, 45), Material = "SmoothPlastic" },

	-- Tier 1: Wooden Crate
	Tomato = { Name = "Tomato", Rarity = "Common", Tier = 1, Seat = rgb(235, 70, 60), Back = rgb(70, 160, 60), Material = "SmoothPlastic" },
	Banana = { Name = "Banana", Rarity = "Common", Tier = 1, Seat = rgb(255, 225, 70), Back = rgb(120, 90, 40), Material = "SmoothPlastic" },
	Leafy = { Name = "Leafy", Rarity = "Common", Tier = 1, Seat = rgb(100, 200, 70), Back = rgb(70, 150, 50), Material = "Grass" },
	Brick = { Name = "Brick", Rarity = "Common", Tier = 1, Seat = rgb(170, 80, 60), Back = rgb(140, 60, 45), Material = "Brick" },
	Ocean = { Name = "Ocean", Rarity = "Rare", Tier = 1, Seat = rgb(40, 140, 230), Back = rgb(240, 250, 255), Material = "SmoothPlastic" },
	Bubblegum = { Name = "Bubblegum", Rarity = "Rare", Tier = 1, Seat = rgb(255, 130, 200), Back = rgb(130, 220, 255), Material = "SmoothPlastic" },
	Lava = { Name = "Lava", Rarity = "Epic", Tier = 1, Seat = rgb(255, 110, 30), Back = rgb(60, 40, 40), Material = "Neon" },
	Toxic = { Name = "Toxic", Rarity = "Legendary", Tier = 1, Seat = rgb(140, 255, 40), Back = rgb(40, 40, 40), Material = "Neon", Effects = { "Sparkles" } },

	-- Tier 2: Golden Crate
	Ruby = { Name = "Ruby", Rarity = "Common", Tier = 2, Seat = rgb(220, 20, 60), Back = rgb(255, 120, 150), Material = "Glass", Effects = { "Glow" } },
	Emerald = { Name = "Emerald", Rarity = "Common", Tier = 2, Seat = rgb(30, 200, 110), Back = rgb(150, 255, 190), Material = "Glass", Effects = { "Glow" } },
	Sapphire = { Name = "Sapphire", Rarity = "Common", Tier = 2, Seat = rgb(40, 90, 255), Back = rgb(150, 190, 255), Material = "Glass", Effects = { "Glow" } },
	Golden = { Name = "Golden", Rarity = "Rare", Tier = 2, Seat = rgb(255, 200, 40), Back = rgb(255, 230, 120), Material = "Foil", Effects = { "Glow" }, Cycle = { rgb(255, 200, 40), rgb(255, 245, 170), rgb(230, 150, 20) }, Speed = 2.5 },
	Chrome = { Name = "Chrome", Rarity = "Rare", Tier = 2, Seat = rgb(200, 205, 215), Back = rgb(120, 125, 140), Material = "Foil", Cycle = { rgb(200, 205, 215), rgb(250, 252, 255), rgb(140, 150, 170) }, Speed = 3 },
	Midnight = { Name = "Midnight", Rarity = "Epic", Tier = 2, Seat = rgb(40, 30, 90), Back = rgb(255, 230, 120), Material = "SmoothPlastic", Effects = { "Glow", "Sparkles" }, Cycle = { rgb(40, 30, 90), rgb(80, 50, 160), rgb(20, 20, 60) }, Speed = 4 },
	Inferno = { Name = "Inferno", Rarity = "Epic", Tier = 2, Seat = rgb(255, 80, 20), Back = rgb(255, 200, 40), Material = "Neon", Effects = { "Fire" }, Cycle = { rgb(255, 80, 20), rgb(255, 170, 30), rgb(200, 30, 10) }, Speed = 1 },
	SunKing = { Name = "Sun King", Rarity = "Legendary", Tier = 2, Seat = rgb(255, 235, 90), Back = rgb(255, 140, 30), Material = "Neon", Effects = { "Glow", "Sparkles" }, Cycle = { rgb(255, 240, 120), rgb(255, 150, 30) }, Speed = 2 },

	-- Tier 3: Galaxy Crate (every one is animated)
	Nebula = { Name = "Nebula", Rarity = "Common", Tier = 3, Seat = rgb(150, 70, 230), Back = rgb(255, 110, 200), Material = "Neon", Effects = { "Stars" }, Cycle = { rgb(120, 50, 220), rgb(230, 90, 210), rgb(80, 60, 200) }, Speed = 5, ModelName = "Hover Chair", Model = { "Pod", "Hover" } },
	Aurora = { Name = "Aurora", Rarity = "Common", Tier = 3, Seat = rgb(60, 230, 160), Back = rgb(120, 90, 255), Material = "Neon", Effects = { "Stars" }, Cycle = { rgb(60, 230, 160), rgb(60, 200, 255), rgb(150, 90, 255) }, Speed = 4, ModelName = "Hover Chair", Model = { "Pod", "Hover" } },
	Rainbow = { Name = "Rainbow", Rarity = "Rare", Tier = 3, Seat = RAINBOW[1], Back = RAINBOW[4], Material = "Neon", Effects = { "Sparkles" }, Cycle = RAINBOW, Speed = 3, ModelName = "Orbit Chair", Model = { "Pod", "Hover", "Orbit" } },
	Plasma = { Name = "Plasma", Rarity = "Rare", Tier = 3, Seat = rgb(70, 200, 255), Back = rgb(20, 40, 120), Material = "Neon", Effects = { "Glow", "Stars" }, Cycle = { rgb(40, 120, 255), rgb(140, 240, 255) }, Speed = 1.2, ModelName = "Orbit Chair", Model = { "Pod", "Hover", "Orbit" } },
	Supernova = { Name = "Supernova", Rarity = "Epic", Tier = 3, Seat = rgb(255, 240, 200), Back = rgb(255, 120, 40), Material = "Neon", Effects = { "Glow", "Sparkles", "Stars" }, Cycle = { rgb(255, 255, 230), rgb(255, 190, 60), rgb(255, 90, 40) }, Speed = 2, ModelName = "Star Throne", Model = { "Hover", "Orbit", "Throne" } },
	BlackHole = { Name = "Black Hole", Rarity = "Epic", Tier = 3, Seat = rgb(15, 10, 30), Back = rgb(170, 80, 255), Material = "Neon", Effects = { "Stars", "Glow" }, Cycle = { rgb(15, 10, 30), rgb(90, 30, 170) }, Speed = 3, ModelName = "Star Throne", Model = { "Hover", "Orbit", "Throne" } },
	Galaxy = { Name = "Galaxy", Rarity = "Legendary", Tier = 3, Seat = rgb(120, 60, 255), Back = rgb(255, 90, 220), Material = "Neon", Effects = { "Stars", "Sparkles", "Glow" }, Cycle = { rgb(40, 20, 120), rgb(120, 60, 255), rgb(255, 90, 220), rgb(60, 160, 255) }, Speed = 4, ModelName = "Cosmic Throne", Model = { "Hover", "Orbit", "Throne", "Wings", "Halo" },
		-- fixed colors for the model pieces (the same look as the trailer); pieces not listed keep fading
		Look = { Body = rgb(140, 80, 245), Wings = rgb(255, 130, 220), Ring = rgb(110, 220, 255), Orbs = rgb(255, 150, 240) } },
	CosmicKing = { Name = "Cosmic King", Rarity = "Legendary", Tier = 3, Seat = RAINBOW[3], Back = RAINBOW[6], Material = "Neon", Effects = { "Stars", "Sparkles", "Fire" }, Cycle = RAINBOW, Speed = 1.5, ModelName = "Cosmic Throne", Model = { "Hover", "Orbit", "Throne", "Wings", "Halo" } },

	-- VIP pass only (Pass = which game pass gives it)
	DiamondVIP = { Name = "Diamond VIP", Rarity = "VIP", Tier = 4, Pass = "VIP", Seat = rgb(170, 240, 255), Back = rgb(255, 215, 60), Material = "Glass", Effects = { "Glow", "Sparkles", "Stars" }, Cycle = { rgb(150, 235, 255), rgb(255, 255, 255), rgb(255, 215, 60), rgb(110, 180, 255) }, Speed = 2.5, ModelName = "Royal Throne", Model = { "Hover", "Orbit", "Throne", "Diamond" } },
}

-- In the order they show in the Store. Refund = coins back for a skin you already have.
Crates.List = {
	{ Id = "Tier1", Tier = 1, Name = "Wooden Crate", Price = 100, Refund = 25, Skins = { "Tomato", "Banana", "Leafy", "Brick", "Ocean", "Bubblegum", "Lava", "Toxic" } },
	{ Id = "Tier2", Tier = 2, Name = "Golden Crate", Price = 500, Refund = 125, Skins = { "Ruby", "Emerald", "Sapphire", "Golden", "Chrome", "Midnight", "Inferno", "SunKing" } },
	{ Id = "Tier3", Tier = 3, Name = "Galaxy Crate", Price = 1000, Refund = 250, Skins = { "Nebula", "Aurora", "Rainbow", "Plasma", "Supernova", "BlackHole", "Galaxy", "CosmicKing" } },
}
Crates.ById = {}
for _, crate in Crates.List do
	Crates.ById[crate.Id] = crate
end

-- An animated skin's color right now (t = seconds). offset shifts it along (so the back differs from the seat).
function Crates.ColorAt(skin, t, offset)
	local colors = skin.Cycle
	local count = #colors
	local position = ((t / (skin.Speed or 3) + (offset or 0)) % 1) * count
	local index = math.floor(position)
	local a, b = colors[index + 1], colors[(index + 1) % count + 1]
	return a:Lerp(b, position - index)
end

-- Every skin in display order: best tier first, rarest first, then by name
function Crates.SortedSkinIds()
	local ids = {}
	for id in Crates.Skins do
		table.insert(ids, id)
	end
	table.sort(ids, function(a, b)
		local sa, sb = Crates.Skins[a], Crates.Skins[b]
		if sa.Tier ~= sb.Tier then
			return sa.Tier > sb.Tier
		end
		local ra, rb = Crates.Rarities[sa.Rarity].Order, Crates.Rarities[sb.Rarity].Order
		if ra ~= rb then
			return ra > rb
		end
		return sa.Name < sb.Name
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
