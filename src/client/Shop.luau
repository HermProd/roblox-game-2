-- The SHOP window (crates first, then everything that costs Robux below them, in one scrolling page)
-- and the separate INVENTORY window (only what you own: chairs, perks, streak).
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
local orbits = {} -- { Frame, Phase } (little orbs circling a chair picture)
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
		for _, o in orbits do
			local a = t * 1.6 + o.Phase
			o.Frame.Position = UDim2.fromScale(0.5 + math.cos(a) * 0.48, 0.45 + math.sin(a) * 0.16)
			o.Frame.ZIndex = math.sin(a) > 0 and 3 or 1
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
			prune(orbits, "Frame")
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

-- A little drawing of a chair in a skin's colors (Tier 3 / VIP: their new chair model)
local GOLD_TRIM = Color3.fromRGB(255, 215, 70)
local function diamondShape(parent, color, x, y, size, z)
	local d = UI.Make("Frame", { BackgroundColor3 = color, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(x, y), Size = UDim2.fromScale(size, size), SizeConstraint = Enum.SizeConstraint.RelativeYY, Rotation = 45, ZIndex = z or 2, Parent = parent })
	UI.Stroke(d, 2, NAVY_DARK)
	return d
end
local function chairIcon(parent, skin)
	local holder = UI.Make("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = parent })
	local model = {}
	for _, piece in skin.Model or {} do
		model[piece] = true
	end
	if model.Wings then
		for _, side in { -1, 1 } do
			for f = 1, 3 do
				local wing = UI.Make("Frame", { BackgroundColor3 = skin.Back, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5 + side * 0.26, 0.42), Size = UDim2.fromScale(0.12, 0.5 - f * 0.08), Rotation = side * (20 + f * 22), ZIndex = 1, Parent = holder })
				UI.Corner(wing, 8)
				UI.Stroke(wing, 2, NAVY_DARK)
			end
		end
	end
	local backTop = model.Throne and -0.02 or 0.05
	local back = UI.Make("Frame", { BackgroundColor3 = skin.Back, Position = UDim2.fromScale(0.22, backTop), Size = UDim2.fromScale(0.56, 0.5 - backTop), ZIndex = 2, Parent = holder })
	UI.Corner(back, 6)
	UI.Stroke(back, 2, NAVY_DARK)
	if model.Throne then
		for _, x in { 0.3, 0.5, 0.7 } do
			diamondShape(holder, GOLD_TRIM, x, x == 0.5 and -0.06 or -0.03, x == 0.5 and 0.14 or 0.1, 3)
		end
		for _, x in { 0.08, 0.82 } do
			local arm = UI.Make("Frame", { BackgroundColor3 = skin.Back, Position = UDim2.fromScale(x, 0.4), Size = UDim2.fromScale(0.1, 0.14), ZIndex = 3, Parent = holder })
			UI.Corner(arm, 4)
			UI.Stroke(arm, 2, NAVY_DARK)
		end
	end
	if model.Halo then
		local halo = UI.Make("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, -0.16), Size = UDim2.fromScale(0.42, 0.1), ZIndex = 3, Parent = holder })
		UI.Corner(halo, 20)
		UI.Stroke(halo, 3, GOLD_TRIM)
	end
	if model.Diamond then
		diamondShape(holder, Color3.fromRGB(150, 235, 255), 0.5, -0.2, 0.16, 3)
	end
	local seat = UI.Make("Frame", { BackgroundColor3 = skin.Seat, Position = UDim2.fromScale(0.14, 0.5), Size = UDim2.fromScale(0.72, 0.16), ZIndex = 2, Parent = holder })
	UI.Corner(seat, 5)
	UI.Stroke(seat, 2, NAVY_DARK)
	if model.Hover then
		-- no legs: a ring of light under the seat
		local ring = UI.Make("Frame", { BackgroundColor3 = skin.Back, BackgroundTransparency = 0.3, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.84), Size = UDim2.fromScale(0.66, 0.1), ZIndex = 2, Parent = holder })
		UI.Corner(ring, 20)
		UI.Stroke(ring, 2, Color3.new(1, 1, 1))
		table.insert(twinkles, { Frame = ring, Phase = 0 })
	else
		for _, x in { 0.2, 0.72 } do
			UI.Make("Frame", { BackgroundColor3 = Color3.fromRGB(110, 70, 40), BorderSizePixel = 0, Position = UDim2.fromScale(x, 0.66), Size = UDim2.fromScale(0.08, 0.3), Parent = holder })
		end
	end
	if model.Orbit then
		for i = 1, 3 do
			local orb = UI.Make("Frame", { BackgroundColor3 = i == 2 and skin.Seat or skin.Back, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromScale(0.13, 0.13), SizeConstraint = Enum.SizeConstraint.RelativeYY, Parent = holder })
			UI.Corner(orb, 20)
			UI.Stroke(orb, 2, Color3.new(1, 1, 1))
			table.insert(orbits, { Frame = orb, Phase = i / 3 * math.pi * 2 })
		end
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
	if skin.ModelName then
		local tag = text({ Text = string.upper(skin.ModelName), Position = UDim2.fromScale(0.04, 0.02), Size = UDim2.fromScale(0.6, 0.1), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromRGB(140, 240, 255), ZIndex = 4, Parent = card })
		tag.Rotation = -6
	end
	return card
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

-- The crate picture: the Blender render if it's been uploaded (Config.CrateImages), otherwise the drawn crate.
-- Returns the box (an ImageLabel or the drawn TextButton), 118 x 118, centered in `parent`.
local function crateVisual(parent, crate)
	local image = Config.CrateImages and Config.CrateImages[crate.Id]
	if image and image ~= "" then
		return UI.Make("ImageLabel", { Image = image, BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(118, 118), ScaleType = Enum.ScaleType.Fit, ZIndex = 2, Parent = parent })
	end
	local box = crateArt(parent, crate)
	box.AnchorPoint, box.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
	return box
end

-- ===== The windows =====
-- Two separate windows in the same glossy cartoon style as the side buttons:
--   SHOP      = everything you can buy: CRATES first, then ROBUX ITEMS below (one scrolling page)
--   INVENTORY = only what you already own (chairs, perks, rewards)
-- Each is a dark navy rounded panel with layered borders, a soft drop shadow, a faint checker pattern,
-- a colored name tag sticking out of the top-left (with that button's 3D icon) and a tilted red X.
local NAVY = Color3.fromRGB(24, 30, 68)
local NAVY_CHECK = Color3.fromRGB(30, 38, 82)
local OUTLINE = Color3.fromRGB(12, 10, 30)
local ROBUX_GREEN = Color3.fromRGB(60, 220, 90)
local ROBUX_IMAGE = "rbxasset://textures/ui/common/robux.png" -- Roblox's own Robux symbol
local coinsTexts = {}
local windows = {}

local function makeWindow(name, title, emoji, imageKey, accent)
	local window = UI.Make("Frame", {
		Name = name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.53),
		Size = UDim2.fromOffset(860, 560),
		BackgroundColor3 = NAVY,
		Visible = false,
		ZIndex = 30,
		Parent = UI.Root,
	})
	UI.Corner(window, 24)
	UI.Stroke(window, 6, OUTLINE)
	-- soft drop shadow (behind) and an inner colored rim (layered border)
	local shadow = UI.Make("Frame", { BackgroundColor3 = OUTLINE, BackgroundTransparency = 0.55, Position = UDim2.fromOffset(8, 12), Size = UDim2.fromScale(1, 1), ZIndex = 0, Parent = window })
	UI.Corner(shadow, 24)
	local rim = UI.Make("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(6, 6), Size = UDim2.new(1, -12, 1, -12), Parent = window })
	UI.Corner(rim, 19)
	UI.Stroke(rim, 3, accent:Lerp(Color3.new(1, 1, 1), 0.2)).Transparency = 0.35
	-- faint checker pattern + a few soft colored blobs as background decoration
	local deco = UI.Make("Frame", { BackgroundTransparency = 1, ClipsDescendants = true, Position = UDim2.fromOffset(10, 10), Size = UDim2.new(1, -20, 1, -20), Parent = window })
	for cx = 0, 21 do
		for cy = 0, 13 do
			if (cx + cy) % 2 == 0 then
				UI.Make("Frame", { BackgroundColor3 = NAVY_CHECK, BorderSizePixel = 0, Position = UDim2.fromOffset(cx * 40, cy * 40), Size = UDim2.fromOffset(40, 40), Parent = deco })
			end
		end
	end
	for i, spot in { { 0.08, 0.85, 220 }, { 0.92, 0.2, 260 }, { 0.6, 1.05, 200 } } do
		local blob = UI.Make("Frame", { BackgroundColor3 = i == 2 and accent or Color3.fromRGB(120, 90, 255), BackgroundTransparency = 0.88, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(spot[1], spot[2]), Size = UDim2.fromOffset(spot[3], spot[3]), Parent = deco })
		UI.Corner(blob, spot[3] // 2)
	end
	-- the name tag: a tilted colored plate with the 3D icon
	local tag = UI.Make("Frame", { BackgroundColor3 = accent, Position = UDim2.fromOffset(40, -26), Size = UDim2.fromOffset(250, 56), Rotation = -3, ZIndex = 3, Parent = window })
	UI.Corner(tag, 16)
	UI.Stroke(tag, 5, OUTLINE)
	UI.Make("UIGradient", { Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(170, 170, 170)), Rotation = 90, Parent = tag })
	local tagText = text({ Text = title, Position = UDim2.fromOffset(62, 4), Size = UDim2.new(1, -72, 1, -8), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 4, Parent = tag })
	tagText:FindFirstChildOfClass("UIStroke").Thickness = 4
	local image = Config.IconImages and Config.IconImages[imageKey]
	if image and image ~= "" then
		UI.Make("ImageLabel", { Image = image, BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Fit, Position = UDim2.fromOffset(-34, -30), Size = UDim2.fromOffset(100, 100), Rotation = -10, ZIndex = 5, Parent = tag })
	else
		text({ Text = emoji, Position = UDim2.fromOffset(-22, -18), Size = UDim2.fromOffset(76, 76), ZIndex = 5, Parent = tag }).Rotation = -10
	end
	-- coins (top right) and the close X
	local coinsBox = UI.Make("Frame", { BackgroundColor3 = OUTLINE, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -62, 0, 16), Size = UDim2.fromOffset(170, 40), ZIndex = 3, Parent = window })
	UI.Corner(coinsBox, 12)
	coinIcon(coinsBox, UDim2.fromOffset(6, 5), 30).ZIndex = 3
	table.insert(coinsTexts, text({ Text = "0", Position = UDim2.fromOffset(42, 4), Size = UDim2.new(1, -50, 1, -8), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = C.Gold, ZIndex = 3, Parent = coinsBox }))
	local close = UI.Button({ Name = "Close" .. name, Text = "X", Color = C.Red, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -6, 0, 6), Size = UDim2.fromOffset(60, 60), Rotation = 10, ZIndex = 5, Parent = window }, function()
		Shop.Close()
	end)
	close:FindFirstChildOfClass("UIStroke").Thickness = 4
	local body = UI.Make("Frame", { Name = "Body", BackgroundTransparency = 1, Position = UDim2.fromOffset(18, 68), Size = UDim2.new(1, -36, 1, -84), ZIndex = 2, Parent = window })
	table.insert(windows, window)
	return window, body, close
