-- The Store (chair crates), the Inventory (your chair skins) and the Robux shop (coin packs and
-- game passes), in one window with three tabs.
-- Buying a crate asks the server, which takes the coins and rolls the skin; then the client plays a
-- spinning reel that lands on what you got.
local ContextActionService = game:GetService("ContextActionService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UI = require(script.Parent.UI)
local Net = require(script.Parent.Net)
local Notify = require(script.Parent.Notify)
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Format = require(Shared:WaitForChild("Format"))
local Crates = require(Shared:WaitForChild("Crates"))
local Config = require(Shared:WaitForChild("Config"))
local C = UI.Colors

local Shop = {}

local NAVY = Color3.fromRGB(30, 40, 90)
local NAVY_LIGHT = Color3.fromRGB(48, 64, 135)
local NAVY_DARK = Color3.fromRGB(16, 22, 50)
local CARD = Color3.fromRGB(38, 50, 110)

local function text(props)
	local label = UI.Label(props)
	label.TextColor3 = props.TextColor3 or C.White
	UI.TextStroke(label, 2)
	return label
end

local function coinIcon(parent, position, size)
	local coin = UI.Make("Frame", { BackgroundColor3 = Color3.fromRGB(255, 220, 90), Position = position, Size = UDim2.fromOffset(size, size), Parent = parent })
	UI.Corner(coin, size // 2)
	UI.Stroke(coin, 2, Color3.fromRGB(150, 100, 20))
	UI.Label({ Text = "C", Size = UDim2.fromScale(1, 1), TextColor3 = Color3.fromRGB(190, 130, 20), Parent = coin })
	return coin
end

-- ===== Animation: everything that moves on these screens =====
local animatedChairs = {} -- { Seat, Back, Skin }
local spinners = {} -- { Gradient, Speed } (rotating galaxy gradients)
local twinkles = {} -- { Frame, Phase } (stars)
local shines = {} -- { Frame, Period } (a shine sweeping across the golden crate)
local function alive(frame)
	while frame do
		if frame == UI.Root then
			return true
		end
		frame = frame.Parent
	end
	return false
end
local function prune(list, key)
	for i = #list, 1, -1 do
		if not alive(list[i][key]) then
			table.remove(list, i)
		end
	end
end
task.spawn(function()
	local frameCount = 0
	while true do
		local t = os.clock()
		for _, a in animatedChairs do
			a.Seat.BackgroundColor3 = Crates.ColorAt(a.Skin, t)
			a.Back.BackgroundColor3 = Crates.ColorAt(a.Skin, t, 0.5)
		end
		for _, sp in spinners do
			sp.Gradient.Rotation = (t * sp.Speed) % 360
		end
		for _, tw in twinkles do
			tw.Frame.BackgroundTransparency = 0.5 + 0.5 * math.sin(t * 3 + tw.Phase)
		end
		for _, sh in shines do
			local k = (t % sh.Period) / sh.Period
			sh.Frame.Position = UDim2.fromScale(-0.4 + k * 1.8, 0)
		end
		frameCount += 1
		if frameCount % 40 == 0 then -- (forget things that were removed, like old reel cards)
			prune(animatedChairs, "Seat")
			prune(spinners, "Gradient")
			prune(twinkles, "Frame")
			prune(shines, "Frame")
		end
		task.wait(0.05)
	end
end)

local GALAXY = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(20, 10, 60)),
	ColorSequenceKeypoint.new(0.35, Color3.fromRGB(110, 40, 200)),
	ColorSequenceKeypoint.new(0.65, Color3.fromRGB(230, 70, 190)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(40, 110, 240)),
})
local function galaxyGradient(parent, speed)
	local gradient = UI.Make("UIGradient", { Color = GALAXY, Parent = parent })
	table.insert(spinners, { Gradient = gradient, Speed = speed or 40 })
	return gradient
end
local starRng = Random.new(7)
local function stars(parent, count)
	for _ = 1, count do
		local size = starRng:NextInteger(2, 5)
		local star = UI.Make("Frame", { BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, Position = UDim2.new(starRng:NextNumber(0.03, 0.95), 0, starRng:NextNumber(0.03, 0.95), 0), Size = UDim2.fromOffset(size, size), ZIndex = 2, Parent = parent })
		UI.Corner(star, size)
		table.insert(twinkles, { Frame = star, Phase = starRng:NextNumber(0, 6.28) })
	end
