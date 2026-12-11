-- The lobby screens: coins/level bar, PLAY menu, stats, Store/Inventory icons, daily reward button, matchmaking banner.
local ContextActionService = game:GetService("ContextActionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UI = require(script.Parent.UI)
local Net = require(script.Parent.Net)
local Notify = require(script.Parent.Notify)
local Shop = require(script.Parent.Shop)
local Rewards = require(script.Parent.Rewards)
local Tutorial = require(script.Parent.Tutorial)
local Music = require(script.Parent.Music)
local Admin = require(script.Parent.Admin)
local Format = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Format"))
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local C = UI.Colors

local Menus = {}
local inGame = false

-- ===== Top bar: coins, level, XP =====
local hud = UI.Make("Frame", { Name = "HUD", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = UI.Root })

local coinBox = UI.Panel({ Position = UDim2.fromOffset(16, 64), Size = UDim2.fromOffset(190, 50), BackgroundColor3 = C.Gold, Parent = hud })
local coinIcon = UI.Make("Frame", { BackgroundColor3 = Color3.fromRGB(255, 230, 120), Position = UDim2.fromOffset(9, 7), Size = UDim2.fromOffset(36, 36), Parent = coinBox })
UI.Corner(coinIcon, 18)
UI.Stroke(coinIcon, 3)
UI.Label({ Text = "C", Size = UDim2.fromScale(1, 1), TextColor3 = Color3.fromRGB(200, 140, 20), Parent = coinIcon })
local coinText = UI.Label({ Text = "0", Position = UDim2.fromOffset(50, 6), Size = UDim2.new(1, -60, 1, -12), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = C.White, Parent = coinBox })
UI.TextStroke(coinText, 2)

local levelBox = UI.Panel({ Position = UDim2.fromOffset(16, 122), Size = UDim2.fromOffset(250, 66), Parent = hud })
local levelBadge = UI.Make("Frame", { BackgroundColor3 = C.Purple, Position = UDim2.fromOffset(8, 8), Size = UDim2.fromOffset(50, 50), Parent = levelBox })
UI.Corner(levelBadge, 25)
UI.Stroke(levelBadge, 3)
local levelText = UI.Label({ Text = "1", Size = UDim2.fromScale(1, 1), TextColor3 = C.White, Parent = levelBadge })
UI.TextStroke(levelText, 2)
local titleText = UI.Label({ Text = "Word Rookie", Position = UDim2.fromOffset(66, 6), Size = UDim2.new(1, -74, 0, 26), TextXAlignment = Enum.TextXAlignment.Left, Parent = levelBox })
local xpBack = UI.Make("Frame", { BackgroundColor3 = C.PanelDark, Position = UDim2.fromOffset(66, 36), Size = UDim2.new(1, -76, 0, 20), Parent = levelBox })
UI.Corner(xpBack, 10)
UI.Stroke(xpBack, 2)
local xpFill = UI.Make("Frame", { BackgroundColor3 = C.Green, Size = UDim2.fromScale(0, 1), Parent = xpBack })
UI.Corner(xpFill, 10)
local xpText = UI.Label({ Text = "", Size = UDim2.fromScale(1, 1), TextColor3 = C.White, ZIndex = 2, Parent = xpBack })
UI.TextStroke(xpText, 1.5)

-- ===== Side buttons =====
local playMenu, statsPanel, questsPanel -- (made below)
local function toggle(panel)
	local open = not panel.Visible
	playMenu.Visible, statsPanel.Visible, questsPanel.Visible = false, false, false
	Shop.Close()
	Admin.Close()
	Rewards.Close()
	if open then
		UI.PopIn(panel)
		UI.Select(panel:FindFirstChild("First", true))
	else
		UI.Deselect()
	end
end

UI.Button({
	Text = "PLAY",
	Color = C.Green,
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -24),
	Size = UDim2.fromOffset(240, 76),
	Parent = hud,
}, function()
	toggle(playMenu)
end)
-- Shop, Items, Stats, Daily and Quests: a column of five glossy 3D cartoon objects down the left side (rendered in Blender, see
-- tools/blender/render_icons.py), each floating over a soft shadow with its name on a dark navy nameplate.
-- They feel alive: each one gently sways and bobs (out of step with the others), hops now and then, and
-- has a couple of small twinkling sparkles. Pointing at one smoothly grows it, tilts it and lights up a
-- glow behind it; clicking makes it bounce. The Daily one wiggles while a reward is waiting.
local NAVY_EDGE = Color3.fromRGB(10, 8, 26)
local BUTTON_W, BUTTON_H, GAP = 86, 98, 2 -- (five buttons: Shop, Items, Stats, Daily, Quests)
local COLUMN_X, COLUMN_Y = 16, 194
local iconCount = 0
local tiles = {} -- { Icon, Home, Shadow, Glow, Sparkles, Phase, Wiggle, Hover, Lit }
local function iconButton(name, emoji, caption, onClick, imageKey)
	iconCount += 1
	local button = UI.Button({
		Name = name,
		Text = "",
		Position = UDim2.fromOffset(COLUMN_X, COLUMN_Y + (iconCount - 1) * (BUTTON_H + GAP)),
		Size = UDim2.fromOffset(BUTTON_W, BUTTON_H),
		Parent = hud,
	}, onClick)
	button.BackgroundTransparency = 1
	-- no box around it (just the object), and no padding so the pieces sit where they're placed
	for _, child in button:GetChildren() do
		if child:IsA("UIStroke") or child:IsA("UIPadding") then
			child:Destroy()
		end
	end
	-- soft shadow under the object, so it looks like it floats above the world (two layers = soft edge)
	local shadow = UI.Make("Frame", { BackgroundColor3 = NAVY_EDGE, BackgroundTransparency = 0.72, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 73), Size = UDim2.fromOffset(66, 16), Parent = button })
	UI.Corner(shadow, 8)
	local shadowCore = UI.Make("Frame", { BackgroundColor3 = NAVY_EDGE, BackgroundTransparency = 0.55, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, -18, 1, -6), Parent = shadow })
	UI.Corner(shadowCore, 6)
	-- a soft round glow behind the object (shows when you point at it)
	local glow = UI.Make("Frame", { BackgroundColor3 = Color3.fromRGB(255, 240, 170), BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 40), Size = UDim2.fromOffset(84, 84), ZIndex = 1, Parent = button })
	UI.Corner(glow, 42)
	UI.Make("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.6, 0.5), NumberSequenceKeypoint.new(1, 1) }), Rotation = 90, Parent = glow })
	-- the object: the Blender picture if it's been uploaded, else an emoji stand-in
	local image = Config.IconImages and Config.IconImages[imageKey]
	local icon
	if image and image ~= "" then
		icon = UI.Make("ImageLabel", { Image = image, BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Fit, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 40), Size = UDim2.fromOffset(84, 84), ZIndex = 2, Parent = button })
	else
		icon = UI.Label({ Text = emoji, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 42), Size = UDim2.fromOffset(62, 62), ZIndex = 2, Parent = button })
	end
	-- dark navy rounded nameplate with bold white lettering
	local plate = UI.Make("Frame", { BackgroundColor3 = Color3.fromRGB(48, 44, 100), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, 0), Size = UDim2.fromOffset(BUTTON_W - 4, 26), ZIndex = 3, Parent = button })
	UI.Corner(plate, 13)
	UI.Stroke(plate, 3, NAVY_EDGE)
	-- a little lighter on top, like a rounded plate catching the light
	UI.Make("UIGradient", { Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(110, 110, 135)), Rotation = 90, Parent = plate })
	local label = UI.Label({ Text = caption, Position = UDim2.fromOffset(4, 1), Size = UDim2.new(1, -8, 1, -2), TextColor3 = C.White, ZIndex = 4, Parent = plate })
	UI.TextStroke(label, 2.5)
	-- a couple of small sparkles around the object (they twinkle in turn)
	local sparkles = {}
	for i, spot in { Vector2.new(10, 14), Vector2.new(76, 30) } do
		local sparkle = UI.Label({ Text = "✦", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(spot.X, spot.Y), Size = UDim2.fromOffset(14, 14), TextColor3 = Color3.fromRGB(255, 248, 200), ZIndex = 5, Parent = button })
		table.insert(sparkles, { Label = sparkle, Phase = i * 1.3 + iconCount * 0.9 })
	end
	local entry = { Icon = icon, Home = icon.Position, Shadow = shadow, Glow = glow, Sparkles = sparkles, Phase = iconCount * 1.7, Wiggle = false, Hover = false, Lit = 0 }
	button.MouseEnter:Connect(function()
		entry.Hover = true
	end)
	button.MouseLeave:Connect(function()
		entry.Hover = false
	end)
	button.SelectionGained:Connect(function()
		entry.Hover = true
	end)
	button.SelectionLost:Connect(function()
		entry.Hover = false
	end)
	table.insert(tiles, entry)
	return button, entry