end

local window, shopBody, closeButton = makeWindow("Store", "SHOP", "🏪", "Shop", Color3.fromRGB(255, 90, 80))
local inventoryWindow, inventoryBody = makeWindow("Inventory", "INVENTORY", "🎒", "Items", Color3.fromRGB(70, 150, 255))

-- The shop is one tall page you scroll down: CRATES, then ROBUX ITEMS
local scroll = UI.Make("ScrollingFrame", {
	Name = "ShopScroll",
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	Size = UDim2.fromScale(1, 1),
	CanvasSize = UDim2.fromOffset(0, 960),
	ScrollBarThickness = 10,
	ScrollBarImageColor3 = Color3.fromRGB(255, 200, 70),
	ScrollingDirection = Enum.ScrollingDirection.Y,
	ZIndex = 2,
	Parent = shopBody,
})
local CONTENT_W = 800

-- a big section heading: a tilted colored banner with an icon, a title and a short line under it
local function sectionHeader(y, color, icon, title, subtitle)
	local banner = UI.Make("Frame", { BackgroundColor3 = color, Position = UDim2.fromOffset(6, y), Size = UDim2.fromOffset(CONTENT_W - 16, 56), ZIndex = 3, Parent = scroll })
	UI.Corner(banner, 16)
	UI.Stroke(banner, 4, OUTLINE)
	UI.Make("UIGradient", { Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(175, 175, 175)), Rotation = 90, Parent = banner })
	local shine = UI.Make("Frame", { BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.75, BorderSizePixel = 0, Position = UDim2.fromOffset(10, 5), Size = UDim2.new(1, -20, 0, 14), ZIndex = 3, Parent = banner })
	UI.Corner(shine, 7)
	local iconHolder = UI.Make("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(10, -8), Size = UDim2.fromOffset(64, 64), ZIndex = 4, Parent = banner })
	icon(iconHolder)
	local t = text({ Text = title, Position = UDim2.fromOffset(84, 4), Size = UDim2.fromOffset(300, 48), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 4, Parent = banner })
	t:FindFirstChildOfClass("UIStroke").Thickness = 3.5
	local sub = text({ Text = subtitle, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 14), Size = UDim2.fromOffset(380, 28), TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 4, Parent = banner })
	sub.Font = Enum.Font.GothamBold
	return banner
end

-- ===== SECTION 1: CRATES =====
local opening = false
local openCrate -- (below)
local floaters = {} -- { Frame, Glow, Phase, Y } (crates bobbing, glows pulsing)
local firstPurchase = nil
local TIER_STROKES = { Color3.fromRGB(205, 140, 80), Color3.fromRGB(255, 205, 60), Color3.new(1, 1, 1) }
local TIER_COLORS = { Color3.fromRGB(150, 95, 50), Color3.fromRGB(210, 150, 20), Color3.fromRGB(120, 60, 220) }
local RARITY_ORDER = { "Common", "Rare", "Epic", "Legendary" }

-- chance of each rarity in a crate (0-1)
local function rarityChances(crate)
	local chances = Crates.Chances(crate)
	local byRarity = {}
	for _, id in crate.Skins do
		local rarity = Crates.Skins[id].Rarity
		byRarity[rarity] = (byRarity[rarity] or 0) + chances[id]
	end
	return byRarity
end
local function percent(x)
	return (math.floor(x * 1000 + 0.5) / 10) .. "%"
end
-- a bar split into the rarity colors (wider = more likely)
local function rarityBar(parent, crate, position, width)
	local byRarity = rarityChances(crate)
	local bar = UI.Make("Frame", { BackgroundColor3 = OUTLINE, ClipsDescendants = true, Position = position, Size = UDim2.fromOffset(width, 14), ZIndex = 3, Parent = parent })
	UI.Corner(bar, 7)
	UI.Stroke(bar, 2, OUTLINE)
	local x = 0
	for _, rarity in RARITY_ORDER do
		local share = byRarity[rarity] or 0
		if share > 0 then
			UI.Make("Frame", { BackgroundColor3 = Crates.Rarities[rarity].Color, BorderSizePixel = 0, Position = UDim2.fromScale(x, 0), Size = UDim2.fromScale(share, 1), ZIndex = 3, Parent = bar })
			x += share
		end
	end
	return bar
end