end

-- A little drawing of a chair in a skin's colors
local function chairIcon(parent, skin)
	local holder = UI.Make("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = parent })
	local back = UI.Make("Frame", { BackgroundColor3 = skin.Back, Position = UDim2.fromScale(0.22, 0.05), Size = UDim2.fromScale(0.56, 0.45), Parent = holder })
	UI.Corner(back, 6)
	UI.Stroke(back, 2, NAVY_DARK)
	local seat = UI.Make("Frame", { BackgroundColor3 = skin.Seat, Position = UDim2.fromScale(0.14, 0.5), Size = UDim2.fromScale(0.72, 0.16), Parent = holder })
	UI.Corner(seat, 5)
	UI.Stroke(seat, 2, NAVY_DARK)
	for _, x in { 0.2, 0.72 } do
		UI.Make("Frame", { BackgroundColor3 = Color3.fromRGB(110, 70, 40), BorderSizePixel = 0, Position = UDim2.fromScale(x, 0.66), Size = UDim2.fromScale(0.08, 0.3), Parent = holder })
	end
	if skin.Cycle then
		table.insert(animatedChairs, { Seat = seat, Back = back, Skin = skin })
	end
	local effects = skin.Effects or {}
	if #effects > 0 then
		local icon = table.find(effects, "Fire") and "🔥" or table.find(effects, "Stars") and "🌟" or "✨"
		text({ Text = icon, Position = UDim2.fromScale(0.68, -0.05), Size = UDim2.fromScale(0.35, 0.35), Parent = holder })
	end
	return holder
end

-- A card showing one skin (used in the reel and the inventory)
local function skinCard(parent, skinId, size)
	local skin = Crates.Skins[skinId]
	local rarity = Crates.Rarities[skin.Rarity]
	local card = UI.Make("Frame", { BackgroundColor3 = CARD, Size = size, Parent = parent })
	UI.Corner(card, 12)
	UI.Stroke(card, 4, rarity.Color)
	if skin.Tier == 3 then
		galaxyGradient(card, 30)
		stars(card, 8)
	elseif skin.Pass then
		card.BackgroundColor3 = Color3.new(1, 1, 1)
		local shine = UI.Make("UIGradient", { Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(40, 120, 200)),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(120, 220, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(200, 150, 30)),
		}), Parent = card })
		table.insert(spinners, { Gradient = shine, Speed = 50 })
		stars(card, 6)
	else
		UI.Make("UIGradient", { Color = ColorSequence.new(rarity.Color:Lerp(CARD, 0.55), CARD), Rotation = 90, Parent = card })
	end
	local art = UI.Make("Frame", { BackgroundTransparency = 1, Position = UDim2.fromScale(0.15, 0.06), Size = UDim2.fromScale(0.7, 0.55), Parent = card })
	chairIcon(art, skin)
	text({ Text = skin.Name, Position = UDim2.fromScale(0.04, 0.62), Size = UDim2.fromScale(0.92, 0.18), Parent = card })
	text({ Text = string.upper(skin.Rarity), Position = UDim2.fromScale(0.1, 0.8), Size = UDim2.fromScale(0.8, 0.13), TextColor3 = rarity.Color, Parent = card })
	return card
end

-- ===== The window =====
local window = UI.Make("Frame", {
	Name = "Store",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(840, 520),
	BackgroundColor3 = NAVY,
	Visible = false,
	ZIndex = 30,
	Parent = UI.Root,
})
UI.Corner(window, 18)
UI.Stroke(window, 5, NAVY_DARK)
local titleLabel = text({ Text = "🛒 Store", Position = UDim2.fromOffset(20, 10), Size = UDim2.fromOffset(300, 48), TextXAlignment = Enum.TextXAlignment.Left, Parent = window })
local coinsBox = UI.Make("Frame", { BackgroundColor3 = NAVY_DARK, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -76, 0, 14), Size = UDim2.fromOffset(170, 40), Parent = window })
UI.Corner(coinsBox, 10)
coinIcon(coinsBox, UDim2.fromOffset(6, 5), 30)
local coinsText = text({ Text = "0", Position = UDim2.fromOffset(42, 4), Size = UDim2.new(1, -50, 1, -8), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = C.Gold, Parent = coinsBox })
local closeButton = UI.Button({ Text = "X", Color = C.Red, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 12), Size = UDim2.fromOffset(48, 44), Parent = window }, function()
	Shop.Close()