end
task.spawn(function()
	while true do
		if hud.Visible then
			local t = os.clock()
			for _, e in tiles do
				-- Lit eases toward 1 while you point at it (smooth, never a jump)
				e.Lit += ((e.Hover and 1 or 0) - e.Lit) * 0.25
				local lit = e.Lit
				local sway = math.sin(t * 1.6 + e.Phase) * 4 * (1 - lit)
				local bob = math.sin(t * 2.1 + e.Phase) * 2 * (1 - lit) - 4 * lit
				local grow = 1 + 0.12 * lit
				-- pointing at it: grows, lifts, tilts the other way with a little wobble, and its glow lights up
				local rotation = -6 + sway + lit * (12 + math.sin(t * 6) * 2)
				e.Glow.BackgroundTransparency = 1 - lit * 0.55
				e.Glow.Size = UDim2.fromOffset(70 + lit * 26, 70 + lit * 26)
				if e.Wiggle then
					-- a reward is waiting: a quick wiggle every couple of seconds
					local k = (t + e.Phase) % 2.2
					if k < 0.5 then
						rotation += math.sin(k * 40) * 12 * (1 - k / 0.5)
					end
				end
				-- the object hops now and then; its shadow shrinks while it's in the air
				local hop = (t * 0.5 + e.Phase * 0.37) % 4
				local lift = hop < 0.35 and math.sin(hop / 0.35 * math.pi) * 7 or 0
				e.Icon.Rotation = rotation
				e.Icon.Position = e.Home + UDim2.fromOffset(0, bob - lift)
				local size = e.Icon:IsA("ImageLabel") and 84 or 62
				e.Icon.Size = UDim2.fromOffset(size * grow, size * grow)
				local squash = 1 - (lift + math.max(0, -bob)) / 40
				e.Shadow.Size = UDim2.fromOffset(66 * squash, 16 * squash)
				for _, sp in e.Sparkles do
					local k = (t * 0.8 + sp.Phase) % 3
					local twinkle = k < 0.6 and math.sin(k / 0.6 * math.pi) or 0
					sp.Label.TextTransparency = 1 - twinkle
					sp.Label.Rotation = k * 60
					sp.Label.Size = UDim2.fromOffset(8 + twinkle * 10, 8 + twinkle * 10)
				end
			end
		end
		task.wait(0.03)
	end
end)
local function openShop(tab)
	playMenu.Visible, statsPanel.Visible, questsPanel.Visible = false, false, false
	Admin.Close()
	Rewards.Close()
	Shop.Open(tab)