-- The crate details window (opens when you click a crate): its chairs, the odds, and a big OPEN button
local details = UI.Make("TextButton", { Name = "CrateDetails", Text = "", AutoButtonColor = false, BackgroundColor3 = OUTLINE, BackgroundTransparency = 0.35, Size = UDim2.fromScale(1, 1), Visible = false, ZIndex = 40, Parent = window })
UI.Corner(details, 24)
-- (Active so clicks on the panel itself don't fall through to the backdrop, which closes it)
local detailsPanel = UI.Make("Frame", { Active = true, BackgroundColor3 = NAVY, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(700, 470), ZIndex = 41, Parent = details })
UI.Corner(detailsPanel, 22)
local detailsStroke = UI.Stroke(detailsPanel, 6, OUTLINE)
local detailsContent = UI.Make("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 41, Parent = detailsPanel })
local function closeDetails()
	details.Visible = false
	UI.Select(firstPurchase)
end
UI.Button({ Name = "CloseCrateDetails", Text = "X", Color = C.Red, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -6, 0, 6), Size = UDim2.fromOffset(52, 52), Rotation = 10, ZIndex = 45, Parent = detailsPanel }, closeDetails)
details.Activated:Connect(closeDetails)
local detailsOpen -- (the OPEN button of the crate shown)
local function showDetails(crate)
	for _, child in detailsContent:GetChildren() do
		child:Destroy()
	end
	detailsStroke.Color = TIER_STROKES[crate.Tier]
	local z = 42
	-- left: the crate, floating in its glow, with its name and the odds
	local glowFrame = UI.Make("Frame", { BackgroundColor3 = TIER_STROKES[crate.Tier], BackgroundTransparency = 0.5, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(150, 140), Size = UDim2.fromOffset(190, 190), ZIndex = z, Parent = detailsContent })
	UI.Corner(glowFrame, 95)
	UI.Make("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(0.7, 0.85), NumberSequenceKeypoint.new(1, 1) }), Parent = glowFrame })
	local holder = UI.Make("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(150, 140), Size = UDim2.fromOffset(150, 150), ZIndex = z + 1, Parent = detailsContent })
	local box = crateVisual(holder, crate)
	box.ZIndex = z + 1
	UI.Make("UIScale", { Scale = 1.35, Parent = box })
	table.insert(floaters, { Frame = holder, Glow = glowFrame, Phase = 0, Y = 140, X = 150, Offset = true })
	text({ Text = crate.Name, Position = UDim2.fromOffset(20, 18), Size = UDim2.fromOffset(260, 36), ZIndex = z + 2, Parent = detailsContent })
	local byRarity = rarityChances(crate)
	local y = 236
	for _, rarity in RARITY_ORDER do
		if byRarity[rarity] then
			local chip = UI.Make("Frame", { BackgroundColor3 = Crates.Rarities[rarity].Color, Position = UDim2.fromOffset(40, y), Size = UDim2.fromOffset(220, 28), ZIndex = z, Parent = detailsContent })
			UI.Corner(chip, 10)
			UI.Stroke(chip, 3, OUTLINE)
			text({ Text = rarity, Position = UDim2.fromOffset(10, 2), Size = UDim2.fromOffset(120, 24), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = z + 1, Parent = chip })
			text({ Text = percent(byRarity[rarity]), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 2), Size = UDim2.fromOffset(80, 24), TextXAlignment = Enum.TextXAlignment.Right, ZIndex = z + 1, Parent = chip })
			y += 34
		end
	end
	local refund = text({ Text = "Already have it? +" .. crate.Refund .. " coins back", Position = UDim2.fromOffset(20, y + 2), Size = UDim2.fromOffset(260, 22), ZIndex = z, Parent = detailsContent })
	refund.Font = Enum.Font.GothamBold
	-- right: every chair inside (owned ones get a check mark)
	text({ Text = "CHAIRS INSIDE", Position = UDim2.fromOffset(300, 18), Size = UDim2.fromOffset(360, 34), TextColor3 = TIER_STROKES[crate.Tier], ZIndex = z, Parent = detailsContent })
	for i, id in crate.Skins do
		local column, row = (i - 1) % 4, (i - 1) // 4
		local card = skinCard(detailsContent, id, UDim2.fromOffset(86, 108))
		card.Position = UDim2.fromOffset(300 + column * 94, 60 + row * 116)
		card.ZIndex = z
		for _, d in card:GetDescendants() do
			if d:IsA("GuiObject") then
				local current = d.ZIndex
				d.ZIndex = z + (type(current) == "number" and current or 1) -- (keeps the card's own layering, above the panel)
			end
		end
		if Net.Data and Net.Data.Skins and Net.Data.Skins[id] then
			text({ Text = "✓", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 4, 0, -6), Size = UDim2.fromOffset(28, 28), TextColor3 = ROBUX_GREEN, ZIndex = z + 3, Parent = card })
		end
	end
	-- the big OPEN button with the price
	detailsOpen = UI.Button({ Name = "OpenCrate", Text = "OPEN  ·  " .. Format.Number(crate.Price), Color = C.Green, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -18), Size = UDim2.fromOffset(340, 64), ZIndex = z + 2, Parent = detailsContent }, function()
		details.Visible = false
		openCrate(crate)
	end)
	detailsOpen:FindFirstChildOfClass("UIStroke").Thickness = 4
	coinIcon(detailsOpen, UDim2.new(1, -46, 0.5, -15), 30).ZIndex = z + 3
	UI.PopIn(detailsPanel)
	details.Visible = true
	UI.Select(detailsOpen)
end

sectionHeader(0, Color3.fromRGB(255, 150, 40), function(holder)
	local mini = UI.Make("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(64, 64), ZIndex = 5, Parent = holder })
	local box = crateVisual(mini, Crates.List[1])
	box.ZIndex = 5
	UI.Make("UIScale", { Scale = 0.5, Parent = box })
	mini.Rotation = -10
end, "CRATES", "Click a crate to see what's inside!")

local CRATE_Y = 70
for i, crate in Crates.List do
	-- the whole card is clickable (opens the crate's details); PURCHASE buys and opens it right away
	local card = UI.Make("TextButton", { Name = "Crate" .. crate.Tier, Text = "", AutoButtonColor = false, Selectable = false, BackgroundColor3 = Color3.new(1, 1, 1), Position = UDim2.fromOffset(6 + (i - 1) * 264, CRATE_Y), Size = UDim2.fromOffset(250, 336), ZIndex = 2, Parent = scroll })
	UI.Corner(card, 18)
	local stroke = UI.Stroke(card, 5, TIER_STROKES[crate.Tier])
	local cardScale = UI.Make("UIScale", { Parent = card })
	if crate.Tier == 3 then
		card.BackgroundColor3 = Color3.fromRGB(150, 150, 170)
		galaxyGradient(card, 20)
		stars(card, 12)
		local strokeGradient = UI.Make("UIGradient", { Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(80, 220, 255)),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 90, 230)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(80, 220, 255)),
		}), Parent = stroke })
		table.insert(spinners, { Gradient = strokeGradient, Speed = 90 })
		local badge = text({ Text = "BEST CHAIRS!", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 8), Size = UDim2.fromOffset(96, 20), TextColor3 = Color3.fromRGB(140, 240, 255), ZIndex = 4, Parent = card })
		badge.Rotation = 8
	else
		UI.Make("UIGradient", { Color = ColorSequence.new(TIER_COLORS[crate.Tier]:Lerp(Color3.new(1, 1, 1), 0.15), TIER_COLORS[crate.Tier]:Lerp(NAVY, 0.6)), Rotation = 90, Parent = card })
	end
	-- glossy top shine
	local shine = UI.Make("Frame", { BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.82, BorderSizePixel = 0, Position = UDim2.fromOffset(10, 6), Size = UDim2.new(1, -20, 0, 40), ZIndex = 2, Parent = card })
	UI.Corner(shine, 14)
	text({ Text = "TIER " .. crate.Tier, Position = UDim2.fromOffset(10, 8), Size = UDim2.new(1, -20, 0, 20), TextColor3 = TIER_STROKES[crate.Tier], ZIndex = 3, Parent = card })
	text({ Text = crate.Name, Position = UDim2.fromOffset(10, 28), Size = UDim2.new(1, -20, 0, 32), ZIndex = 3, Parent = card })
	-- the crate: a soft glow behind it, floating gently up and down
	local glowColor = ({ Color3.fromRGB(255, 190, 110), Color3.fromRGB(255, 220, 80), Color3.fromRGB(200, 120, 255) })[crate.Tier]
	local glowFrame = UI.Make("Frame", { BackgroundColor3 = glowColor, BackgroundTransparency = 0.5, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 132), Size = UDim2.fromOffset(160, 160), ZIndex = 2, Parent = card })
	UI.Corner(glowFrame, 80)
	UI.Make("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(0.7, 0.85), NumberSequenceKeypoint.new(1, 1) }), Parent = glowFrame })
	local holder = UI.Make("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 132), Size = UDim2.fromOffset(150, 150), ZIndex = 3, Parent = card })
	local box = crateVisual(holder, crate)
	box.ZIndex = 3
	UI.Make("UIScale", { Scale = 1.2, Parent = box })
	table.insert(floaters, { Frame = holder, Glow = glowFrame, Phase = i * 1.3, Y = 132 })
	-- rarity info: the colored odds bar, the best chance, and how many chairs
	rarityBar(card, crate, UDim2.fromOffset(20, 214), 210)
	local byRarity = rarityChances(crate)
	local info = text({ Text = #crate.Skins .. " chairs  ·  Legendary " .. percent(byRarity.Legendary or 0), Position = UDim2.fromOffset(10, 232), Size = UDim2.new(1, -20, 0, 20), TextColor3 = Crates.Rarities.Legendary.Color, ZIndex = 3, Parent = card })
	info.Font = Enum.Font.GothamBold
	-- price
	local priceRow = UI.Make("Frame", { BackgroundColor3 = OUTLINE, BackgroundTransparency = 0.2, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 256), Size = UDim2.fromOffset(140, 30), ZIndex = 3, Parent = card })
	UI.Corner(priceRow, 10)
	coinIcon(priceRow, UDim2.fromOffset(8, 3), 24).ZIndex = 4
	text({ Text = Format.Number(crate.Price), Position = UDim2.fromOffset(38, 1), Size = UDim2.new(1, -46, 1, -2), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = C.Gold, ZIndex = 4, Parent = priceRow })
	local buy = UI.Button({ Name = i == 1 and "FirstPurchase" or ("Purchase" .. crate.Tier), Text = "PURCHASE", Color = C.Green, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -8), Size = UDim2.new(1, -24, 0, 40), ZIndex = 4, Parent = card }, function()
		openCrate(crate)
	end)
	buy:FindFirstChildOfClass("UIStroke").Thickness = 4
	card.Activated:Connect(function()
		showDetails(crate)
	end)
	-- hover: the card pops up a little (smoothly)
	local function hover(on)
		UI.Tween(cardScale, 0.2, { Scale = on and 1.04 or 1 }, Enum.EasingStyle.Back)
		UI.Tween(stroke, 0.2, { Thickness = on and 7 or 5 })
	end
	card.MouseEnter:Connect(function()
		hover(true)
	end)
	card.MouseLeave:Connect(function()
		hover(false)
	end)
	buy.SelectionGained:Connect(function()
		hover(true)
	end)
	buy.SelectionLost:Connect(function()
		hover(false)
	end)
	if i == 1 then
		firstPurchase = buy
	end
end
task.spawn(function()
	while true do
		if window.Visible then
			local t = os.clock()
			for _, f in floaters do
				if f.Frame.Parent then
					local y = f.Y + math.sin(t * 2 + f.Phase) * 6
					f.Frame.Position = f.Offset and UDim2.fromOffset(f.X, y) or UDim2.new(0.5, 0, 0, y)
					f.Frame.Rotation = math.sin(t * 1.3 + f.Phase) * 3
					f.Glow.BackgroundTransparency = 0.45 + math.sin(t * 2.5 + f.Phase) * 0.15
				end
			end
			for i = #floaters, 1, -1 do
				if not floaters[i].Frame.Parent then
					table.remove(floaters, i)
				end
			end
		end
		task.wait(0.03)
	end
end)

-- ===== SECTION 2: ROBUX ITEMS =====
-- Pressing a price opens Roblox's own buy window. The server gives the coins/pass once Roblox says you paid.
-- Premium touches: floating, turning Robux symbols, a green glow around every card, a few twinkling
-- sparkles, price buttons that gently pulse and shine, cards that bounce up when you point at them, a ripple
-- when you press a price, and a big confirmation when a purchase goes through.
local localPlayer = Players.LocalPlayer
local firstPack = nil
local PRICE_GREEN = Color3.fromRGB(40, 180, 60)
local ROBUX_Y = CRATE_Y + 336 + 28
local robuxFx = { Floaters = {}, Glows = {}, Sparkles = {}, Buttons = {}, Reveal = {} }

local function shade(color, amount)
	return color:Lerp(Color3.new(0, 0, 0), amount)
end
local function robuxIcon(parent, props)
	local icon = UI.Make("ImageLabel", { Image = ROBUX_IMAGE, BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Fit, ImageColor3 = Color3.new(1, 1, 1), Parent = parent })
	for key, value in props do
		icon[key] = value
	end
	return icon
end

local robuxHeader = sectionHeader(ROBUX_Y, ROBUX_GREEN, function(holder)
	local r = robuxIcon(holder, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(52, 52), ZIndex = 5 })
	table.insert(robuxFx.Floaters, { Frame = r, Base = UDim2.fromScale(0.5, 0.5), Phase = 0, Spin = 25 })
end, "ROBUX ITEMS", "Coins and passes to power up!")
robuxHeader.Name = "RobuxSection"
-- the glowing green panel all the Robux items sit in
local robuxPanel = UI.Make("Frame", { Name = "RobuxPanel", BackgroundColor3 = Color3.fromRGB(16, 52, 40), Position = UDim2.fromOffset(6, ROBUX_Y + 66), Size = UDim2.fromOffset(CONTENT_W - 16, 398), ZIndex = 2, Parent = scroll })
UI.Corner(robuxPanel, 20)
local panelGlow = UI.Stroke(robuxPanel, 5, ROBUX_GREEN)
table.insert(robuxFx.Glows, { Stroke = panelGlow, Phase = 0 })
UI.Make("UIGradient", { Color = ColorSequence.new(Color3.fromRGB(40, 120, 80), Color3.fromRGB(14, 40, 34)), Rotation = 90, Parent = robuxPanel })
local panelDeco = UI.Make("Frame", { BackgroundTransparency = 1, ClipsDescendants = true, Size = UDim2.fromScale(1, 1), ZIndex = 2, Parent = robuxPanel })
-- big faint Robux symbols drifting in the background
for i, spot in { { 0.05, 0.15, 70 }, { 0.42, 0.04, 46 }, { 0.97, 0.55, 80 }, { 0.3, 0.97, 60 }, { 0.72, 0.9, 50 } } do
	local r = robuxIcon(panelDeco, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(spot[1], spot[2]), Size = UDim2.fromOffset(spot[3], spot[3]), ImageTransparency = 0.82, ZIndex = 2 })
	table.insert(robuxFx.Floaters, { Frame = r, Base = r.Position, Phase = i * 1.7, Spin = (i % 2 == 0 and -1 or 1) * 15 })