end)

local pages = {}
local tabs = {}
local function showTab(name)
	for tabName, page in pages do
		page.Visible = tabName == name
		tabs[tabName].BackgroundTransparency = tabName == name and 0 or 0.45
	end
	titleLabel.Text = name == "Crates" and "🛒 Store" or name == "Robux" and "💎 Robux Shop" or "🎒 Inventory"
end
tabs.Crates = UI.Button({ Name = "CratesTab", Text = "📦 CRATES", Color = C.Orange, Position = UDim2.fromOffset(20, 66), Size = UDim2.fromOffset(200, 46), Parent = window }, function()
	showTab("Crates")
end)
tabs.Inventory = UI.Button({ Name = "InventoryTab", Text = "🎒 INVENTORY", Color = C.Purple, Position = UDim2.fromOffset(232, 66), Size = UDim2.fromOffset(220, 46), Parent = window }, function()
	showTab("Inventory")
end)
tabs.Robux = UI.Button({ Name = "RobuxTab", Text = "💎 ROBUX", Color = C.Blue, Position = UDim2.fromOffset(464, 66), Size = UDim2.fromOffset(200, 46), Parent = window }, function()
	showTab("Robux")
end)
for name in tabs do
	pages[name] = UI.Make("Frame", { Name = name .. "Page", BackgroundColor3 = NAVY_LIGHT, Position = UDim2.fromOffset(16, 124), Size = UDim2.new(1, -32, 1, -140), Visible = false, Parent = window })
	UI.Corner(pages[name], 14)
end

-- ===== Crates page =====
local opening = false
local openCrate -- (below)
local infoLabel = text({
	Text = "",
	Position = UDim2.new(0, 12, 1, -62),
	Size = UDim2.new(1, -24, 0, 54),
	TextWrapped = true,
	Font = Enum.Font.GothamBold,
	Parent = pages.Crates,
})
local function showContents(crate)
	local chances = Crates.Chances(crate)
	local byRarity = {}
	for _, id in crate.Skins do
		local rarity = Crates.Skins[id].Rarity
		byRarity[rarity] = (byRarity[rarity] or 0) + chances[id]
	end
	local parts = {}
	for _, rarity in { "Common", "Rare", "Epic", "Legendary" } do
		if byRarity[rarity] then
			table.insert(parts, rarity .. " " .. (math.floor(byRarity[rarity] * 1000 + 0.5) / 10) .. "%")
		end
	end
	local names = {}
	for _, id in crate.Skins do
		table.insert(names, Crates.Skins[id].Name)
	end
	infoLabel.Text = crate.Name .. ":  " .. table.concat(parts, "  ·  ") .. "  ·  Duplicates give " .. crate.Refund .. " coins back\n" .. table.concat(names, ", ")
end