end
Admin.Init(hud, function()
	playMenu.Visible, statsPanel.Visible, questsPanel.Visible = false, false, false
	Shop.Close()
	Rewards.Close()
end)
iconButton("StoreIcon", "🏪", "Shop", function()
	openShop("Crates")
end, "Shop")
iconButton("InventoryIcon", "🎒", "Items", function()
	openShop("Inventory")
end, "Items")
iconButton("StatsIcon", "⭐", "Stats", function()
	Rewards.Close()
	toggle(statsPanel)
end, "Stats")
local giftButton, giftTile = iconButton("GiftIcon", "📅", "Daily", function()
	playMenu.Visible, statsPanel.Visible, questsPanel.Visible = false, false, false
	Shop.Close()
	Admin.Close()
	Rewards.Open()
end, "Daily")
-- a red "!" on the gift while today's reward is waiting
local giftBadge = UI.Make("Frame", { BackgroundColor3 = C.Red, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(BUTTON_W - 10, 8), Size = UDim2.fromOffset(26, 26), Visible = false, ZIndex = 6, Parent = giftButton })
UI.Corner(giftBadge, 14)
UI.Stroke(giftBadge, 3)
UI.Label({ Text = "!", Size = UDim2.fromScale(1, 1), TextColor3 = C.White, ZIndex = 6, Parent = giftBadge })
local questButton, questTile = iconButton("QuestsIcon", "📜", "Quests", function()
	Rewards.Close()
	toggle(questsPanel)
end, "Quests")
-- the number of finished quests waiting to be claimed
local questBadge = UI.Make("Frame", { BackgroundColor3 = C.Red, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(BUTTON_W - 10, 8), Size = UDim2.fromOffset(26, 26), Visible = false, ZIndex = 6, Parent = questButton })
UI.Corner(questBadge, 14)
UI.Stroke(questBadge, 3)
local questBadgeText = UI.Label({ Text = "1", Size = UDim2.fromScale(1, 1), TextColor3 = C.White, ZIndex = 6, Parent = questBadge })