end

local function priceButton(parent, name, robux, props)
	-- a glow behind the button that pulses, and a shine that sweeps across it now and then
	-- (centered on the button: same spot, measured from the button's middle)
	local anchor = props.AnchorPoint or Vector2.new(0, 0)
	local size = props.Size
	local middle = props.Position + UDim2.new((0.5 - anchor.X) * size.X.Scale, (0.5 - anchor.X) * size.X.Offset, (0.5 - anchor.Y) * size.Y.Scale, (0.5 - anchor.Y) * size.Y.Offset)
	local glowBack = UI.Make("Frame", { BackgroundColor3 = ROBUX_GREEN, BackgroundTransparency = 0.6, AnchorPoint = Vector2.new(0.5, 0.5), Position = middle, Size = size, ZIndex = 3, Parent = parent })
	UI.Corner(glowBack, 14)
	local button = UI.Button({ Name = name, Text = Format.Number(robux), Color = PRICE_GREEN, ClipsDescendants = true, ZIndex = 4, Parent = parent })
	for key, value in props do
		button[key] = value
	end
	button:FindFirstChildOfClass("UIStroke").Thickness = 4
	button:FindFirstChildOfClass("UIPadding").PaddingLeft = UDim.new(0, 40)
	robuxIcon(button, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, -34, 0.5, 0), Size = UDim2.fromOffset(28, 28), ZIndex = 5 })
	UI.Make("UIGradient", { Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(190, 190, 190)), Rotation = 90, Parent = button })
	local sweep = UI.Make("Frame", { BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.6, BorderSizePixel = 0, Position = UDim2.new(-0.3, 0, -0.5, 0), Size = UDim2.new(0, 18, 2, 0), Rotation = 20, ZIndex = 5, Parent = button })
	button:SetAttribute("Robux", robux)
	-- pressing: a ripple ring grows out of the button
	button.Activated:Connect(function()
		local ring = UI.Make("Frame", { BackgroundTransparency = 1, AnchorPoint = button.AnchorPoint, Position = button.Position, Size = button.Size, ZIndex = 6, Parent = parent })
		UI.Corner(ring, 14)
		local ringStroke = UI.Stroke(ring, 4, Color3.fromRGB(190, 255, 200))
		UI.Tween(ring, 0.45, { Size = button.Size + UDim2.fromOffset(30, 24) })
		UI.Tween(ringStroke, 0.45, { Transparency = 1 })
		task.delay(0.5, function()
			ring:Destroy()
		end)
	end)
	table.insert(robuxFx.Buttons, { Button = button, Glow = glowBack, Sweep = sweep, Phase = #robuxFx.Buttons * 0.7 })
	return button
end
local function isPrice(button)
	return button:GetAttribute("Robux") ~= nil and button.Text ~= "OWNED ✓" and button.Text ~= "SOON"
end
-- the real price from Roblox (the Config one shows until it loads)
local function realPrice(button, id, infoType)
	task.spawn(function()
		local ok, info = pcall(MarketplaceService.GetProductInfo, MarketplaceService, id, infoType)
		if ok and info and info.PriceInRobux and isPrice(button) then
			button.Text = Format.Number(info.PriceInRobux)
		end
	end)
end
local function setUp(button, id, infoType)
	if id == 0 then
		button.Text = "SOON"
		button.BackgroundColor3 = C.Grey
	else
		realPrice(button, id, infoType)
	end
end
-- a bright card with a darker outline, a lighter top, a green glow around it, sparkles, and a hover bounce
local function colorCard(name, color, position, size)
	local glowRing = UI.Make("Frame", { BackgroundColor3 = ROBUX_GREEN, BackgroundTransparency = 0.75, Position = position - UDim2.fromOffset(5, 5), Size = size + UDim2.fromOffset(10, 10), ZIndex = 2, Parent = robuxPanel })
	UI.Corner(glowRing, 19)
	local card = UI.Make("TextButton", { Name = name, Text = "", AutoButtonColor = false, Selectable = false, BackgroundColor3 = Color3.new(1, 1, 1), Position = position, Size = size, ZIndex = 3, Parent = robuxPanel })
	UI.Corner(card, 16)
	local stroke = UI.Stroke(card, 4, shade(color, 0.6))
	UI.Make("UIGradient", { Color = ColorSequence.new(color:Lerp(Color3.new(1, 1, 1), 0.3), shade(color, 0.15)), Rotation = 90, Parent = card })
	local shine = UI.Make("Frame", { BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.8, BorderSizePixel = 0, Position = UDim2.fromOffset(8, 5), Size = UDim2.new(1, -16, 0, 30), ZIndex = 3, Parent = card })
	UI.Corner(shine, 12)
	table.insert(robuxFx.Glows, { Ring = glowRing, Phase = #robuxFx.Glows * 0.9 })
	for s = 1, 2 do
		local sparkle = text({ Text = "✦", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(s == 1 and 0.12 or 0.88, 0, 0, s == 1 and 16 or 46), Size = UDim2.fromOffset(16, 16), TextColor3 = Color3.fromRGB(230, 255, 210), ZIndex = 6, Parent = card })
		table.insert(robuxFx.Sparkles, { Label = sparkle, Phase = s * 1.4 + #robuxFx.Sparkles * 0.6 })
	end
	local scale = UI.Make("UIScale", { Parent = card })
	local function hover(on)
		UI.Tween(scale, 0.25, { Scale = on and 1.06 or 1 }, Enum.EasingStyle.Back)
		UI.Tween(glowRing, 0.25, { BackgroundTransparency = on and 0.35 or 0.75 })
		UI.Tween(stroke, 0.25, { Thickness = on and 6 or 4 })
	end
	card.MouseEnter:Connect(function()
		hover(true)
	end)
	card.MouseLeave:Connect(function()
		hover(false)
	end)
	-- the cards slide and fade in the first time you scroll to them
	table.insert(robuxFx.Reveal, { Card = card, Home = position, Shown = false, Glow = glowRing })
	return card, hover
end
local function bigCoin(parent, position, size, label)
	local coin = coinIcon(parent, position, size)
	coin.ZIndex = 4
	local l = coin:FindFirstChildOfClass("TextLabel")
	l.ZIndex = 4
	if label then
		l.Text = label
	end
	return coin
end
-- the price button of a card also bounces the card while it's selected (controller)
local function linkHover(button, hover)
	button.MouseEnter:Connect(function()
		hover(true)
	end)
	button.SelectionGained:Connect(function()
		hover(true)
	end)
	button.SelectionLost:Connect(function()
		hover(false)
	end)
end

local passButtons = {} -- [key] = button
local function passButton(key, button)
	local pass = Config.GamePasses[key]
	setUp(button, pass.Id, Enum.InfoType.GamePass)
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
			button:FindFirstChildOfClass("UIPadding").PaddingLeft = UDim.new(0, 8)
			for _, child in button:GetChildren() do
				if child:IsA("ImageLabel") then
					child.Visible = false
				end
			end
		end
	end
	localPlayer:GetAttributeChangedSignal(key):Connect(showOwned)
	showOwned()
end

-- the banner: 2x Coins
do
	local pass = Config.GamePasses.DoubleCoins
	local banner, hover = colorCard("DoubleCoinsCard", Color3.fromRGB(60, 210, 40), UDim2.fromOffset(14, 14), UDim2.fromOffset(756, 120))
	stars(banner, 10)
	local coin = bigCoin(banner, UDim2.fromOffset(20, 10), 100, "2x")
	coin.Rotation = -10
	text({ Text = pass.Name .. "!", Position = UDim2.fromOffset(140, 6), Size = UDim2.fromOffset(300, 54), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 4, Parent = banner })
	text({ Text = "x1", Position = UDim2.fromOffset(150, 64), Size = UDim2.fromOffset(60, 44), ZIndex = 4, Parent = banner })
	text({ Text = "➡", Position = UDim2.fromOffset(212, 68), Size = UDim2.fromOffset(44, 36), TextColor3 = Color3.fromRGB(170, 240, 255), ZIndex = 4, Parent = banner })
	text({ Text = "x2", Position = UDim2.fromOffset(258, 58), Size = UDim2.fromOffset(84, 54), TextColor3 = Color3.fromRGB(255, 225, 40), ZIndex = 4, Parent = banner })
	local about = text({ Text = pass.Description, Position = UDim2.fromOffset(350, 16), Size = UDim2.fromOffset(220, 88), TextWrapped = true, Font = Enum.Font.GothamBold, TextScaled = false, TextSize = 15, ZIndex = 4, Parent = banner })
	about.TextXAlignment = Enum.TextXAlignment.Left
	local button = priceButton(banner, "PassDoubleCoins", pass.Robux, { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -18, 1, -18), Size = UDim2.fromOffset(164, 56) })
	passButton("DoubleCoins", button)
	linkHover(button, hover)
	firstPack = button
end

-- the cards: VIP, then the coin packs (more coins per Robux in the bigger ones)
local CARD_COLORS = { Color3.fromRGB(255, 150, 20), Color3.fromRGB(40, 160, 255), Color3.fromRGB(40, 200, 120), Color3.fromRGB(160, 80, 240), Color3.fromRGB(240, 70, 110) }
local function smallCard(i, name)
	return colorCard(name, CARD_COLORS[i], UDim2.fromOffset(14 + (i - 1) * 152, 150), UDim2.fromOffset(140, 232))
end
local function cardText(card, name, about, aboutColor)
	text({ Text = name, Position = UDim2.fromOffset(6, 114), Size = UDim2.new(1, -12, 0, 28), ZIndex = 4, Parent = card })
	text({ Text = about, Position = UDim2.fromOffset(8, 142), Size = UDim2.new(1, -16, 0, 34), TextWrapped = true, Font = Enum.Font.GothamBold, TextColor3 = aboutColor or C.White, ZIndex = 4, Parent = card })
end
local productNames = {} -- [productId] = { Name, Coins } (for the confirmation)
do
	local pass = Config.GamePasses.VIP
	local card, hover = smallCard(1, "VIPCard")
	local art = UI.Make("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(25, 22), Size = UDim2.fromOffset(90, 90), ZIndex = 4, Parent = card })
	chairIcon(art, Crates.Skins.DiamondVIP)
	text({ Text = "👑", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, -18), Size = UDim2.fromOffset(56, 40), ZIndex = 6, Parent = card }).Rotation = -8
	cardText(card, pass.Name, "Diamond chair, VIP tag and 2x daily gift!")
	local button = priceButton(card, "PassVIP", pass.Robux, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -10), Size = UDim2.new(1, -20, 0, 42) })
	passButton("VIP", button)
	linkHover(button, hover)
end
local baseRate = Config.CoinPacks[1].Coins / Config.CoinPacks[1].Robux
for i, pack in Config.CoinPacks do
	local card, hover = smallCard(i + 1, "CoinPackCard" .. i)
	-- a pile of coins that gets bigger with the pack
	local count = i + 1
	for c = 1, count do
		local size = 34 + i * 3
		local row = c % 2
		bigCoin(card, UDim2.new(0.5, -size / 2 + (c - (count + 1) / 2) * 15, 0, 26 + row * 14 + (4 - i) * 6), size)
	end
	cardText(card, pack.Name, "+" .. Format.Number(pack.Coins) .. " coins", Color3.fromRGB(255, 230, 90))
	local bonus = math.floor((pack.Coins / pack.Robux / baseRate - 1) * 100 + 0.5)
	if bonus >= 5 then
		local badge = text({ Text = "+" .. bonus .. "%!", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 8, 0, -10), Size = UDim2.fromOffset(70, 28), TextColor3 = Color3.fromRGB(255, 240, 80), ZIndex = 6, Parent = card })
		badge.Rotation = 12
	end
	local button = priceButton(card, "CoinPack" .. i, pack.Robux, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -10), Size = UDim2.new(1, -20, 0, 42) })
	setUp(button, pack.Id, Enum.InfoType.Product)
	linkHover(button, hover)
	productNames[pack.Id] = pack
	button.Activated:Connect(function()
		if pack.Id == 0 then
			Notify.Toast("This coin pack isn't for sale yet!", "info")
			return
		end
		MarketplaceService:PromptProductPurchase(localPlayer, pack.Id)
	end)