-- The crate pictures: plain wood, shiny gold, then an animated galaxy
local function crateArt(parent, crate)
	local box = UI.Make("TextButton", { Text = "", AutoButtonColor = false, ClipsDescendants = true, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 62), Size = UDim2.fromOffset(118, 118), Selectable = false, ZIndex = 2, Parent = parent })
	UI.Corner(box, 12)
	if crate.Tier == 1 then
		-- a wooden crate with planks and nails
		box.BackgroundColor3 = Color3.fromRGB(175, 115, 65)
		UI.Stroke(box, 5, Color3.fromRGB(105, 62, 30))
		for _, y in { 0.1, 0.9 } do
			UI.Make("Frame", { BackgroundColor3 = Color3.fromRGB(125, 78, 40), BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, y), Size = UDim2.new(1, 0, 0.14, 0), ZIndex = 2, Parent = box })
		end
		UI.Make("Frame", { BackgroundColor3 = Color3.fromRGB(125, 78, 40), BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(130, 14), Rotation = -45, ZIndex = 2, Parent = box })
		for _, c in { { 0.1, 0.1 }, { 0.9, 0.1 }, { 0.1, 0.9 }, { 0.9, 0.9 } } do
			local nail = UI.Make("Frame", { BackgroundColor3 = Color3.fromRGB(200, 200, 210), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(c[1], c[2]), Size = UDim2.fromOffset(7, 7), ZIndex = 3, Parent = box })
			UI.Corner(nail, 4)
		end
	elseif crate.Tier == 2 then
		-- a shiny golden crate with straps, a big ruby and a shine sweeping across it
		box.BackgroundColor3 = Color3.new(1, 1, 1)
		UI.Make("UIGradient", { Color = ColorSequence.new(Color3.fromRGB(255, 235, 130), Color3.fromRGB(215, 145, 20)), Rotation = 45, Parent = box })
		UI.Stroke(box, 5, Color3.fromRGB(255, 245, 190))
		for _, x in { 0.25, 0.75 } do
			UI.Make("Frame", { BackgroundColor3 = Color3.fromRGB(170, 105, 15), BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(x, 0.5), Size = UDim2.new(0.12, 0, 1, 0), ZIndex = 2, Parent = box })
		end
		local gem = UI.Make("Frame", { BackgroundColor3 = Color3.fromRGB(230, 30, 70), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(40, 40), Rotation = 45, ZIndex = 3, Parent = box })
		UI.Corner(gem, 6)
		UI.Stroke(gem, 3, Color3.fromRGB(255, 240, 200))
		local shine = UI.Make("Frame", { BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.55, BorderSizePixel = 0, Size = UDim2.new(0.18, 0, 1, 0), ZIndex = 4, Parent = box })
		table.insert(shines, { Frame = shine, Period = 2.2 })
	else
		-- a galaxy crate: swirling space colors, twinkling stars, a ringed planet
		box.BackgroundColor3 = Color3.new(1, 1, 1)
		galaxyGradient(box, 60)
		local edge = UI.Stroke(box, 5, Color3.new(1, 1, 1))
		local edgeGradient = UI.Make("UIGradient", { Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(80, 220, 255)),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 90, 230)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(80, 220, 255)),
		}), Parent = edge })
		table.insert(spinners, { Gradient = edgeGradient, Speed = 120 })
		stars(box, 16)
		local planet = UI.Make("Frame", { BackgroundColor3 = Color3.fromRGB(255, 150, 90), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.52), Size = UDim2.fromOffset(46, 46), ZIndex = 3, Parent = box })
		UI.Corner(planet, 23)
		UI.Make("UIGradient", { Color = ColorSequence.new(Color3.fromRGB(255, 220, 140), Color3.fromRGB(230, 70, 120)), Rotation = 60, Parent = planet })
		local ring = UI.Make("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.52), Size = UDim2.fromOffset(82, 22), Rotation = -18, ZIndex = 4, Parent = box })
		UI.Corner(ring, 11)
		UI.Stroke(ring, 3, Color3.fromRGB(240, 230, 255))
	end
	return box
end

local firstPurchase = nil
local TIER_STROKES = { Color3.fromRGB(150, 95, 50), Color3.fromRGB(255, 205, 60), Color3.new(1, 1, 1) }
for i, crate in Crates.List do
	local card = UI.Make("Frame", { BackgroundColor3 = CARD, Position = UDim2.fromOffset(12 + (i - 1) * 266, 12), Size = UDim2.fromOffset(252, 248), Parent = pages.Crates })
	UI.Corner(card, 14)
	local stroke = UI.Stroke(card, 4, TIER_STROKES[crate.Tier])
	if crate.Tier == 2 then
		UI.Make("UIGradient", { Color = ColorSequence.new(Color3.fromRGB(90, 80, 60), CARD), Rotation = 90, Parent = card })
	elseif crate.Tier == 3 then
		card.BackgroundColor3 = Color3.fromRGB(150, 150, 170)
		galaxyGradient(card, 20)
		stars(card, 12)
		local strokeGradient = UI.Make("UIGradient", { Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(80, 220, 255)),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 90, 230)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(80, 220, 255)),
		}), Parent = stroke })
		table.insert(spinners, { Gradient = strokeGradient, Speed = 90 })
		local badge = text({ Text = "ANIMATED!", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 8), Size = UDim2.fromOffset(90, 20), TextColor3 = Color3.fromRGB(140, 240, 255), ZIndex = 3, Parent = card })
		badge.Rotation = 8
	end
	text({ Text = "TIER " .. crate.Tier, Position = UDim2.fromOffset(8, 6), Size = UDim2.new(1, -16, 0, 20), TextColor3 = TIER_STROKES[crate.Tier], ZIndex = 2, Parent = card })
	text({ Text = crate.Name, Position = UDim2.fromOffset(8, 26), Size = UDim2.new(1, -16, 0, 30), ZIndex = 2, Parent = card })
	local box = crateArt(card, crate)
	box.MouseEnter:Connect(function()
		showContents(crate)
	end)
	box.Activated:Connect(function()
		showContents(crate)
	end)
	-- price and button
	local priceText = Format.Number(crate.Price)
	coinIcon(card, UDim2.new(0.5, -54, 0, 186), 26).ZIndex = 2
	text({ Text = priceText, Position = UDim2.new(0.5, -22, 0, 184), Size = UDim2.fromOffset(90, 30), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = C.Gold, ZIndex = 2, Parent = card })
	local buy = UI.Button({ Name = i == 1 and "FirstPurchase" or ("Purchase" .. crate.Tier), Text = "PURCHASE", Color = C.Green, Position = UDim2.new(0, 12, 1, -46), Size = UDim2.new(1, -24, 0, 38), ZIndex = 2, Parent = card }, function()
		openCrate(crate)
	end)
	buy.MouseEnter:Connect(function()
		showContents(crate)
	end)
	buy.SelectionGained:Connect(function()
		showContents(crate)
	end)
	if i == 1 then
		firstPurchase = buy
	end