local padHint = UI.Label({
	Text = "Press Y to play",
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -104),
	Size = UDim2.fromOffset(240, 24),
	TextColor3 = C.White,
	Visible = false,
	Parent = hud,
})
UI.TextStroke(padHint, 2)

-- ===== PLAY menu =====
playMenu = UI.Panel({
	Name = "PlayMenu",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(760, 470),
	Visible = false,
	ZIndex = 10,
	Parent = UI.Root,
})
UI.Label({ Text = "CHOOSE A MODE", Position = UDim2.fromOffset(0, 12), Size = UDim2.new(1, 0, 0, 44), ZIndex = 11, Parent = playMenu })
UI.Button({ Text = "X", Color = C.Red, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 12), Size = UDim2.fromOffset(44, 44), ZIndex = 11, Parent = playMenu }, function()
	toggle(playMenu)
end)

local function card(x, y, w, h, color, title, desc)
	local f = UI.Make("Frame", { BackgroundColor3 = color, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), ZIndex = 11, Parent = playMenu })
	UI.Corner(f, 14)
	UI.Stroke(f, 3)
	local t = UI.Label({ Text = title, Position = UDim2.fromOffset(10, 8), Size = UDim2.new(1, -20, 0, 34), TextColor3 = C.White, ZIndex = 12, Parent = f })
	UI.TextStroke(t, 2)
	local d = UI.Label({ Text = desc, Position = UDim2.fromOffset(12, 44), Size = UDim2.new(1, -24, 0, 40), TextColor3 = C.White, TextScaled = true, Font = Enum.Font.GothamBold, ZIndex = 12, Parent = f })
	d.TextWrapped = true
	return f
end

local function queue(mode, difficulty)
	local result = Net.Ask("Queue", mode, difficulty)
	if result.Ok then
		toggle(playMenu)
	else
		Notify.Toast(result.Error or "Couldn't join.", "error")
	end
end

-- Online modes
local modes = {
	{ "Duel", "1v1 DUEL", "Beat one rival. Ranked!", C.Red },
	{ "Teams", "2v2 TEAMS", "Team guesses add up. Fewest wins.", C.Blue },
	{ "FFA", "FREE FOR ALL", "Up to 8 players. Fewest guesses wins.", C.Purple },
}
for i, m in modes do
	local f = card(20 + (i - 1) * 244, 70, 232, 170, m[4], m[2], m[3])
	UI.Button({ Name = i == 1 and "First" or "Easy", Text = "EASY", Color = C.Green, Position = UDim2.new(0, 12, 1, -58), Size = UDim2.new(0.5, -16, 0, 46), ZIndex = 13, Parent = f }, function()
		queue(m[1], "Easy")
	end)
	UI.Button({ Text = "HARD", Color = C.Red, Position = UDim2.new(0.5, 4, 1, -58), Size = UDim2.new(0.5, -16, 0, 46), ZIndex = 13, Parent = f }, function()
		queue(m[1], "Hard")
	end)