end
scroll.CanvasSize = UDim2.fromOffset(0, ROBUX_Y + 66 + 398 + 16)

-- the Robux section's movement (only while the shop is open)
task.spawn(function()
	while true do
		if window.Visible then
			local t = os.clock()
			for _, f in robuxFx.Floaters do
				f.Frame.Position = f.Base + UDim2.fromOffset(0, math.sin(t * 1.5 + f.Phase) * 6)
				f.Frame.Rotation = math.sin(t * 0.8 + f.Phase) * f.Spin
			end
			for _, g in robuxFx.Glows do
				local pulse = (math.sin(t * 2.2 + g.Phase) + 1) / 2
				if g.Stroke then
					g.Stroke.Transparency = 0.1 + pulse * 0.4
				end
			end
			for _, s in robuxFx.Sparkles do
				local k = (t * 0.7 + s.Phase) % 3.2
				local twinkle = k < 0.7 and math.sin(k / 0.7 * math.pi) or 0
				s.Label.TextTransparency = 1 - twinkle
				s.Label.Rotation = k * 50
				local stroke = s.Label:FindFirstChildOfClass("UIStroke")
				if stroke then
					stroke.Transparency = 1 - twinkle * 0.6
				end
			end
			for _, b in robuxFx.Buttons do
				-- the glow behind each price breathes, and a shine sweeps across every few seconds
				local pulse = (math.sin(t * 3 + b.Phase) + 1) / 2
				b.Glow.BackgroundTransparency = 0.45 + pulse * 0.35
				b.Glow.Size = b.Button.Size + UDim2.fromOffset(6 + pulse * 8, 6 + pulse * 8)
				b.Glow.Visible = isPrice(b.Button)
				local k = (t * 0.45 + b.Phase) % 2.5
				b.Sweep.Position = UDim2.new(-0.3 + math.min(k, 1) * 1.6, 0, -0.5, 0)
			end
			-- cards slide/fade in when they scroll into view
			local okView, viewBottom = pcall(function()
				return scroll.CanvasPosition.Y + scroll.AbsoluteWindowSize.Y
			end)
			for _, r in robuxFx.Reveal do
				if not r.Shown and okView and type(viewBottom) == "number" and ROBUX_Y + 66 + r.Home.Y.Offset < viewBottom - 30 then
					r.Shown = true
					r.Card.Position = r.Home + UDim2.fromOffset(0, 40)
					r.Card.BackgroundTransparency = 0.6
					UI.Tween(r.Card, 0.45, { Position = r.Home, BackgroundTransparency = 0 }, Enum.EasingStyle.Back)
				end
			end
		end
		task.wait(0.03)
	end
end)