end
showContents(Crates.List[1])

-- ===== Robux page: coin packs and game passes =====
-- Pressing a button opens Roblox's own buy window. The server gives the coins/pass once Roblox says you paid.
local localPlayer = Players.LocalPlayer
local firstPack = nil
local function robuxButton(parent, name, robux)
	return UI.Button({ Name = name, Text = "R$ " .. Format.Number(robux), Color = C.Green, Position = UDim2.new(0, 10, 1, -44), Size = UDim2.new(1, -20, 0, 36), ZIndex = 2, Parent = parent })
end
-- shows the real price from Roblox (the Config one is just until it loads)
local function realPrice(button, id, infoType)
	task.spawn(function()
		local ok, info = pcall(MarketplaceService.GetProductInfo, MarketplaceService, id, infoType)
		if ok and info and info.PriceInRobux and button.Text:sub(1, 2) == "R$" then
			button.Text = "R$ " .. Format.Number(info.PriceInRobux)
		end
	end)
end
local function comingSoon(button)
	button.Text = "COMING SOON"
	button.BackgroundColor3 = C.Grey
end

local baseRate = Config.CoinPacks[1].Coins / Config.CoinPacks[1].Robux
for i, pack in Config.CoinPacks do
	local card = UI.Make("Frame", { BackgroundColor3 = CARD, Position = UDim2.fromOffset(12 + (i - 1) * 198, 12), Size = UDim2.fromOffset(186, 170), Parent = pages.Robux })
	UI.Corner(card, 14)
	UI.Stroke(card, 4, C.Gold)
	UI.Make("UIGradient", { Color = ColorSequence.new(Color3.fromRGB(110, 90, 40), CARD), Rotation = 90, Parent = card })
	-- a pile of coins that gets bigger with the pack
	for c = 1, i + 1 do
		local size = 30 + i * 2
		coinIcon(card, UDim2.new(0.5, -size / 2 + (c - (i + 2) / 2) * 16, 0, 14 + (c % 2) * 8), size).ZIndex = 2
	end
	text({ Text = "+" .. Format.Number(pack.Coins), Position = UDim2.fromOffset(8, 64), Size = UDim2.new(1, -16, 0, 32), TextColor3 = C.Gold, ZIndex = 2, Parent = card })
	text({ Text = pack.Name, Position = UDim2.fromOffset(8, 96), Size = UDim2.new(1, -16, 0, 22), ZIndex = 2, Parent = card })
	local bonus = math.floor((pack.Coins / pack.Robux / baseRate - 1) * 100 + 0.5)
	if bonus >= 5 then
		local badge = text({ Text = "+" .. bonus .. "% MORE!", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -4, 0, 4), Size = UDim2.fromOffset(100, 20), TextColor3 = Color3.fromRGB(120, 255, 140), ZIndex = 3, Parent = card })
		badge.Rotation = 8
	end
	local button = robuxButton(card, "CoinPack" .. i, pack.Robux)
	if pack.Id == 0 then
		comingSoon(button)
	else
		realPrice(button, pack.Id, Enum.InfoType.Product)
	end
	button.Activated:Connect(function()
		if pack.Id == 0 then
			Notify.Toast("This coin pack isn't for sale yet!", "info")
			return
		end
		MarketplaceService:PromptProductPurchase(localPlayer, pack.Id)
	end)
	if i == 1 then
		firstPack = button
	end