end

-- Daily
local dailyCard = card(20, 256, 352, 196, C.Orange, "DAILY PUZZLE", "Same puzzles for everyone today. Keep your streaks!")
local dailyInfo, dailyButtons = {}, {}
for i, difficulty in { "Easy", "Hard" } do
	local x = i == 1 and UDim.new(0, 12) or UDim.new(0.5, 4)
	dailyInfo[difficulty] = UI.Label({ Text = "", Position = UDim2.new(x, UDim.new(0, 88)), Size = UDim2.new(0.5, -16, 0, 40), TextColor3 = C.White, TextWrapped = true, ZIndex = 12, Parent = dailyCard })
	UI.TextStroke(dailyInfo[difficulty], 2)
	dailyButtons[difficulty] = UI.Button({ Text = string.upper(difficulty), Color = i == 1 and C.Green or C.Red, Position = UDim2.new(x, UDim.new(1, -58)), Size = UDim2.new(0.5, -16, 0, 46), ZIndex = 13, Parent = dailyCard }, function()
		local result = Net.Ask("Daily", difficulty)
		if result.Ok then
			toggle(playMenu)
		else
			Notify.Toast(result.Error or "Couldn't start.", "info")
		end
	end)
end

-- Practice
local practiceCard = card(388, 256, 352, 196, C.Green, "PRACTICE", "Solo puzzles. No pressure, small rewards.")
for i, diff in { "Easy", "Normal", "Hard" } do
	local colors = { C.Blue, C.Orange, C.Red }
	UI.Button({ Text = string.upper(diff), Color = colors[i], Position = UDim2.new(0, 12 + (i - 1) * 110, 1, -58), Size = UDim2.fromOffset(102, 46), ZIndex = 13, Parent = practiceCard }, function()
		local result = Net.Ask("Practice", diff)
		if result.Ok then
			toggle(playMenu)
		else
			Notify.Toast(result.Error or "Couldn't start.", "error")
		end
	end)
end
UI.Label({ Text = "Pick a difficulty:", Position = UDim2.fromOffset(12, 92), Size = UDim2.new(1, -24, 0, 26), TextColor3 = C.White, ZIndex = 12, Parent = practiceCard })

-- ===== Stats =====
statsPanel = UI.Panel({
	Name = "Stats",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(520, 500),
	Visible = false,
	ZIndex = 10,
	Parent = UI.Root,
})
UI.Label({ Text = "YOUR STATS", Position = UDim2.fromOffset(0, 12), Size = UDim2.new(1, 0, 0, 44), ZIndex = 11, Parent = statsPanel })
UI.Button({ Name = "First", Text = "X", Color = C.Red, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 12), Size = UDim2.fromOffset(44, 44), ZIndex = 11, Parent = statsPanel }, function()
	toggle(statsPanel)
end)
local statsList = UI.Make("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(24, 66), Size = UDim2.new(1, -48, 1, -84), ZIndex = 11, Parent = statsPanel }, {
	UI.Make("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }),
})
local statRows = {}
local function statRow(i, name)
	local row = UI.Make("Frame", { BackgroundColor3 = i % 2 == 0 and C.PanelDark or C.Panel, Size = UDim2.new(1, 0, 0, 30), LayoutOrder = i, ZIndex = 11, Parent = statsList })
	UI.Corner(row, 8)
	UI.Label({ Text = name, Position = UDim2.fromOffset(10, 3), Size = UDim2.new(0.6, 0, 1, -6), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 12, Parent = row })
	statRows[name] = UI.Label({ Text = "-", Position = UDim2.new(0.6, 0, 0, 3), Size = UDim2.new(0.4, -10, 1, -6), TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = C.Blue, ZIndex = 12, Parent = row })
end
local statNames = { "Wins", "Losses", "Games played", "Win streak", "Best win streak", "Average guesses (wins)", "Fewest guesses", "Puzzles solved", "1v1 rating", "Easy Daily streak", "Hard Daily streak", "Best Daily (Easy / Hard)", "Login streak" }
for i, name in statNames do
	statRow(i, name)