-- ===== The purchase confirmation: a big green "PURCHASE COMPLETE!" with Robux symbols bursting out =====
local confirm = UI.Make("Frame", { Name = "PurchaseConfirm", BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.45, Size = UDim2.fromScale(1, 1), Visible = false, ZIndex = 70, Parent = UI.Root })
local confirmPanel = UI.Make("Frame", { BackgroundColor3 = Color3.new(1, 1, 1), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(460, 250), ZIndex = 72, Parent = confirm })
UI.Corner(confirmPanel, 24)
UI.Stroke(confirmPanel, 6, OUTLINE)
UI.Make("UIGradient", { Color = ColorSequence.new(Color3.fromRGB(110, 240, 120), Color3.fromRGB(30, 150, 60)), Rotation = 90, Parent = confirmPanel })
local confirmScale = UI.Make("UIScale", { Parent = confirmPanel })
local confirmRays = UI.Make("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(700, 700), ZIndex = 71, Parent = confirm })
for r = 1, 12 do
	local bar = UI.Make("Frame", { BackgroundColor3 = Color3.fromRGB(180, 255, 170), BackgroundTransparency = 0.7, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(0, 40, 1, 0), Rotation = r * 15, ZIndex = 71, Parent = confirmRays })
	UI.Make("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.2), NumberSequenceKeypoint.new(1, 1) }), Rotation = 90, Parent = bar })
end
robuxIcon(confirmPanel, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 4), Size = UDim2.fromOffset(90, 90), Rotation = -10, ZIndex = 74 })
local confirmTitle = text({ Text = "PURCHASE COMPLETE!", Position = UDim2.fromOffset(20, 56), Size = UDim2.new(1, -40, 0, 54), ZIndex = 74, Parent = confirmPanel })
confirmTitle:FindFirstChildOfClass("UIStroke").Thickness = 4
local confirmWhat = text({ Text = "", Position = UDim2.fromOffset(20, 112), Size = UDim2.new(1, -40, 0, 40), TextColor3 = Color3.fromRGB(255, 240, 120), ZIndex = 74, Parent = confirmPanel })
local confirmOk = UI.Button({ Name = "ConfirmOk", Text = "AWESOME!", Color = C.Gold, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -18), Size = UDim2.fromOffset(220, 58), ZIndex = 74, Parent = confirmPanel }, function()
	confirm.Visible = false
	if window.Visible then
		UI.Select(firstPack)
	end
end)
local function confirmPurchase(what)
	confirmWhat.Text = what
	confirm.Visible = true
	confirmScale.Scale = 0.3
	UI.Tween(confirmScale, 0.45, { Scale = 1 }, Enum.EasingStyle.Back)
	-- Robux symbols burst out and fall
	for i = 1, 14 do
		local a = i / 14 * math.pi * 2
		local r = robuxIcon(confirm, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(34, 34), ZIndex = 73 })
		UI.Tween(r, 0.9, { Position = UDim2.new(0.5, math.cos(a) * 300, 0.5, math.sin(a) * 220 + 60), Rotation = 180, ImageTransparency = 1 }, Enum.EasingStyle.Quad)
		task.delay(1, function()
			r:Destroy()
		end)
	end
	UI.Select(confirmOk)
end
task.spawn(function()
	while true do
		if confirm.Visible then
			confirmRays.Rotation = (os.clock() * 30) % 360
		end
		task.wait(0.03)
	end
end)
MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
	if player ~= localPlayer or not purchased then
		return
	end
	for _, pass in Config.GamePasses do
		if pass.Id == passId then
			confirmPurchase(pass.Name .. " is yours!")
		end
	end
end)
MarketplaceService.PromptProductPurchaseFinished:Connect(function(userId, productId, purchased)
	local pack = productNames[productId]
	if userId == localPlayer.UserId and purchased and pack then
		confirmPurchase("+" .. Format.Number(pack.Coins) .. " coins!")
	end
end)

-- ===== INVENTORY (its own window): only things you own =====
-- A strip of what you have (coins, chairs collected, daily streak, perks from passes), then your chairs.
local infoStrip = UI.Make("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 46), ZIndex = 2, Parent = inventoryBody })
UI.Make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder, Parent = infoStrip })
local function chip(order, color, width)
	local c = UI.Make("Frame", { BackgroundColor3 = color, LayoutOrder = order, Size = UDim2.fromOffset(width, 42), ZIndex = 3, Parent = infoStrip })
	UI.Corner(c, 14)
	UI.Stroke(c, 4, OUTLINE)
	UI.Make("UIGradient", { Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(180, 180, 180)), Rotation = 90, Parent = c })
	return text({ Text = "", Position = UDim2.fromOffset(10, 4), Size = UDim2.new(1, -20, 1, -8), ZIndex = 4, Parent = c }), c
end
local collectedLabel = chip(1, Color3.fromRGB(150, 90, 240), 230)
local streakLabel = chip(2, Color3.fromRGB(255, 110, 160), 170)
local perkLabels = {}
for order, key in { "DoubleCoins", "VIP" } do
	local label, frame = chip(2 + order, key == "VIP" and Color3.fromRGB(80, 200, 255) or ROBUX_GREEN, 150)
	label.Text = key == "VIP" and "👑 VIP" or "2x COINS"
	perkLabels[key] = frame
end
local grid = UI.Make("ScrollingFrame", {
	Name = "OwnedChairs",
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	Position = UDim2.fromOffset(0, 58),
	Size = UDim2.new(1, 0, 1, -58),
	CanvasSize = UDim2.new(),
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	ScrollBarThickness = 10,
	ScrollBarImageColor3 = Color3.fromRGB(120, 180, 255),
	ZIndex = 2,
	Parent = inventoryBody,
})
UI.Make("UIGridLayout", { CellSize = UDim2.fromOffset(148, 184), CellPadding = UDim2.fromOffset(10, 10), SortOrder = Enum.SortOrder.LayoutOrder, Parent = grid })
UI.Make("UIPadding", { PaddingTop = UDim.new(0, 6), PaddingLeft = UDim.new(0, 6), Parent = grid })
local skinButtons = {} -- [skinId] = { Card, Button }
local firstEquip = nil
for order, id in Crates.SortedSkinIds() do
	local card = skinCard(grid, id, UDim2.fromOffset(148, 184))
	card.LayoutOrder = id == Crates.Default and 0 or order
	card.Visible = false
	local button = UI.Button({ Name = "Equip", Text = "EQUIP", Color = C.Green, Position = UDim2.new(0, 8, 1, -4), AnchorPoint = Vector2.new(0, 1), Size = UDim2.new(1, -16, 0, 34), ZIndex = 3, Parent = card }, function()
		local result = Net.Ask("EquipSkin", id)
		if result.Ok then
			Notify.Toast("Equipped the " .. Crates.Skins[id].Name .. " chair! Sit at a table to show it off.", "good")
		else
			Notify.Toast(result.Error or "Couldn't equip.", "error")
		end
	end)
	skinButtons[id] = { Card = card, Button = button }
	if id == Crates.Default then
		firstEquip = button
	end
end