end

local passButtons = {} -- [key] = button
for i, key in { "DoubleCoins", "VIP" } do
	local pass = Config.GamePasses[key]
	local card = UI.Make("Frame", { BackgroundColor3 = Color3.new(1, 1, 1), Position = UDim2.fromOffset(12 + (i - 1) * 396, 194), Size = UDim2.fromOffset(384, 170), Parent = pages.Robux })
	UI.Corner(card, 14)
	local stroke = UI.Stroke(card, 4, Color3.new(1, 1, 1))
	local look = key == "VIP"
		and ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(30, 90, 170)), ColorSequenceKeypoint.new(0.5, Color3.fromRGB(60, 170, 220)), ColorSequenceKeypoint.new(1, Color3.fromRGB(30, 90, 170)) })
		or ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(170, 110, 20)), ColorSequenceKeypoint.new(0.5, Color3.fromRGB(240, 180, 40)), ColorSequenceKeypoint.new(1, Color3.fromRGB(170, 110, 20)) })
	local gradient = UI.Make("UIGradient", { Color = look, Parent = card })
	table.insert(spinners, { Gradient = gradient, Speed = 25 })
	UI.Make("UIGradient", { Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), key == "VIP" and Color3.fromRGB(120, 235, 255) or C.Gold), Parent = stroke })
	stars(card, 8)
	-- the picture: a big 2x coin, or the Diamond VIP chair
	local art = UI.Make("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 16), Size = UDim2.fromOffset(110, 110), ZIndex = 2, Parent = card })
	if key == "VIP" then
		chairIcon(art, Crates.Skins.DiamondVIP)
		text({ Text = "👑", Position = UDim2.fromScale(0.25, -0.2), Size = UDim2.fromScale(0.5, 0.35), ZIndex = 3, Parent = art })
	else
		local coin = coinIcon(art, UDim2.fromOffset(5, 5), 100)
		coin:FindFirstChildOfClass("TextLabel").Text = "2x"
	end
	text({ Text = pass.Name, Position = UDim2.fromOffset(132, 10), Size = UDim2.new(1, -144, 0, 38), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 2, Parent = card })
	text({ Text = pass.Description, Position = UDim2.fromOffset(132, 48), Size = UDim2.new(1, -144, 0, 70), TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, Font = Enum.Font.GothamBold, TextScaled = false, TextSize = 15, ZIndex = 2, Parent = card })
	local button = robuxButton(card, "Pass" .. key, pass.Robux)
	if pass.Id == 0 then
		comingSoon(button)
	else
		realPrice(button, pass.Id, Enum.InfoType.GamePass)
	end
	button.Activated:Connect(function()
		if localPlayer:GetAttribute(key) == true then
			Notify.Toast("You already own " .. pass.Name .. "!", "good")
		elseif pass.Id == 0 then
			Notify.Toast("This pass isn't for sale yet!", "info")
		else
			MarketplaceService:PromptGamePassPurchase(localPlayer, pass.Id)
		end
	end)
	passButtons[key] = button
	local function showOwned()
		if localPlayer:GetAttribute(key) == true then
			button.Text = "OWNED ✓"
			button.BackgroundColor3 = C.Grey
		end
	end
	localPlayer:GetAttributeChangedSignal(key):Connect(showOwned)
	showOwned()
end

-- ===== Inventory page =====
local collectedLabel = text({ Text = "", Position = UDim2.fromOffset(14, 8), Size = UDim2.new(1, -28, 0, 30), TextXAlignment = Enum.TextXAlignment.Left, Parent = pages.Inventory })
local grid = UI.Make("ScrollingFrame", {
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	Position = UDim2.fromOffset(10, 44),
	Size = UDim2.new(1, -20, 1, -54),
	CanvasSize = UDim2.new(),
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	ScrollBarThickness = 8,
	Parent = pages.Inventory,
})
UI.Make("UIGridLayout", { CellSize = UDim2.fromOffset(142, 178), CellPadding = UDim2.fromOffset(10, 10), SortOrder = Enum.SortOrder.LayoutOrder, Parent = grid })
local skinButtons = {} -- [skinId] = { Card, Button, Lock }
local firstEquip = nil
for order, id in Crates.SortedSkinIds() do
	local card = skinCard(grid, id, UDim2.fromOffset(142, 178))
	card.LayoutOrder = id == Crates.Default and 0 or order
	local button = UI.Button({ Name = "Equip", Text = "EQUIP", Color = C.Green, Position = UDim2.new(0, 8, 1, -4), AnchorPoint = Vector2.new(0, 1), Size = UDim2.new(1, -16, 0, 34), ZIndex = 3, Parent = card }, function()
		local result = Net.Ask("EquipSkin", id)
		if result.Ok then
			Notify.Toast("Equipped the " .. Crates.Skins[id].Name .. " chair! Sit at a table to show it off.", "good")
		else
			Notify.Toast(result.Error or "Couldn't equip.", "error")
		end
	end)
	-- not owned yet: a dark cover with a lock
	local lock = UI.Make("Frame", { BackgroundColor3 = NAVY_DARK, BackgroundTransparency = 0.25, Size = UDim2.fromScale(1, 1), ZIndex = 4, Parent = card })
	UI.Corner(lock, 12)
	text({ Text = "🔒", Position = UDim2.fromScale(0.3, 0.12), Size = UDim2.fromScale(0.4, 0.3), ZIndex = 5, Parent = lock })
	local from = "?"
	for _, crate in Crates.List do
		if table.find(crate.Skins, id) then
			from = crate.Name
		end
	end
	local pass = Crates.Skins[id].Pass and Config.GamePasses[Crates.Skins[id].Pass]
	text({ Text = pass and ("Comes with the\n" .. pass.Name .. " pass 💎") or ("Find it in:\n" .. from), Position = UDim2.fromScale(0.06, 0.5), Size = UDim2.fromScale(0.88, 0.3), TextWrapped = true, ZIndex = 5, Parent = lock })
	skinButtons[id] = { Card = card, Button = button, Lock = lock }
	if id == Crates.Default then
		firstEquip = button
	end
end

local function refresh(p)
	if not p then
		return
	end
	coinsText.Text = Format.Number(p.Coins)
	local owned, total = 0, 0
	for id, entry in skinButtons do
		local has = id == Crates.Default or (p.Skins and p.Skins[id]) == true
		total += 1
		if has then
			owned += 1
		end
		entry.Lock.Visible = not has
		entry.Button.Visible = has
		local equipped = p.ChairSkin == id
		entry.Button.Text = equipped and "EQUIPPED" or "EQUIP"
		entry.Button.BackgroundColor3 = equipped and C.Grey or C.Green
	end
	collectedLabel.Text = "Chair skins collected: " .. owned .. " / " .. total .. "   ·   Sit at a lobby table to show yours off!"
end
Net.ProfileChanged.Event:Connect(refresh)
refresh(Net.Data)

-- ===== Opening a crate: the spinning reel =====
local overlay = UI.Make("Frame", { Name = "CrateOpening", BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.45, Size = UDim2.fromScale(1, 1), Visible = false, ZIndex = 50, Parent = UI.Root })
local reelPanel = UI.Make("Frame", { BackgroundColor3 = NAVY, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(680, 380), Parent = overlay })
UI.Corner(reelPanel, 18)
UI.Stroke(reelPanel, 5, NAVY_DARK)
local reelTitle = text({ Text = "", Position = UDim2.fromOffset(20, 12), Size = UDim2.new(1, -40, 0, 44), Parent = reelPanel })
local reelWindow = UI.Make("Frame", { BackgroundColor3 = NAVY_DARK, ClipsDescendants = true, Position = UDim2.fromOffset(20, 66), Size = UDim2.new(1, -40, 0, 170), Parent = reelPanel })
UI.Corner(reelWindow, 12)
local strip = UI.Make("Frame", { BackgroundTransparency = 1, Size = UDim2.new(0, 0, 1, 0), Parent = reelWindow })
local marker = UI.Make("Frame", { BackgroundColor3 = C.Gold, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.new(0, 5, 1, 0), ZIndex = 5, Parent = reelWindow })
UI.Stroke(marker, 1)
local resultLabel = text({ Text = "", Position = UDim2.fromOffset(20, 244), Size = UDim2.new(1, -40, 0, 50), Parent = reelPanel })
local lastCrate, lastSkin = nil, nil
local equipButton = UI.Button({ Name = "EquipWon", Text = "EQUIP", Color = C.Green, Position = UDim2.new(0, 20, 1, -70), Size = UDim2.fromOffset(190, 54), Visible = false, Parent = reelPanel }, function()
	if lastSkin then
		local result = Net.Ask("EquipSkin", lastSkin)
		if result.Ok then
			Notify.Toast("Equipped the " .. Crates.Skins[lastSkin].Name .. " chair!", "good")
		end
	end
end)
local againButton = UI.Button({ Name = "OpenAnother", Text = "OPEN ANOTHER", Color = C.Orange, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 1, -70), Size = UDim2.fromOffset(220, 54), Visible = false, Parent = reelPanel }, function()
	if lastCrate then
		openCrate(lastCrate)
	end
end)
local doneButton = UI.Button({ Name = "DoneOpening", Text = "DONE", Color = C.Blue, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -20, 1, -70), Size = UDim2.fromOffset(150, 54), Visible = false, Parent = reelPanel }, function()
	overlay.Visible = false
	UI.Select(firstPurchase)