end

-- ===== Daily quests =====
questsPanel = UI.Panel({
	Name = "Quests",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(600, 440),
	Visible = false,
	ZIndex = 10,
	Parent = UI.Root,
})
UI.Label({ Text = "📜 DAILY QUESTS", Position = UDim2.fromOffset(0, 12), Size = UDim2.new(1, 0, 0, 44), ZIndex = 11, Parent = questsPanel })
UI.Button({ Name = "CloseQuests", Text = "X", Color = C.Red, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 12), Size = UDim2.fromOffset(44, 44), ZIndex = 11, Parent = questsPanel }, function()
	toggle(questsPanel)
end)
local questReset = UI.Label({ Text = "", Position = UDim2.fromOffset(0, 58), Size = UDim2.new(1, 0, 0, 24), TextColor3 = C.Grey, ZIndex = 11, Parent = questsPanel })
local questRows = {}
for i = 1, 3 do
	local row = UI.Make("Frame", { Name = "Quest" .. i, BackgroundColor3 = C.PanelDark, Position = UDim2.fromOffset(20, 92 + (i - 1) * 112), Size = UDim2.new(1, -40, 0, 100), ZIndex = 11, Parent = questsPanel })
	UI.Corner(row, 14)
	UI.Stroke(row, 3)
	local text = UI.Label({ Text = "", Position = UDim2.fromOffset(16, 10), Size = UDim2.new(1, -200, 0, 32), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 12, Parent = row })
	local barBack = UI.Make("Frame", { BackgroundColor3 = C.White, Position = UDim2.fromOffset(16, 54), Size = UDim2.new(1, -200, 0, 26), ZIndex = 12, Parent = row })
	UI.Corner(barBack, 13)
	UI.Stroke(barBack, 2)
	local bar = UI.Make("Frame", { BackgroundColor3 = C.Green, Size = UDim2.fromScale(0, 1), ZIndex = 13, Parent = barBack })
	UI.Corner(bar, 13)
	local count = UI.Label({ Text = "", Size = UDim2.fromScale(1, 1), TextColor3 = C.White, ZIndex = 14, Parent = barBack })
	UI.TextStroke(count, 2)
	local claim = UI.Button({ Name = i == 1 and "First" or ("Claim" .. i), Text = "", Color = C.Grey, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, 0), Size = UDim2.fromOffset(160, 64), ZIndex = 12, Parent = row }, function()
		local result = Net.Ask("ClaimQuest", i)
		if result.Ok then
			UI.Sound("Quest")
			Notify.Toast("+" .. result.Coins .. " coins!", "gold")
		elseif result.Error then
			Notify.Toast(result.Error, "info")
		end
	end)
	-- a gold coin (same as the coin counter at the top) in front of the reward, so it's clear it's coins
	local coin = UI.Make("Frame", { Name = "Coin", BackgroundColor3 = Color3.fromRGB(255, 220, 90), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, -30, 0.5, 0), Size = UDim2.fromOffset(32, 32), ZIndex = 13, Parent = claim })
	UI.Corner(coin, 16)
	UI.Stroke(coin, 3)
	UI.Label({ Text = "C", Size = UDim2.fromScale(1, 1), TextColor3 = Color3.fromRGB(200, 140, 20), ZIndex = 14, Parent = coin })
	local padding = claim:FindFirstChildOfClass("UIPadding")
	if padding then
		padding.PaddingLeft = UDim.new(0, 40) -- (room for the coin)
	end
	questRows[i] = { Row = row, Text = text, Bar = bar, Count = count, Claim = claim, Coin = coin, Padding = padding }
end