local function refresh(p)
	if not p then
		return
	end
	for _, label in coinsTexts do
		label.Text = Format.Number(p.Coins)
	end
	local owned, total = 0, 0
	for id, entry in skinButtons do
		local has = id == Crates.Default or (p.Skins and p.Skins[id]) == true
		total += 1
		if has then
			owned += 1
		end
		-- the inventory only shows what you own
		entry.Card.Visible = has
		local equipped = p.ChairSkin == id
		entry.Button.Text = equipped and "EQUIPPED" or "EQUIP"
		entry.Button.BackgroundColor3 = equipped and C.Grey or C.Green
	end
	collectedLabel.Text = "🪑 Chairs: " .. owned .. " / " .. total
	streakLabel.Text = "📅 Day " .. (p.LoginDay or 1) .. " streak"
	for key, frame in perkLabels do
		frame.Visible = localPlayer:GetAttribute(key) == true
	end
end
Net.ProfileChanged.Event:Connect(refresh)
for key in perkLabels do
	localPlayer:GetAttributeChangedSignal(key):Connect(function()
		refresh(Net.Data)
	end)
end
refresh(Net.Data)

-- ===== Opening a crate =====
-- Built like the egg/case openings in popular games:
--   1. the crate drops in and shakes harder and harder (its glow hints at the rarity at the end)
--   2. it bursts: white flash and confetti
--   3. a reel of chairs spins, clicking as each one passes, and slows down (often just past a rare one)
--   4. the prize pops up big with spinning rays in its rarity color (Epic/Legendary: screen shake, more confetti)
-- Press SKIP (or the button again) to jump to the prize.
local SoundService = game:GetService("SoundService")
local rng = Random.new()
local sounds = {}
for name, id in Config.Sounds do
	local sound = Instance.new("Sound")
	sound.Name = "MW_" .. name
	sound.SoundId = id
	sound.Volume = 0.6
	sound.Parent = SoundService
	sounds[name] = sound
end
local function play(name, pitch)
	local sound = sounds[name]
	if sound then
		sound.PlaybackSpeed = pitch or 1
		pcall(SoundService.PlayLocalSound, SoundService, sound)
	end
end

