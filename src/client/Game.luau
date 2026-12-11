-- The round screen (the two words, typing guesses, "N WORDS AWAY", opponents, timer)
-- and the results screen afterwards. The server checks every guess; this only shows things.
local Players = game:GetService("Players")
local ContextActionService = game:GetService("ContextActionService")
local TextChatService = game:GetService("TextChatService")
local UserInputService = game:GetService("UserInputService")
local TextService = game:GetService("TextService")
local RunService = game:GetService("RunService")

local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config"))
local UI = require(script.Parent.UI)
local Net = require(script.Parent.Net)
local Notify = require(script.Parent.Notify)
local Menus = require(script.Parent.Menus)
local C = UI.Colors

local player = Players.LocalPlayer
local current = nil -- the round being played (nil = none)
local lastSetup = nil -- what to do for "PLAY AGAIN"

-- ===== How warm a distance is (never says above or below!) =====
local function warmth(distance)
	if distance == 0 then
		return "SOLVED!", C.Gold
	elseif distance <= 10 then
		return "SO CLOSE!!", Color3.fromRGB(255, 60, 60)
	elseif distance <= 50 then
		return "HOT!", Color3.fromRGB(255, 110, 50)
	elseif distance <= 250 then
		return "WARM", Color3.fromRGB(255, 170, 40)
	elseif distance <= 1000 then
		return "GETTING THERE", Color3.fromRGB(120, 200, 90)
	elseif distance <= 5000 then
		return "COLD", Color3.fromRGB(80, 170, 255)
	end
	return "FREEZING", Color3.fromRGB(150, 200, 255)
end

local function distanceText(distance)
	if distance == 1 then
		return "1 WORD AWAY"
	end
	local s = tostring(distance):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
	return s .. " WORDS AWAY"
end

-- ===== Screen =====
local screen = UI.Make("Frame", { Name = "Game", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Visible = false, ZIndex = 5, Parent = UI.Root })

-- header: mode, timer, guesses
local header = UI.Panel({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 60), Size = UDim2.fromOffset(560, 60), ZIndex = 5, Parent = screen })
local modeLabel = UI.Label({ Text = "", Position = UDim2.fromOffset(14, 10), Size = UDim2.new(0.38, 0, 1, -20), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6, Parent = header })
local timerLabel = UI.Label({ Text = "", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 6), Size = UDim2.new(0.24, 0, 1, -12), TextColor3 = C.Blue, ZIndex = 6, Parent = header })
local countLabel = UI.Label({ Text = "", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 10), Size = UDim2.new(0.36, 0, 1, -20), TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 6, Parent = header })

-- the board
local board = UI.Make("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 136), Size = UDim2.fromOffset(480, 320), ZIndex = 5, Parent = screen })

local function wordCard(y, color)
	local card = UI.Make("Frame", { BackgroundColor3 = color, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, y), Size = UDim2.fromOffset(480, 84), ZIndex = 6, Parent = board })
	UI.Corner(card, 16)
	UI.Stroke(card, 4)
	-- studs along the top, for the classic brick look
	for i = 1, 6 do
		local stud = UI.Make("Frame", { BackgroundColor3 = color:Lerp(C.White, 0.25), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(i / 7, 0, 0, 0), Size = UDim2.fromOffset(34, 14), ZIndex = 5, Parent = card })
		UI.Corner(stud, 6)
		UI.Stroke(stud, 3)
	end
	local label = UI.Label({ Text = "", Position = UDim2.fromOffset(16, 10), Size = UDim2.new(1, -150, 1, -20), TextColor3 = C.White, ZIndex = 7, Parent = card })
	UI.TextStroke(label, 3)
	-- how far this word is from the secret word
	local badge = UI.Make("Frame", { BackgroundColor3 = C.White, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), Size = UDim2.fromOffset(122, 56), ZIndex = 7, Parent = card })
	UI.Corner(badge, 12)
	UI.Stroke(badge, 3)
	local number = UI.Label({ Text = "", Position = UDim2.fromOffset(6, 4), Size = UDim2.new(1, -12, 0, 30), ZIndex = 8, Parent = badge })
	UI.Label({ Text = "WORDS AWAY", Position = UDim2.fromOffset(6, 34), Size = UDim2.new(1, -12, 0, 16), TextColor3 = C.Grey, ZIndex = 8, Parent = badge })
	return card, label, number
end
local topCard, topLabel, topDistance = wordCard(42, C.Blue)
local bottomCard, bottomLabel, bottomDistance = wordCard(278, C.Purple)
UI.Label({ Text = "A", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(0, -12, 0, 42), Size = UDim2.fromOffset(40, 40), TextColor3 = C.White, ZIndex = 6, Parent = board })
UI.Label({ Text = "Z", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(0, -12, 0, 278), Size = UDim2.fromOffset(40, 40), TextColor3 = C.White, ZIndex = 6, Parent = board })
for _, l in board:GetChildren() do
	if l:IsA("TextLabel") then
		UI.TextStroke(l, 3)
	end