local questDone = {} -- [quest text] = whether it was finished last time we looked (plays the "quest done" sound once)
local questResetAt = nil
local function refreshQuests(p)
	local list = p and p.Quests
	if not list then
		return
	end
	local waiting = 0
	for i, r in questRows do
		local q = list[i]
		r.Row.Visible = q ~= nil
		if q then
			r.Text.Text = q.Text
			r.Bar.Size = UDim2.fromScale(q.Target > 0 and q.Progress / q.Target or 0, 1)
			r.Bar.BackgroundColor3 = q.Done and C.Gold or C.Green
			r.Count.Text = q.Progress .. " / " .. q.Target
			if q.Claimed then
				r.Claim.Text, r.Claim.BackgroundColor3 = "✓ CLAIMED", C.Grey
			elseif q.Done then
				r.Claim.Text, r.Claim.BackgroundColor3 = "CLAIM\n" .. q.Coins .. " coins", C.Green
				waiting += 1
			else
				r.Claim.Text, r.Claim.BackgroundColor3 = q.Coins .. " coins", C.Blue
			end
			r.Coin.Visible = not q.Claimed
			if r.Padding then
				r.Padding.PaddingLeft = UDim.new(0, q.Claimed and 8 or 40)
			end
			if q.Done and not q.Claimed and questDone[q.Text] == false then
				UI.Sound("Quest") -- (it just got finished)
			end
			questDone[q.Text] = q.Done
		end
	end
	questBadge.Visible = waiting > 0
	questBadgeText.Text = tostring(waiting)
	questTile.Wiggle = waiting > 0
	if p.QuestsReset then
		questResetAt = os.clock() + p.QuestsReset
	end
end
task.spawn(function()
	while true do
		if questResetAt then
			local left = math.max(0, math.floor(questResetAt - os.clock()))
			questReset.Text = "New quests in " .. string.format("%dh %02dm", left // 3600, (left % 3600) // 60)
			if left <= 0 then
				questResetAt = os.clock() + 60
				Net.Ask("Profile") -- (midnight: get the new ones)
			end
		end
		task.wait(1)
	end
end)
Net.ProfileChanged.Event:Connect(refreshQuests)
refreshQuests(Net.Data)

-- ===== Matchmaking banner =====
local queueBar = UI.Panel({
	Name = "Queue",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 64),
	Size = UDim2.fromOffset(420, 64),
	BackgroundColor3 = C.Blue,
	Visible = false,
	ZIndex = 20,
	Parent = UI.Root,
})
local queueText = UI.Label({ Text = "", Position = UDim2.fromOffset(14, 8), Size = UDim2.new(1, -140, 1, -16), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = C.White, ZIndex = 21, Parent = queueBar })
UI.TextStroke(queueText, 2)
UI.Button({ Text = "CANCEL", Color = C.Red, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(110, 44), ZIndex = 21, Parent = queueBar }, function()
	Net.Ask("LeaveQueue")
	queueBar.Visible = false
end)

local dots = 0
Net.QueueStatus.OnClientEvent:Connect(function(status)
	if not status then
		queueBar.Visible = false
		return
	end
	if not queueBar.Visible then
		UI.PopIn(queueBar)
	end
	dots = dots % 3 + 1
	local text = "Finding " .. status.Name .. string.rep(".", dots) .. "\n" .. status.Count .. "/" .. (status.Mode == "FFA" and status.Max or status.Needed) .. " players"
	if status.BotIn then
		text = "Finding " .. status.Name .. string.rep(".", dots) .. "\nNo one yet: a bot joins in " .. status.BotIn .. "s"
	elseif status.StartsIn then
		text = status.Name .. " starts in " .. status.StartsIn .. "!\n" .. status.Count .. "/" .. status.Max .. " players"
	end
	queueText.Text = text
end)

