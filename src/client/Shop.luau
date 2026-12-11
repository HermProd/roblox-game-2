-- The Store (chair crates) and the Inventory (your chair skins), in one window with two tabs.
-- Buying a crate asks the server, which takes the coins and rolls the skin; then the client plays a
-- spinning reel that lands on what you got.
local ContextActionService = game:GetService("ContextActionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UI = require(script.Parent.UI)
local Net = require(script.Parent.Net)
local Notify = require(script.Parent.Notify)
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Format = require(Shared:WaitForChild("Format"))
local Crates = require(Shared:WaitForChild("Crates"))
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
	if skin.Effect then
		local shine = text({ Text = skin.Effect == "Fire" and "🔥" or "✨", Position = UDim2.fromScale(0.68, -0.05), Size = UDim2.fromScale(0.35, 0.35), Parent = holder })
		shine.TextStrokeTransparency = 1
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
	UI.Make("UIGradient", { Color = ColorSequence.new(rarity.Color:Lerp(CARD, 0.55), CARD), Rotation = 90, Parent = card })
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
	titleLabel.Text = name == "Crates" and "🛒 Store" or "🎒 Inventory"
end
tabs.Crates = UI.Button({ Name = "CratesTab", Text = "📦 CRATES", Color = C.Orange, Position = UDim2.fromOffset(20, 66), Size = UDim2.fromOffset(200, 46), Parent = window }, function()
	showTab("Crates")
end)
tabs.Inventory = UI.Button({ Name = "InventoryTab", Text = "🎒 INVENTORY", Color = C.Purple, Position = UDim2.fromOffset(232, 66), Size = UDim2.fromOffset(220, 46), Parent = window }, function()
	showTab("Inventory")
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
	local parts = {}
	local seen = {}
	for _, id in crate.Skins do
		local rarity = Crates.Skins[id].Rarity
		if not seen[rarity] then
			seen[rarity] = 0
		end
		seen[rarity] += chances[id]
	end
	for _, rarity in { "Common", "Rare", "Epic", "Legendary" } do
		if seen[rarity] then
			table.insert(parts, rarity .. " " .. (math.floor(seen[rarity] * 1000 + 0.5) / 10) .. "%")
		end
	end
	local names = {}
	for _, id in crate.Skins do
		table.insert(names, Crates.Skins[id].Name)
	end
	infoLabel.Text = crate.Name .. ":  " .. table.concat(parts, "  ·  ") .. "\n" .. (crate.Mystery and "Any chair from any crate, plus Frosty, Midnight and Galaxy!" or table.concat(names, ", ")) .. "  ·  Duplicates give " .. Crates.DuplicateRefund .. " coins back"
end

local firstPurchase = nil
for i, crate in Crates.List do
	local card = UI.Make("Frame", { BackgroundColor3 = CARD, Position = UDim2.fromOffset(12 + (i - 1) * 198, 12), Size = UDim2.fromOffset(186, 248), Parent = pages.Crates })
	UI.Corner(card, 14)
	UI.Stroke(card, 4, crate.Color)
	text({ Text = crate.Name, Position = UDim2.fromOffset(8, 6), Size = UDim2.new(1, -16, 0, 30), Parent = card })
	-- the crate: a colored box with a diagonal plank (or a big "?")
	local box = UI.Make("TextButton", { Text = "", AutoButtonColor = false, BackgroundColor3 = crate.Color, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 42), Size = UDim2.fromOffset(104, 104), Selectable = false, Parent = card })
	UI.Corner(box, 10)
	UI.Stroke(box, 5, crate.Dark)
	for _, y in { 0.12, 0.88 } do
		UI.Make("Frame", { BackgroundColor3 = crate.Dark, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, y), Size = UDim2.new(1, 0, 0, 5), Parent = box })
	end
	if crate.Mystery then
		text({ Text = "?", Size = UDim2.fromScale(1, 1), Parent = box })
	else
		UI.Make("Frame", { BackgroundColor3 = crate.Dark, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(120, 12), Rotation = -45, Parent = box })
	end
	box.MouseEnter:Connect(function()
		showContents(crate)
	end)
	box.Activated:Connect(function()
		showContents(crate)
	end)
	-- price and button
	coinIcon(card, UDim2.new(0.5, -48, 0, 156), 30)
	text({ Text = tostring(Crates.Price), Position = UDim2.new(0.5, -12, 0, 154), Size = UDim2.fromOffset(70, 34), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = C.Gold, Parent = card })
	local buy = UI.Button({ Name = i == 1 and "FirstPurchase" or "Purchase", Text = "PURCHASE", Color = C.Green, Position = UDim2.new(0, 10, 1, -54), Size = UDim2.new(1, -20, 0, 44), Parent = card }, function()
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
	local from = "Mystery"
	for _, crate in Crates.List do
		if not crate.Mystery and table.find(crate.Skins, id) then
			from = crate.Name
		end
	end
	text({ Text = "Find it in:\n" .. (from == "Mystery" and "Mystery Chairs" or from), Position = UDim2.fromScale(0.06, 0.5), Size = UDim2.fromScale(0.88, 0.3), TextWrapped = true, ZIndex = 5, Parent = lock })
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
	UI.Select(tab == "Inventory" and firstEquip or firstPurchase)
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

Shop.Window, Shop.CloseButton = window, closeButton
return Shop