end

-- the secret word in between
local middle = UI.Make("Frame", { BackgroundColor3 = C.Panel, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 160), Size = UDim2.fromOffset(400, 112), ZIndex = 6, Parent = board })
UI.Corner(middle, 16)
UI.Stroke(middle, 4)
local secretLabel = UI.Label({ Text = "? ? ? ? ?", Position = UDim2.fromOffset(12, 8), Size = UDim2.new(1, -24, 0, 44), TextColor3 = C.Grey, ZIndex = 7, Parent = middle })
local distanceLabel = UI.Label({ Text = "The secret word is between these two!", Position = UDim2.fromOffset(12, 56), Size = UDim2.new(1, -24, 0, 30), ZIndex = 7, Parent = middle })
local warmthLabel = UI.Label({ Text = "", Position = UDim2.fromOffset(12, 86), Size = UDim2.new(1, -24, 0, 20), ZIndex = 7, Parent = middle })
for _, y in { 0, 1 } do -- little connectors between the cards
	local bar = UI.Make("Frame", { BackgroundColor3 = C.Ink, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, y, y == 0 and -14 or 14), Size = UDim2.fromOffset(8, 22), ZIndex = 5, Parent = middle })
	UI.Corner(bar, 4)
end

-- typing
local inputRow = UI.Make("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 474), Size = UDim2.fromOffset(480, 62), ZIndex = 5, Parent = screen })
local box = UI.Make("TextBox", {
	BackgroundColor3 = C.White,
	Size = UDim2.new(1, -140, 1, 0),
	Font = UI.Font,
	TextColor3 = C.Ink,
	PlaceholderText = "Type a word...",
	PlaceholderColor3 = C.Grey,
	Text = "",
	-- a fixed, big text size (auto-sized text came out tiny on phones); it only shrinks for long words
	TextScaled = false,
	TextSize = 36,
	TextXAlignment = Enum.TextXAlignment.Left,
	ClearTextOnFocus = false,
	Selectable = true,
	ZIndex = 6,
	Parent = inputRow,
})
UI.Corner(box, 14)
UI.Stroke(box, 4)
UI.Make("UIPadding", { PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 14), PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6), Parent = box })
local GUESS_TEXT, GUESS_ROOM = 36, 340 - 28 - 6 -- text size, and the width the letters can use
local function fitGuessText()
	local shown = box.Text ~= "" and box.Text or box.PlaceholderText
	local ok, bounds = pcall(TextService.GetTextSize, TextService, shown, GUESS_TEXT, UI.Font, Vector2.new(4000, 200))
	local size = GUESS_TEXT
	if ok and typeof(bounds) == "Vector2" and bounds.X > GUESS_ROOM then
		size = math.max(18, math.floor(GUESS_TEXT * GUESS_ROOM / bounds.X))
	end
	box.TextSize = size
end
box:GetPropertyChangedSignal("Text"):Connect(fitGuessText)
fitGuessText()
local errorLabel = UI.Label({ Text = "", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 542), Size = UDim2.fromOffset(560, 26), TextColor3 = C.Red, ZIndex = 6, Parent = screen })
UI.Make("UIStroke", { Thickness = 2, Color = C.White, Parent = errorLabel })
local hintLabel = UI.Label({ Text = "", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 570), Size = UDim2.fromOffset(560, 22), TextColor3 = C.White, ZIndex = 6, Parent = screen })
UI.TextStroke(hintLabel, 2)

-- countdown
local countdownLabel = UI.Label({ Text = "", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.45), Size = UDim2.fromOffset(400, 200), TextColor3 = C.Gold, Visible = false, ZIndex = 30, Parent = screen })
UI.TextStroke(countdownLabel, 6)