local overlay = UI.Make("Frame", { Name = "CrateOpening", BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.35, Size = UDim2.fromScale(1, 1), Visible = false, ZIndex = 50, Parent = UI.Root })
local stage = UI.Make("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(700, 460), Parent = overlay })
local flash = UI.Make("Frame", { BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 60, Parent = overlay })

-- spinning rays (sunburst) behind the crate and the prize
local rays = UI.Make("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.45), Size = UDim2.fromOffset(620, 620), Visible = false, Parent = stage })
local rayBars = {}
for i = 1, 12 do
	local bar = UI.Make("Frame", { BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.75, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(0, 46, 1, 0), Rotation = i * 15, Parent = rays })
	UI.Make("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 1) }), Rotation = 90, Parent = bar })
	table.insert(rayBars, bar)
end
local function setRayColor(color)
	for _, bar in rayBars do
		bar.BackgroundColor3 = color
	end
end
local glow = UI.Make("Frame", { BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.4, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.45), Size = UDim2.fromOffset(260, 260), Visible = false, Parent = stage })
UI.Corner(glow, 130)
UI.Make("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.6, 0.6), NumberSequenceKeypoint.new(1, 1) }), Parent = glow })
local crateHolder = UI.Make("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.45), Size = UDim2.fromOffset(118, 118), Parent = stage })

-- confetti: little pieces flying out from the middle
local confettiColors = { C.Red, C.Gold, C.Green, C.Blue, C.Purple, C.Orange, Color3.new(1, 1, 1) }
local function confetti(count, colors)
	for _ = 1, count do
		local piece = UI.Make("Frame", { BackgroundColor3 = (colors or confettiColors)[rng:NextInteger(1, #(colors or confettiColors))], BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.45), Size = UDim2.fromOffset(rng:NextInteger(8, 16), rng:NextInteger(5, 10)), Rotation = rng:NextInteger(0, 360), ZIndex = 8, Parent = stage })
		local angle = rng:NextNumber(0, math.pi * 2)
		local distance = rng:NextNumber(180, 420)
		local time = rng:NextNumber(0.8, 1.4)
		UI.Tween(piece, time, { Position = UDim2.new(0.5, math.cos(angle) * distance, 0.45, math.sin(angle) * distance + 120), Rotation = piece.Rotation + rng:NextInteger(-540, 540), BackgroundTransparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		task.delay(time + 0.1, function()
			piece:Destroy()
		end)
	end
end
local function doFlash(strength)
	flash.BackgroundTransparency = 1 - strength
	UI.Tween(flash, 0.45, { BackgroundTransparency = 1 })
end
local function shakeScreen(amount, time)
	task.spawn(function()
		local started = os.clock()
		while os.clock() - started < time do
			local k = 1 - (os.clock() - started) / time
			stage.Position = UDim2.new(0.5, rng:NextInteger(-amount, amount) * k, 0.5, rng:NextInteger(-amount, amount) * k)
			task.wait(0.02)
		end
		stage.Position = UDim2.fromScale(0.5, 0.5)
	end)
end

-- the reel
local reelPanel = UI.Make("Frame", { BackgroundColor3 = Color3.fromRGB(44, 28, 78), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.45), Size = UDim2.fromOffset(680, 230), Visible = false, ZIndex = 5, Parent = stage })
UI.Corner(reelPanel, 18)
UI.Stroke(reelPanel, 6, OUTLINE)
local reelTitle = text({ Text = "", Position = UDim2.fromOffset(20, 8), Size = UDim2.new(1, -40, 0, 36), ZIndex = 5, Parent = reelPanel })
local reelWindow = UI.Make("Frame", { BackgroundColor3 = NAVY_DARK, ClipsDescendants = true, Position = UDim2.fromOffset(20, 50), Size = UDim2.new(1, -40, 0, 166), ZIndex = 5, Parent = reelPanel })
UI.Corner(reelWindow, 12)
local strip = UI.Make("Frame", { BackgroundTransparency = 1, Size = UDim2.new(0, 0, 1, 0), ZIndex = 5, Parent = reelWindow })
local marker = UI.Make("Frame", { BackgroundColor3 = C.Gold, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.new(0, 6, 1, 0), ZIndex = 9, Parent = reelWindow })
UI.Stroke(marker, 2)
local pointer = text({ Text = "▼", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0, 56), Size = UDim2.fromOffset(40, 30), TextColor3 = C.Gold, ZIndex = 9, Parent = reelPanel })

-- the prize
local reveal = UI.Make("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Visible = false, ZIndex = 6, Parent = stage })
local revealHolder = UI.Make("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.fromOffset(200, 250), ZIndex = 6, Parent = reveal })
local revealScale = UI.Make("UIScale", { Parent = revealHolder })
local rarityStamp = text({ Text = "", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.08), Size = UDim2.fromOffset(460, 64), ZIndex = 9, Parent = reveal })
rarityStamp:FindFirstChildOfClass("UIStroke").Thickness = 4
local stampScale = UI.Make("UIScale", { Parent = rarityStamp })
local resultLabel = text({ Text = "", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.72, 0), Size = UDim2.fromOffset(600, 40), ZIndex = 9, Parent = reveal })

local lastCrate, lastSkin = nil, nil
local buttonRow = UI.Make("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -6), Size = UDim2.fromOffset(620, 58), ZIndex = 9, Parent = stage })
local equipButton = UI.Button({ Name = "EquipWon", Text = "EQUIP", Color = C.Green, Position = UDim2.fromOffset(0, 0), Size = UDim2.fromOffset(190, 56), Visible = false, ZIndex = 9, Parent = buttonRow }, function()
	if lastSkin then
		local result = Net.Ask("EquipSkin", lastSkin)
		if result.Ok then
			Notify.Toast("Equipped the " .. Crates.Skins[lastSkin].Name .. " chair!", "good")
		end
	end
end)
local againButton = UI.Button({ Name = "OpenAnother", Text = "OPEN ANOTHER", Color = C.Orange, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromOffset(220, 56), Visible = false, ZIndex = 9, Parent = buttonRow }, function()
	if lastCrate then
		openCrate(lastCrate)
	end
end)
local doneButton = UI.Button({ Name = "DoneOpening", Text = "DONE", Color = C.Blue, AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.fromOffset(160, 56), Visible = false, ZIndex = 9, Parent = buttonRow }, function()
	overlay.Visible = false
	UI.Select(firstPurchase)
end)
local skipping = false
local skipButton = UI.Button({ Name = "SkipOpening", Text = "SKIP ⏩", Color = C.Grey, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromOffset(170, 50), Visible = false, ZIndex = 9, Parent = buttonRow }, function()
	skipping = true
end)

-- waits, but stops early when SKIP is pressed
local function pause(seconds)
	local started = os.clock()
	while os.clock() - started < seconds and not skipping do
		task.wait()
	end
end

local CELL, GAP, COUNT, WIN_AT = 120, 10, 44, 38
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
	skipping = false
	lastCrate, lastSkin = crate, result.Skin
	local skin = Crates.Skins[result.Skin]
	local rarity = Crates.Rarities[skin.Rarity]
	local rare = skin.Rarity == "Epic" or skin.Rarity == "Legendary"

	-- reset everything
	overlay.Visible = true
	reveal.Visible, reelPanel.Visible, rays.Visible = false, false, false
	equipButton.Visible, againButton.Visible, doneButton.Visible = false, false, false
	skipButton.Visible = true
	UI.Select(skipButton)
	crateHolder:ClearAllChildren()
	crateHolder.Rotation = 0
	revealHolder:ClearAllChildren()

	-- 1. the crate drops in, then shakes harder and harder
	local box = crateVisual(crateHolder, crate)
	local boxScale = UI.Make("UIScale", { Scale = 1.8, Parent = box })
	crateHolder.Position = UDim2.new(0.5, 0, 0.45, -400)
	UI.Tween(crateHolder, 0.5, { Position = UDim2.fromScale(0.5, 0.45) }, Enum.EasingStyle.Bounce, Enum.EasingDirection.Out)
	play("Drop")
	glow.Visible, glow.BackgroundColor3, glow.Size = true, Color3.new(1, 1, 1), UDim2.fromOffset(240, 240)
	rays.Visible = true
	setRayColor(Color3.new(1, 1, 1))
	pause(0.55)
	local shakeTime = 1.5
	local started = os.clock()
	local nextTick = 0
	while not skipping do
		local k = (os.clock() - started) / shakeTime
		if k >= 1 then
			break
		end
		crateHolder.Rotation = math.sin(os.clock() * (18 + k * 40)) * (3 + k * 16)
		boxScale.Scale = 1.8 + k * 0.25 + math.sin(os.clock() * 30) * 0.03 * k
		-- the glow turns the prize's rarity color near the end (a little hint!)
		glow.BackgroundColor3 = Color3.new(1, 1, 1):Lerp(rarity.Color, math.clamp((k - 0.5) * 2, 0, 1))
		glow.Size = UDim2.fromOffset(240 + k * 120, 240 + k * 120)
		if os.clock() > nextTick then
			play("Tick", 0.8 + k * 0.6)
			nextTick = os.clock() + 0.22 - k * 0.15
		end
		task.wait()
	end

	-- 2. burst!
	crateHolder.Rotation = 0
	play("Burst")
	doFlash(0.15)
	confetti(26)
	UI.Tween(boxScale, 0.25, { Scale = 3 })
	for _, d in box:GetDescendants() do
		if d:IsA("GuiObject") then
			UI.Tween(d, 0.25, { BackgroundTransparency = 1 })
		end
	end
	if box:IsA("ImageLabel") then
		UI.Tween(box, 0.25, { ImageTransparency = 1 })
	else
		UI.Tween(box, 0.25, { BackgroundTransparency = 1 })
	end
	glow.Visible = false
	pause(0.3)
	crateHolder:ClearAllChildren()
	rays.Visible = false

	-- 3. the reel: random chairs from the crate, the prize at WIN_AT, and often a rarer one right after it
	strip:ClearAllChildren()
	local tease = nil
	if skin.Rarity ~= "Legendary" and rng:NextNumber() < 0.6 then
		for _, id in crate.Skins do
			if Crates.Skins[id].Rarity == "Legendary" then
				tease = id
			end
		end
	end
	for i = 1, COUNT do
		local id = (i == WIN_AT and result.Skin) or (i == WIN_AT + 1 and tease) or Crates.Roll(crate, rng)
		local card = skinCard(strip, id, UDim2.fromOffset(CELL, 150))
		card.Position = UDim2.fromOffset((i - 1) * (CELL + GAP), 8)
		card.ZIndex = 5
	end
	strip.Position = UDim2.fromOffset(0, 0)
	reelTitle.Text = "Opening the " .. crate.Name .. "..."
	reelPanel.Visible = true
	UI.PopIn(reelPanel)
	local windowWidth = 640
	-- land on the prize, sometimes right at its edge (so it nearly went to the next one)
	local edge = CELL // 2 - 6
	local landing = tease and rng:NextInteger(edge - 18, edge) or rng:NextInteger(-edge, edge)
	local target = windowWidth / 2 - ((WIN_AT - 1) * (CELL + GAP) + CELL / 2) - landing
	local tween = UI.Tween(strip, 5, { Position = UDim2.fromOffset(target, 0) }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
	local lastCard = -1
	local spinStart = os.clock()
	while os.clock() - spinStart < 5.1 and not skipping do
		local offset = strip.Position.X.Offset
		local passed = type(offset) == "number" and math.floor((windowWidth / 2 - offset) / (CELL + GAP)) or lastCard
		if passed ~= lastCard then
			lastCard = passed
			play("Tick", 1.2)
			marker.Size = UDim2.new(0, 10, 1, 0)
			UI.Tween(marker, 0.12, { Size = UDim2.new(0, 6, 1, 0) })
			pointer.Rotation = rng:NextInteger(-12, 12)
			UI.Tween(pointer, 0.12, { Rotation = 0 })
		end
		task.wait()
	end
	tween:Cancel()
	strip.Position = UDim2.fromOffset(target, 0)
	skipButton.Visible = false
	pause(0.35)

	-- 4. the prize
	reelPanel.Visible = false
	reveal.Visible = true
	rays.Visible = true
	setRayColor(rarity.Color)
	local card = skinCard(revealHolder, result.Skin, UDim2.fromScale(1, 1))
	card.ZIndex = 6
	revealScale.Scale = 0.2
	UI.Tween(revealScale, 0.5, { Scale = 1.15 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	doFlash(rare and 0.9 or 0.5)
	play(rare and "BigWin" or "Win")
	confetti(rare and 70 or 30, rare and { rarity.Color, C.Gold, Color3.new(1, 1, 1) } or nil)
	if rare then
		shakeScreen(skin.Rarity == "Legendary" and 18 or 10, 0.6)
	end
	rarityStamp.Text = (result.New and "NEW " or "") .. string.upper(skin.Rarity) .. "!"
	rarityStamp.TextColor3 = rarity.Color
	stampScale.Scale = 2.5
	UI.Tween(stampScale, 0.35, { Scale = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	resultLabel.Text = skin.Name .. (skin.ModelName and ("  ·  " .. skin.ModelName) or "") .. (result.New and "" or ("  ·  already yours: +" .. result.Refund .. " coins"))
	resultLabel.TextColor3 = result.New and C.White or C.Gold
	-- Legendary: a second burst a moment later
	if skin.Rarity == "Legendary" then
		task.delay(0.6, function()
			confetti(50, { rarity.Color, C.Gold })
			doFlash(0.5)
		end)
	end
	equipButton.Visible = Net.Data == nil or Net.Data.ChairSkin ~= result.Skin
	againButton.Visible, doneButton.Visible = true, true
	UI.Select(againButton)
	opening = false
end

-- the rays keep turning
task.spawn(function()
	while true do
		if rays.Visible then
			rays.Rotation = (os.clock() * 25) % 360
		end
		task.wait(0.03)
	end
end)

-- ===== Open / close =====
-- The Shop and the Inventory are separate windows: opening one closes the other.
function Shop.Open(tab)
	if tab == "Inventory" then
		Shop.OpenInventory()
		return
	end
	inventoryWindow.Visible = false
	details.Visible = false
	if not window.Visible then
		scroll.CanvasPosition = Vector2.new(0, 0)
		UI.PopIn(window)
	end
	if tab == "Robux" then
		-- glide down to the Robux section
		task.delay(0.2, function()
			UI.Tween(scroll, 0.7, { CanvasPosition = Vector2.new(0, ROBUX_Y - 6) }, Enum.EasingStyle.Quint)
		end)
		UI.Select(firstPack)
	else
		UI.Select(firstPurchase)
	end
end

function Shop.OpenInventory()
	window.Visible = false
	details.Visible = false
	refresh(Net.Data)
	if not inventoryWindow.Visible then
		UI.PopIn(inventoryWindow)
	end
	UI.Select(firstEquip)
end

function Shop.Close()
	window.Visible = false
	inventoryWindow.Visible = false
	details.Visible = false
	if not opening then
		overlay.Visible = false
	end
	UI.Deselect()
end

function Shop.IsOpen()
	return window.Visible or inventoryWindow.Visible or overlay.Visible or confirm.Visible
end

ContextActionService:BindAction("MW_CloseStore", function(_, state)
	if state == Enum.UserInputState.Begin and Shop.IsOpen() and not opening then
		if confirm.Visible then
			confirm.Visible = false
		elseif details.Visible then
			closeDetails()
		elseif overlay.Visible then
			overlay.Visible = false
			UI.Select(firstPurchase)
		else
			Shop.Close()
		end
		return Enum.ContextActionResult.Sink
	end
	return Enum.ContextActionResult.Pass
end, false, Enum.KeyCode.ButtonB)

Shop.Window, Shop.InventoryWindow, Shop.CloseButton, Shop.PassButtons = window, inventoryWindow, closeButton, passButtons
return Shop