end)

local CELL, GAP, COUNT, WIN_AT = 120, 10, 40, 34
local rng = Random.new()
openCrate = function(crate)
	if opening then
		return
	end
	opening = true
	local result = Net.Ask("BuyCrate", crate.Id)
	if not result.Ok then
		opening = false
		Notify.Toast(result.Error or "Couldn't buy that crate.", "error")
		return
	end
	lastCrate, lastSkin = crate, result.Skin
	-- fill the reel with random skins from the crate, with the real prize at WIN_AT
	strip:ClearAllChildren()
	for i = 1, COUNT do
		local id = i == WIN_AT and result.Skin or Crates.Roll(crate, rng)
		local card = skinCard(strip, id, UDim2.fromOffset(CELL, 150))
		card.Position = UDim2.fromOffset((i - 1) * (CELL + GAP), 10)
	end
	strip.Position = UDim2.fromOffset(0, 0)
	reelTitle.Text = "Opening " .. crate.Name .. "..."
	resultLabel.Text = ""
	equipButton.Visible, againButton.Visible, doneButton.Visible = false, false, false
	overlay.Visible = true
	UI.PopIn(reelPanel)
	local windowWidth = 640
	local target = windowWidth / 2 - ((WIN_AT - 1) * (CELL + GAP) + CELL / 2) + rng:NextInteger(-CELL // 2 + 8, CELL // 2 - 8)
	local tween = UI.Tween(strip, 4, { Position = UDim2.fromOffset(target, 0) }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
	tween.Completed:Wait()
	local skin = Crates.Skins[result.Skin]
	local rarity = Crates.Rarities[skin.Rarity]
	reelTitle.Text = result.New and "NEW CHAIR!" or "You got..."
	resultLabel.Text = skin.Name .. "  (" .. skin.Rarity .. ")" .. (result.New and "" or ("  ·  already yours: +" .. result.Refund .. " coins"))
	resultLabel.TextColor3 = rarity.Color
	UI.PopIn(resultLabel)
	equipButton.Visible = Net.Data == nil or Net.Data.ChairSkin ~= result.Skin
	againButton.Visible, doneButton.Visible = true, true
	UI.Select(againButton)
	opening = false
end

-- ===== Open / close =====
function Shop.Open(tab)
	showTab(tab or "Crates")
	if not window.Visible then
		UI.PopIn(window)
	end
	UI.Select(tab == "Inventory" and firstEquip or tab == "Robux" and firstPack or firstPurchase)
end

function Shop.Close()
	window.Visible = false
	if not opening then
		overlay.Visible = false
	end
	UI.Deselect()
end

function Shop.IsOpen()
	return window.Visible or overlay.Visible
end

ContextActionService:BindAction("MW_CloseStore", function(_, state)
	if state == Enum.UserInputState.Begin and Shop.IsOpen() and not opening then
		if overlay.Visible then
			overlay.Visible = false
			UI.Select(firstPurchase)
		else
			Shop.Close()
		end
		return Enum.ContextActionResult.Sink
	end
	return Enum.ContextActionResult.Pass
end, false, Enum.KeyCode.ButtonB)

Shop.Window, Shop.CloseButton, Shop.PassButtons = window, closeButton, passButtons
return Shop