-- guesses so far (right side)
local history = UI.Panel({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 136), Size = UDim2.fromOffset(260, 400), ZIndex = 5, Parent = screen })
UI.Label({ Text = "YOUR GUESSES", Position = UDim2.fromOffset(0, 6), Size = UDim2.new(1, 0, 0, 26), ZIndex = 6, Parent = history })
local bestLabel = UI.Label({ Text = "", Position = UDim2.fromOffset(8, 32), Size = UDim2.new(1, -16, 0, 18), TextColor3 = C.Green, ZIndex = 6, Parent = history })
local historyList = UI.Make("ScrollingFrame", {
	BackgroundTransparency = 1,
	Position = UDim2.fromOffset(8, 54),
	Size = UDim2.new(1, -16, 1, -62),
	CanvasSize = UDim2.new(),
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	ScrollBarThickness = 6,
	BorderSizePixel = 0,
	Selectable = false,
	ZIndex = 6,
	Parent = history,
}, { UI.Make("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }) })

-- other players (left side)
local others = UI.Panel({ Position = UDim2.fromOffset(16, 136), Size = UDim2.fromOffset(270, 60), AutomaticSize = Enum.AutomaticSize.Y, ZIndex = 5, Parent = screen })
UI.Label({ Text = "PLAYERS", Position = UDim2.fromOffset(0, 8), Size = UDim2.new(1, 0, 0, 30), ZIndex = 6, Parent = others })
local othersList = UI.Make("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(8, 44), Size = UDim2.new(1, -16, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, ZIndex = 6, Parent = others }, {
	UI.Make("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }),
	UI.Make("UIPadding", { PaddingBottom = UDim.new(0, 10) }),
})

local function headshot(image, userId)
	task.spawn(function()
		local ok, url = pcall(Players.GetUserThumbnailAsync, Players, userId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size100x100)
		if ok then
			image.Image = url
		end
	end)
end

local rows = {}
local function makeRow(entry)
	local teamColor = entry.Team == 1 and C.Blue or entry.Team == 2 and C.Red or nil
	local row = UI.Make("Frame", { BackgroundColor3 = entry.UserId == player.UserId and Color3.fromRGB(255, 245, 200) or C.PanelDark, Size = UDim2.new(1, 0, 0, 46), ZIndex = 6, Parent = othersList })
	UI.Corner(row, 10)
	if teamColor then
		UI.Stroke(row, 3, teamColor)
	end
	local face = UI.Make("ImageLabel", { BackgroundColor3 = C.White, Position = UDim2.fromOffset(4, 4), Size = UDim2.fromOffset(38, 38), ZIndex = 7, Parent = row })
	UI.Corner(face, 19)
	headshot(face, entry.UserId)
	local name = UI.Label({ Text = entry.Name, Position = UDim2.fromOffset(48, 3), Size = UDim2.new(1, -110, 0, 20), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 7, Parent = row })
	local barBack = UI.Make("Frame", { BackgroundColor3 = C.White, Position = UDim2.fromOffset(48, 27), Size = UDim2.new(1, -110, 0, 12), ZIndex = 7, Parent = row })
	UI.Corner(barBack, 6)
	local bar = UI.Make("Frame", { BackgroundColor3 = C.Green, Size = UDim2.fromScale(0, 1), ZIndex = 8, Parent = barBack })
	UI.Corner(bar, 6)
	local count = UI.Label({ Text = "0", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -6, 0, 6), Size = UDim2.fromOffset(54, 34), TextColor3 = C.Blue, ZIndex = 7, Parent = row })
	rows[entry.UserId] = { Row = row, Name = name, Bar = bar, Count = count }
end

local function updateRow(info)
	local r = rows[info.UserId]
	if not r then
		return
	end
	if info.Solved and not r.Solved then
		r.Solved = true
		if info.UserId ~= player.UserId then
			UI.Sound("OtherSolved")
		end
	end
	r.Count.Text = info.Solved and "✓" .. info.Count or tostring(info.Count)
	r.Count.TextColor3 = info.Solved and C.Green or (info.GaveUp or info.Gone) and C.Grey or C.Blue
	UI.Tween(r.Bar, 0.4, { Size = UDim2.fromScale(info.Progress or 0, 1) })
	r.Bar.BackgroundColor3 = info.Solved and C.Gold or C.Green
	if info.Gone then
		r.Name.Text = info.Name .. " (left)"
	elseif info.GaveUp then
		r.Name.Text = info.Name .. " (gave up)"
	end
end

-- bottom buttons
local hintButton = UI.Button({ Text = "HINT", Color = C.Gold, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 168, 1, -20), Size = UDim2.fromOffset(200, 50), Visible = false, ZIndex = 6, Parent = screen })
local hintCoins = UI.Label({ Text = "", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 168, 1, -74), Size = UDim2.fromOffset(200, 22), TextColor3 = C.White, Visible = false, ZIndex = 6, Parent = screen })
UI.TextStroke(hintCoins, 2)
local giveUpButton = UI.Button({ Text = "GIVE UP", Color = C.Red, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 16, 1, -20), Size = UDim2.fromOffset(140, 50), ZIndex = 6, Parent = screen })

-- how to play (opens by itself on your first round, and with the ? button)
local help = UI.Panel({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(600, 470), Visible = false, ZIndex = 35, Parent = screen })
UI.Label({ Text = "HOW TO PLAY", Position = UDim2.fromOffset(0, 12), Size = UDim2.new(1, 0, 0, 44), ZIndex = 36, Parent = help })
local helpText = UI.Label({
	Text = "A secret word is hiding between the two words, in dictionary (A to Z) order.\n\n"
		.. "Type any real word. You'll see how many dictionary words away it is from the secret word. You're never told if it's before or after!\n\n"
		.. "Your guess has to be between the two words. It replaces the word on its side, so the secret word is always between the top word (nearer A) and the bottom word (nearer Z). Each word shows how many words away it is.\n\n"
		.. "Find the secret word in as few guesses as you can. Fewest guesses wins!\n\n"
		.. "Stuck on the Daily? Buy a HINT to see the next letter of the secret word.",
	Position = UDim2.fromOffset(28, 64),
	Size = UDim2.new(1, -56, 1, -150),
	TextScaled = false,
	TextSize = 22,
	TextWrapped = true,
	Font = Enum.Font.GothamBold,
	TextYAlignment = Enum.TextYAlignment.Top,
	ZIndex = 36,
	Parent = help,
})
helpText.TextXAlignment = Enum.TextXAlignment.Left
local helpOk = UI.Button({ Text = "GOT IT!", Color = C.Green, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -18), Size = UDim2.fromOffset(200, 56), ZIndex = 37, Parent = help }, function()
	help.Visible = false
	UI.Deselect()