-- ===== Fill in from the profile =====
local function refresh(p)
	if not p then
		return
	end
	coinText.Text = Format.Number(p.Coins)
	levelText.Text = tostring(p.Level)
	titleText.Text = p.Title
	xpFill.Size = UDim2.fromScale(math.clamp(p.XP / math.max(1, p.XPNeeded), 0, 1), 1)
	xpText.Text = Format.Number(p.XP) .. " / " .. Format.Number(p.XPNeeded) .. " XP"
	giftBadge.Visible = p.CanClaimLogin == true
	giftTile.Wiggle = p.CanClaimLogin == true
	local values = {
		["Wins"] = p.Wins,
		["Losses"] = p.Losses,
		["Games played"] = p.Games,
		["Win streak"] = p.WinStreak,
		["Best win streak"] = p.BestStreak,
		["Average guesses (wins)"] = p.AverageGuesses > 0 and p.AverageGuesses or "-",
		["Fewest guesses"] = p.BestGuesses > 0 and p.BestGuesses or "-",
		["Puzzles solved"] = p.Solves,
		["1v1 rating"] = p.Rating,
		["Easy Daily streak"] = p.Dailies.Easy.Streak .. " days",
		["Hard Daily streak"] = p.Dailies.Hard.Streak .. " days",
		["Best Daily (Easy / Hard)"] = (p.Dailies.Easy.Best > 0 and p.Dailies.Easy.Best or "-") .. " / " .. (p.Dailies.Hard.Best > 0 and p.Dailies.Hard.Best or "-"),
		["Login streak"] = p.LoginStreak .. " days",
	}
	for name, label in statRows do
		label.Text = tostring(values[name])
	end
	for difficulty, button in dailyButtons do
		local d = p.Dailies[difficulty]
		if d.Done and d.Today then
			dailyInfo[difficulty].Text = d.Today.Solved and ("Solved in " .. d.Today.Guesses .. "!") or "Done for today"
			button.Text = "DONE"
			button.BackgroundColor3 = C.Grey
		else
			dailyInfo[difficulty].Text = d.Streak > 0 and (d.Streak .. " day streak") or "Start a streak!"
			button.Text = string.upper(difficulty)
			button.BackgroundColor3 = difficulty == "Easy" and C.Green or C.Red
		end
	end
end
Net.ProfileChanged.Event:Connect(refresh)
refresh(Net.Data)

-- Coins counting up when they change
local shownCoins = nil
Net.ProfileChanged.Event:Connect(function(p)
	if shownCoins and p.Coins > shownCoins then
		local gained = p.Coins - shownCoins
		local pop = UI.Label({ Text = "+" .. Format.Number(gained), Position = UDim2.new(1, 8, 0, 4), Size = UDim2.fromOffset(120, 40), TextColor3 = C.Gold, TextXAlignment = Enum.TextXAlignment.Left, Parent = coinBox })
		UI.TextStroke(pop, 2)
		UI.Tween(pop, 1.2, { Position = UDim2.new(1, 8, 0, -30), TextTransparency = 1 })
		task.delay(1.3, function()
			pop:Destroy()
		end)
	end
	shownCoins = p.Coins
end)

-- ===== Controller: Y opens PLAY, B closes =====
ContextActionService:BindAction("MW_Play", function(_, state)
	if state == Enum.UserInputState.Begin and not inGame and not Shop.IsOpen() then
		toggle(playMenu)
	end
	return Enum.ContextActionResult.Pass
end, false, Enum.KeyCode.ButtonY)
ContextActionService:BindAction("MW_Close", function(_, state)
	if state == Enum.UserInputState.Begin and (playMenu.Visible or statsPanel.Visible or questsPanel.Visible or Admin.IsOpen()) then
		playMenu.Visible, statsPanel.Visible, questsPanel.Visible = false, false, false
		Admin.Close()
		UI.Deselect()
		return Enum.ContextActionResult.Sink
	end
	return Enum.ContextActionResult.Pass
end, false, Enum.KeyCode.ButtonB)

task.spawn(function()
	while true do
		padHint.Visible = UI.IsGamepad() and not inGame
		task.wait(1)
	end
end)

-- Walking up to a mode pad in the lobby opens the PLAY menu
Net.OpenPlay.OnClientEvent:Connect(function()
	if not inGame and not playMenu.Visible then
		toggle(playMenu)
	end
end)

-- Hide the lobby screens during a round
function Menus.SetInGame(value)
	inGame = value
	hud.Visible = not value
	if value then
		playMenu.Visible, statsPanel.Visible, questsPanel.Visible, queueBar.Visible = false, false, false, false
		Shop.Close()
		Admin.Close()
	end
	if value then
		Rewards.Close()
	end
	Tutorial.SetInGame(value)
	Music.SetInGame(value)
end

Rewards.CanAutoOpen = function()
	return not inGame and not Shop.IsOpen()
end
Tutorial.Start()

Net.Ask("Profile")
return Menus