end)
local function showHelp()
	UI.PopIn(help)
	UI.Select(helpOk)
end
UI.Button({ Text = "?", Color = C.Orange, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 50, 0.5, 0), Size = UDim2.fromOffset(44, 44), ZIndex = 6, Parent = header }, showHelp)
local helpShown = false

-- ===== Showing words =====
local function commas(n)
	return (tostring(n):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", ""))
end

local function flip(card, label, number, text, distance)
	if label.Text == text then
		number.Text = commas(distance)
		return
	end
	task.spawn(function()
		UI.Tween(card, 0.12, { Size = UDim2.fromOffset(480, 4) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In).Completed:Wait()
		label.Text = text
		number.Text = commas(distance)
		UI.Tween(card, 0.3, { Size = UDim2.fromOffset(480, 84) }, Enum.EasingStyle.Back)
	end)
end

local best = nil -- { Word, Distance }
local function addHistory(word, distance, index)
	if not best or distance < best.Distance then
		best = { Word = word, Distance = distance }
		bestLabel.Text = distance == 0 and ("Solved: " .. word) or ("Closest: " .. word .. " (" .. distance .. ")")
	end
	local text, color = warmth(distance)
	local row = UI.Make("Frame", { BackgroundColor3 = color, Size = UDim2.new(1, -8, 0, 40), LayoutOrder = -index, ZIndex = 7, Parent = historyList })
	UI.Corner(row, 8)
	UI.Stroke(row, 2)
	local w = UI.Label({ Text = index .. ". " .. word, Position = UDim2.fromOffset(8, 2), Size = UDim2.new(1, -16, 0, 20), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = C.White, ZIndex = 8, Parent = row })
	UI.TextStroke(w, 1.5)
	local d = UI.Label({ Text = distance == 0 and text or distanceText(distance), Position = UDim2.fromOffset(8, 21), Size = UDim2.new(1, -16, 0, 16), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = C.White, ZIndex = 8, Parent = row })
	UI.TextStroke(d, 1.5)
	UI.PopIn(row)
end

local function showDistance(distance)
	local text, color = warmth(distance)
	distanceLabel.Text = distance == 0 and "YOU GOT IT!" or distanceText(distance)
	distanceLabel.TextColor3 = color
	warmthLabel.Text = text
	warmthLabel.TextColor3 = color
	UI.PopIn(distanceLabel)
	middle.BackgroundColor3 = color:Lerp(C.White, 0.75)
	UI.Tween(middle, 0.8, { BackgroundColor3 = C.Panel })
end

-- ===== Guessing =====
local busy = false
local function setError(text)
	errorLabel.Text = text or ""
	if text then
		UI.Shake(inputRow)
	end
end

local function canType()
	return current ~= nil and not current.Done and os.clock() >= current.StartAt and not help.Visible
end

local function submit()
	if busy or not canType() then
		return
	end
	local text = box.Text:gsub("^%s+", ""):gsub("%s+$", "")
	if text == "" then
		return
	end
	busy = true
	local result = Net.Ask("Guess", text)
	busy = false
	if not current then
		return
	end
	if not result.Ok then
		setError(result.Error)
		UI.Sound("Wrong")
		return
	end
	setError(nil)
	-- a higher "ding" for your best guess so far, a lower one otherwise
	if result.Solved then
		UI.Sound("Solve")
	elseif not best or result.Distance < best.Distance then
		UI.Sound("Closer", 1 + math.min(#current.Log, 12) * 0.03) -- (gets a little higher as you close in)
	else
		UI.Sound("Farther")
	end
	box.Text = ""
	current.Count = result.Count
	countLabel.Text = result.Count .. (result.Count == 1 and " guess" or " guesses")
	table.insert(current.Log, { Word = result.Word, Distance = result.Distance })
	addHistory(result.Word, result.Distance, #current.Log)
	showDistance(result.Distance)
	if result.Solved then
		current.Done = true
		secretLabel.Text = result.Word
		secretLabel.TextColor3 = C.Gold
		UI.PopIn(secretLabel)
		hintLabel.Text = current.Solo and "" or "Solved! Waiting for the others..."
		hintButton.Visible, hintCoins.Visible = false, false
		box.TextEditable = false
		return
	end
	flip(topCard, topLabel, topDistance, result.Left, result.LeftDistance)
	flip(bottomCard, bottomLabel, bottomDistance, result.Right, result.RightDistance)
	if not UI.IsGamepad() and not UI.IsTouch() then
		task.defer(function()
			box:CaptureFocus() -- keep typing without clicking again
		end)
	end
end

box.FocusLost:Connect(function(enterPressed)
	-- PC: Enter submits. Xbox/phone keyboards: finishing the keyboard submits.
	if enterPressed or UI.IsGamepad() or UI.IsTouch() then
		submit()
	end
end)
box:GetPropertyChangedSignal("Text"):Connect(function()
	local cleaned = box.Text:gsub("[^%a]", ""):sub(1, 30)
	if cleaned ~= box.Text then
		box.Text = cleaned
	end
	if errorLabel.Text ~= "" and box.Text ~= "" then
		errorLabel.Text = ""
	end
end)
UI.Button({ Text = "GUESS", Color = C.Green, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0), Size = UDim2.fromOffset(128, 62), ZIndex = 6, Parent = inputRow }, submit)

-- give up (press twice to be sure)
local giveUpArmed = false
giveUpButton.Activated:Connect(function()
	if not current or current.Done then
		return
	end
	if not giveUpArmed then
		giveUpArmed = true
		giveUpButton.Text = "SURE?"
		task.delay(3, function()
			giveUpArmed = false
			giveUpButton.Text = "GIVE UP"
		end)
		return
	end
	giveUpArmed = false
	giveUpButton.Text = "GIVE UP"
	current.Done = true
	box.TextEditable = false
	hintLabel.Text = current.Solo and "" or "You gave up. Waiting for the round to end..."
	Net.Ask("GiveUp")
end)

-- hints (Daily only): press once to see the price, again to buy
local hintCost = nil
local hintArmed = false
local function hintText()
	local pad = UI.IsGamepad() and "  ·  Y for a hint" or ""
	if hintCost == 0 then
		hintButton.Text = "FREE HINT"
		hintCoins.Text = "Hints are free in Practice" .. pad
		return
	end
	hintButton.Text = hintArmed and ("BUY FOR " .. tostring(hintCost) .. "?") or ("HINT (" .. tostring(hintCost) .. " coins)")
	local coins = Net.Data and Net.Data.Coins or 0
	hintCoins.Text = "You have " .. coins .. " coins" .. pad
end
local function showHintPattern(pattern)
	if pattern then
		secretLabel.Text = pattern
		secretLabel.TextColor3 = C.Orange
		UI.PopIn(secretLabel)
	end
end
local function pressHint()
	if not current or current.Done or not hintCost then
		return
	end
	if not hintArmed and hintCost > 0 then -- (paid hints ask "are you sure?" first; free ones don't)
		hintArmed = true
		hintText()
		task.delay(3, function()
			if hintArmed then
				hintArmed = false
				hintText()
			end
		end)
		return
	end
	hintArmed = false
	local result = Net.Ask("Hint")
	hintText()
	if result.Ok then
		showHintPattern(result.Hint)
		Notify.Toast("Hint: the secret word is " .. result.Hint, "gold")
	else
		Notify.Toast(result.Error or "Couldn't get a hint.", "error")
	end
end
hintButton.Activated:Connect(pressHint)
Net.ProfileChanged.Event:Connect(function()
	if hintButton.Visible then
		hintText()
	end
end)

-- Controller: X jumps to the text box
ContextActionService:BindAction("MW_Type", function(_, state)
	if state == Enum.UserInputState.Begin and canType() then
		box:CaptureFocus()
		return Enum.ContextActionResult.Sink
	end
	return Enum.ContextActionResult.Pass
end, false, Enum.KeyCode.ButtonX)
ContextActionService:BindAction("MW_Hint", function(_, state)
	if state == Enum.UserInputState.Begin and hintButton.Visible and current and not current.Done then
		pressHint()
		return Enum.ContextActionResult.Sink
	end
	return Enum.ContextActionResult.Pass
end, false, Enum.KeyCode.ButtonY)

-- ===== Timer and countdown =====
RunService.Heartbeat:Connect(function()
	if not current then
		return
	end
	local now = os.clock()
	if now < current.StartAt then
		local left = math.ceil(current.StartAt - now)
		if countdownLabel.Text ~= tostring(left) then
			UI.Sound("Tick")
			countdownLabel.Text = tostring(left)
			countdownLabel.Visible = true
			UI.PopIn(countdownLabel)
		end
	elseif countdownLabel.Visible and countdownLabel.Text ~= "GO!" then
		countdownLabel.Text = "GO!"
		UI.Sound("Go")
		UI.PopIn(countdownLabel)
		if not UI.IsTouch() and not UI.IsGamepad() then
			box:CaptureFocus()
		end
		task.delay(0.8, function()
			countdownLabel.Visible = false
		end)
	end
	local played = math.max(0, now - current.StartAt)
	if current.TimeLimit then
		local left = current.TimeLimit - played
		timerLabel.Text = UI.FormatTime(left)
		timerLabel.TextColor3 = left <= 30 and C.Red or C.Blue
		-- tick-tock for the last 10 seconds
		local second = math.ceil(left)
		if second <= 10 and second > 0 and second ~= current.LastTick and not current.Done then
			current.LastTick = second
			UI.Sound("Tick", 1.2)
		end
	else
		timerLabel.Text = UI.FormatTime(played)
	end
end)

-- ===== Round start =====
local function clear(frame)
	for _, child in frame:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
end

local results -- (results screen, made below)

Net.MatchStart.OnClientEvent:Connect(function(info)
	results.Visible = false
	current = {
		Id = info.Id,
		Mode = info.Mode,
		Solo = info.Mode == "Practice" or info.Mode == "Daily",
		StartAt = os.clock() + info.Countdown - (info.Elapsed or 0),
		TimeLimit = info.TimeLimit,
		Count = info.Count or 0,
		Log = {},
		Done = false,
	}
	if info.Mode == "Practice" then
		lastSetup = { "Practice", info.Difficulty }
	elseif info.Mode ~= "Daily" then
		lastSetup = { "Queue", info.Mode, info.Difficulty }
	else
		lastSetup = nil
	end
	Menus.SetInGame(true)
	screen.Visible = true
	modeLabel.Text = info.ModeName .. " · " .. tostring(info.Difficulty)
	countLabel.Text = current.Count .. " guesses"
	topLabel.Text, bottomLabel.Text = info.Left, info.Right
	topDistance.Text, bottomDistance.Text = commas(info.LeftDistance or 0), commas(info.RightDistance or 0)
	secretLabel.Text, secretLabel.TextColor3 = "? ? ? ? ?", C.Grey
	hintCost, hintArmed = info.HintCost, false
	hintButton.Visible, hintCoins.Visible = info.HintCost ~= nil, info.HintCost ~= nil
	if hintCost then
		hintText()
	end
	showHintPattern(info.Hint)
	distanceLabel.Text, distanceLabel.TextColor3 = "The secret word is between these two!", C.Ink
	warmthLabel.Text = ""
	box.Text, box.TextEditable = "", true
	errorLabel.Text, hintLabel.Text = "", ""
	countdownLabel.Visible = info.Countdown > 0
	countdownLabel.Text = ""
	clear(historyList)
	best = nil
	bestLabel.Text = ""
	for i, entry in info.Log or {} do
		table.insert(current.Log, entry)
		addHistory(string.upper(entry.Word), entry.Distance, i)
	end
	clear(othersList)
	table.clear(rows)
	others.Visible = #info.Players > 1
	for _, entry in info.Players do
		makeRow(entry)
	end
	if UI.IsGamepad() then
		hintLabel.Text = "Press X to type a guess"
	end
	UI.PopIn(board)
	help.Visible = false
	if not helpShown then
		helpShown = true
		showHelp()
		return
	end
	if info.Countdown <= 0 and not UI.IsGamepad() and not UI.IsTouch() then
		task.defer(function()
			box:CaptureFocus()
		end)
	end
end)

Net.Progress.OnClientEvent:Connect(function(matchId, info)
	if current and current.Id == matchId then
		updateRow(info)
	end
end)

-- ===== Results =====
results = UI.Panel({
	Name = "Results",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.52),
	Size = UDim2.fromOffset(620, 560),
	Visible = false,
	ZIndex = 40,
	Parent = UI.Root,
})
local resultTitle = UI.Label({ Text = "", Position = UDim2.fromOffset(0, 10), Size = UDim2.new(1, 0, 0, 64), ZIndex = 41, Parent = results })
UI.TextStroke(resultTitle, 4)
local answerLabel = UI.Label({ Text = "", Position = UDim2.fromOffset(20, 78), Size = UDim2.new(1, -40, 0, 40), ZIndex = 41, Parent = results })
local summaryLabel = UI.Label({ Text = "", Position = UDim2.fromOffset(20, 120), Size = UDim2.new(1, -40, 0, 28), TextColor3 = C.Blue, ZIndex = 41, Parent = results })
local rewardLabel = UI.Label({ Text = "", Position = UDim2.fromOffset(20, 150), Size = UDim2.new(1, -40, 0, 30), TextColor3 = C.Orange, ZIndex = 41, Parent = results })
local standingsList = UI.Make("ScrollingFrame", {
	BackgroundTransparency = 1,
	Position = UDim2.fromOffset(20, 190),
	Size = UDim2.new(1, -40, 1, -280),
	CanvasSize = UDim2.new(),
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	ScrollBarThickness = 6,
	BorderSizePixel = 0,
	ZIndex = 41,
	Parent = results,
}, { UI.Make("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }) })
local buttonRow = UI.Make("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -16), Size = UDim2.new(1, -40, 0, 60), ZIndex = 41, Parent = results }, {
	UI.Make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, Padding = UDim.new(0, 12) }),
})

local shareText = nil
local function closeResults()
	results.Visible = false
	if not current or current.Done then
		screen.Visible = false
		current = nil
		Menus.SetInGame(false)
	end
	UI.Deselect()
end

local againButton = UI.Button({ Name = "Again", Text = "PLAY AGAIN", Color = C.Green, Size = UDim2.fromOffset(180, 56), ZIndex = 42, Parent = buttonRow }, function()
	local setup = lastSetup
	closeResults()
	if setup then
		local result = Net.Ask(setup[1], setup[2], setup[3])
		if not result.Ok then
			Notify.Toast(result.Error or "Couldn't start.", "error")
		end
	end
end)
local shareButton = UI.Button({ Text = "SHARE", Color = C.Purple, Size = UDim2.fromOffset(150, 56), ZIndex = 42, Parent = buttonRow }, function()
	if not shareText then
		return
	end
	local ok = pcall(function()
		local channels = TextChatService:FindFirstChild("TextChannels")
		local general = channels and channels:FindFirstChild("RBXGeneral")
		general:SendAsync(shareText)
	end)
	Notify.Toast(ok and "Shared your result in chat!" or "Couldn't post to chat.", ok and "good" or "error")
end)
local lobbyButton = UI.Button({ Text = "LOBBY", Color = C.Blue, Size = UDim2.fromOffset(150, 56), ZIndex = 42, Parent = buttonRow }, closeResults)

-- confetti for wins
local function confetti()
	local colors = { C.Red, C.Blue, C.Green, C.Gold, C.Purple, C.Orange }
	for _ = 1, 70 do
		local piece = UI.Make("Frame", {
			BackgroundColor3 = colors[math.random(#colors)],
			Position = UDim2.new(math.random(), 0, -0.05, 0),
			Size = UDim2.fromOffset(math.random(8, 16), math.random(12, 22)),
			Rotation = math.random(0, 360),
			BorderSizePixel = 0,
			ZIndex = 45,
			Parent = UI.Root,
		})
		local time = math.random(18, 35) / 10
		UI.Tween(piece, time, { Position = UDim2.new(piece.Position.X.Scale + (math.random() - 0.5) * 0.2, 0, 1.1, 0), Rotation = piece.Rotation + math.random(-540, 540) }, Enum.EasingStyle.Sine, Enum.EasingDirection.In)
		task.delay(time, function()
			piece:Destroy()
		end)
	end
end

local function squares(distances, solved)
	local out = {}
	for _, d in distances do
		table.insert(out, d == 0 and "🟩" or d <= 50 and "🟧" or d <= 1000 and "🟨" or "⬜")
	end
	if not solved then
		table.insert(out, "❌")
	end
	return table.concat(out)
end

Net.MatchEnd.OnClientEvent:Connect(function(info)
	if current and current.Id == info.Id then
		current.Done = true
	end
	box:ReleaseFocus()
	box.TextEditable = false
	countdownLabel.Visible = false
	hintButton.Visible, hintCoins.Visible = false, false
	if info.Answer then
		secretLabel.Text, secretLabel.TextColor3 = info.Answer, C.Gold
	end

	-- title
	local title, color
	if info.Solo then
		if info.Solved then
			title, color = "SOLVED!", C.Gold
		else
			title, color = "SO CLOSE...", C.Grey
		end
	elseif info.Won then
		title, color = info.Mode == "Teams" and "TEAM VICTORY!" or "VICTORY!", C.Gold
	elseif info.Mode == "Teams" and not info.TeamWon then
		title, color = "DRAW", C.Grey
	else
		title, color = "DEFEAT", C.Red
	end
	resultTitle.Text, resultTitle.TextColor3 = title, color
	-- solved a Daily: offer Roblox's "turn on notifications" prompt, so we can remind them before their streak breaks
	-- (Roblox only shows it to 13+ players who haven't turned them on or seen it in the last 30 days)
	if info.Daily and info.Solved and Config.Notifications and Config.Notifications.StreakMessageId ~= "" then
		task.delay(3, function()
			local ok, service = pcall(game.GetService, game, "ExperienceNotificationService")
			if not ok or not service then
				return
			end
			local canOk, canPrompt = pcall(function()
				return service:CanPromptOptInAsync()
			end)
			if canOk and canPrompt then
				pcall(function()
					service:PromptOptIn()
				end)
			end
		end)
	end
	if not info.Solo and info.Won then
		UI.Sound("Win")
	elseif not info.Won and not (info.Solo and info.Solved) then
		UI.Sound("Lose")
	end
	answerLabel.Text = "The word was " .. tostring(info.Answer)
	if info.Solved then
		local hints = info.Share and info.Share.Hints or 0
		summaryLabel.Text = "You solved it in " .. info.Guesses .. " guesses" .. (info.Time and (" · " .. UI.FormatTime(info.Time)) or "") .. (hints > 0 and (" · " .. hints .. (hints == 1 and " hint" or " hints")) or "")
	else
		summaryLabel.Text = "Not solved this time (" .. info.Guesses .. " guesses)"
	end
	local rewards = {}
	if info.Coins and info.Coins > 0 then
		table.insert(rewards, "+" .. info.Coins .. " coins")
	end
	if info.XP and info.XP > 0 then
		table.insert(rewards, "+" .. info.XP .. " XP")
	end
	if info.RatingChange then
		table.insert(rewards, (info.RatingChange >= 0 and "+" or "") .. info.RatingChange .. " rating (" .. tostring(info.Rating) .. ")")
	end
	if info.Won and info.WinStreak and info.WinStreak > 1 then
		table.insert(rewards, info.WinStreak .. " win streak!")
	end
	if info.Daily and info.Solved and info.DailyStreak then
		table.insert(rewards, tostring(info.Difficulty) .. " Daily streak: " .. info.DailyStreak)
	end
	rewardLabel.Text = table.concat(rewards, "  ·  ")

	-- standings
	clear(standingsList)
	standingsList.Visible = not info.Solo
	for _, entry in info.Results do
		local mine = entry.UserId == player.UserId
		local row = UI.Make("Frame", { BackgroundColor3 = mine and Color3.fromRGB(255, 245, 200) or C.PanelDark, Size = UDim2.new(1, -8, 0, 44), LayoutOrder = entry.Place, ZIndex = 42, Parent = standingsList })
		UI.Corner(row, 10)
		if entry.Won then
			UI.Stroke(row, 3, C.Gold)
		end
		UI.Label({ Text = "#" .. entry.Place, Position = UDim2.fromOffset(6, 6), Size = UDim2.fromOffset(44, 32), TextColor3 = entry.Place == 1 and C.Gold or C.Ink, ZIndex = 43, Parent = row })
		local face = UI.Make("ImageLabel", { BackgroundColor3 = C.White, Position = UDim2.fromOffset(52, 4), Size = UDim2.fromOffset(36, 36), ZIndex = 43, Parent = row })
		UI.Corner(face, 18)
		headshot(face, entry.UserId)
		local team = entry.Team and (entry.Team == 1 and "  [Blue]" or "  [Red]") or ""
		UI.Label({ Text = entry.Name .. team, Position = UDim2.fromOffset(96, 8), Size = UDim2.new(0.5, -96, 0, 28), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 43, Parent = row })
		local detail
		if entry.Solved then
			detail = entry.Count .. " guesses · " .. UI.FormatTime(entry.Time or 0)
		elseif entry.Gone then
			detail = "left the game"
		else
			detail = "not solved (" .. entry.Count .. ")"
		end
		UI.Label({ Text = detail, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 10), Size = UDim2.new(0.5, -10, 0, 24), TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = entry.Solved and C.Green or C.Grey, ZIndex = 43, Parent = row })
	end
	results.Size = UDim2.fromOffset(620, info.Solo and 290 or 560)

	-- share (Daily only, never shows the word)
	shareText = nil
	if info.Daily and info.Share then
		local s = info.Share
		shareText = "MIDDLE WORD " .. tostring(info.Difficulty) .. " Daily #" .. info.Daily .. ": " .. (s.Solved and (s.Guesses .. " guesses in " .. UI.FormatTime(s.Time)) or "not solved") .. ((s.Hints or 0) > 0 and (" with " .. s.Hints .. (s.Hints == 1 and " hint" or " hints")) or "") .. " " .. squares(s.Distances or {}, s.Solved)
	end
	shareButton.Visible = shareText ~= nil
	againButton.Visible = lastSetup ~= nil
	lobbyButton.Text = "LOBBY"

	task.wait(info.Solo and 0.8 or 1.2) -- let them see the answer on the board first
	UI.PopIn(results)
	UI.Select(againButton.Visible and againButton or lobbyButton)
	if info.Won or (info.Solo and info.Solved) then
		confetti()
	else
		UI.Shake(results)
	end

	-- online rounds: the server sends everyone back to the lobby after a few seconds
	if not info.Solo and info.ResultsTime and info.ResultsTime > 0 then
		local id = info.Id
		for left = info.ResultsTime - 1, 1, -1 do
			if not results.Visible or (current and current.Id ~= id) then
				return
			end
			lobbyButton.Text = "LOBBY (" .. left .. ")"
			task.wait(1)
		end
		if results.Visible and (not current or current.Id == id) then
			closeResults()
		end
	end
end)

-- Escape/B closes the results
UserInputService.InputBegan:Connect(function(input)
	if results.Visible and (input.KeyCode == Enum.KeyCode.ButtonB) then
		closeResults()
	end
end)

return {}
