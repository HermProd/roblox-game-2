-- The Daily Rewards window: a 7-day calendar of login gifts. It pops up by itself when you join and
-- today's gift is waiting (and the 🎁 Gift button opens it any time). Claiming asks the server.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UI = require(script.Parent.UI)
local Net = require(script.Parent.Net)
local Notify = require(script.Parent.Notify)
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Format = require(Shared:WaitForChild("Format"))
local C = UI.Colors

local Rewards = {}
Rewards.Closed = Instance.new("BindableEvent") -- (the tutorial waits for this)

local OUTLINE = Color3.fromRGB(20, 14, 35)
local DAYS = #Config.LoginRewards

local function text(props)
	local label = UI.Label(props)
	label.TextColor3 = props.TextColor3 or C.White
	UI.TextStroke(label, 2)
	return label
end

local window = UI.Make("Frame", {
	Name = "DailyRewards",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(780, 380),
	BackgroundColor3 = Color3.new(1, 1, 1),
	Visible = false,
	ZIndex = 35,
	Parent = UI.Root,
})
UI.Corner(window, 18)
UI.Stroke(window, 6, OUTLINE)
UI.Make("UIGradient", { Color = ColorSequence.new(Color3.fromRGB(255, 170, 60), Color3.fromRGB(230, 90, 40)), Rotation = 90, Parent = window })
local icon = text({ Text = "🎁", Position = UDim2.fromOffset(-24, -40), Size = UDim2.fromOffset(78, 78), ZIndex = 3, Parent = window })
icon.Rotation = -12
local title = text({ Text = "DAILY REWARDS", Position = UDim2.fromOffset(54, -28), Size = UDim2.fromOffset(420, 56), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 3, Parent = window })
title:FindFirstChildOfClass("UIStroke").Thickness = 4
local close = UI.Button({ Name = "CloseRewards", Text = "X", Color = C.Red, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -4, 0, 4), Size = UDim2.fromOffset(58, 58), Rotation = 10, ZIndex = 3, Parent = window }, function()
	Rewards.Close()
end)
close:FindFirstChildOfClass("UIStroke").Thickness = 4
local subtitle = text({ Text = "", Position = UDim2.fromOffset(20, 38), Size = UDim2.new(1, -40, 0, 30), Font = Enum.Font.GothamBold, Parent = window })

-- the 7 days
local tiles = {}
local tileWidth = 96
for day = 1, DAYS do
	local big = day == DAYS
	local tile = UI.Make("Frame", { BackgroundColor3 = Color3.new(1, 1, 1), Position = UDim2.fromOffset(20 + (day - 1) * (tileWidth + 10), 84), Size = UDim2.fromOffset(tileWidth, 180), Parent = window })
	UI.Corner(tile, 14)
	local stroke = UI.Stroke(tile, 4, OUTLINE)
	local color = big and Color3.fromRGB(170, 90, 255) or Color3.fromRGB(70, 150, 255)
	UI.Make("UIGradient", { Color = ColorSequence.new(color:Lerp(Color3.new(1, 1, 1), 0.3), color:Lerp(Color3.new(0, 0, 0), 0.2)), Rotation = 90, Parent = tile })
	text({ Text = "DAY " .. day, Position = UDim2.fromOffset(4, 6), Size = UDim2.new(1, -8, 0, 26), Parent = tile })
	if big then
		text({ Text = "💰", Position = UDim2.fromOffset(14, 38), Size = UDim2.new(1, -28, 0, 62), Parent = tile })
	else
		local coin = UI.Make("Frame", { BackgroundColor3 = Color3.fromRGB(255, 215, 70), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 42), Size = UDim2.fromOffset(54, 54), Parent = tile })
		UI.Corner(coin, 27)
		UI.Stroke(coin, 4, Color3.fromRGB(150, 100, 20))
		UI.Label({ Text = "C", Size = UDim2.fromScale(1, 1), TextColor3 = Color3.fromRGB(190, 130, 20), Parent = coin })
	end
	local amount = text({ Text = "", Position = UDim2.fromOffset(4, 104), Size = UDim2.new(1, -8, 0, 32), TextColor3 = Color3.fromRGB(255, 230, 80), Parent = tile })
	local note = text({ Text = big and "BIG GIFT!" or "", Position = UDim2.fromOffset(4, 140), Size = UDim2.new(1, -8, 0, 22), Font = Enum.Font.GothamBold, Parent = tile })
	-- claimed: a dark cover with a big check
	local done = UI.Make("Frame", { BackgroundColor3 = OUTLINE, BackgroundTransparency = 0.35, Size = UDim2.fromScale(1, 1), Visible = false, ZIndex = 3, Parent = tile })
	UI.Corner(done, 14)
	text({ Text = "✅", Position = UDim2.fromScale(0.2, 0.25), Size = UDim2.fromScale(0.6, 0.4), ZIndex = 4, Parent = done })
	tiles[day] = { Tile = tile, Stroke = stroke, Amount = amount, Note = note, Done = done }
end

local claimButton
local claiming = false
local function refresh(p)
	if not p then
		return
	end
	local today = math.min(p.LoginDay or 1, DAYS)
	local vip = Players.LocalPlayer:GetAttribute("VIP") == true
	for day, t in tiles do
		local coins = Config.LoginRewards[day] * (vip and 2 or 1)
		t.Amount.Text = Format.Number(coins)
		local claimed = day < today or (day == today and not p.CanClaimLogin)
		t.Done.Visible = claimed
		t.Stroke.Color = (day == today and p.CanClaimLogin) and Color3.fromRGB(255, 240, 90) or OUTLINE
		t.Stroke.Thickness = (day == today and p.CanClaimLogin) and 6 or 4
		if day == today and p.CanClaimLogin then
			t.Note.Text = "TODAY!"
		elseif day == DAYS then
			t.Note.Text = "BIG GIFT!"
		else
			t.Note.Text = ""
		end
	end
	subtitle.Text = p.CanClaimLogin and ("Day " .. (p.LoginDay or 1) .. " in a row! Come back every day for bigger gifts" .. (vip and "  ·  VIP: 2x coins!" or "."))
		or "You got today's gift! Come back tomorrow (miss a day and it starts over)."
	claimButton.Text = p.CanClaimLogin and "CLAIM!" or "COME BACK TOMORROW"
	claimButton.BackgroundColor3 = p.CanClaimLogin and C.Green or C.Grey
end

claimButton = UI.Button({ Name = "ClaimReward", Text = "CLAIM!", Color = C.Green, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -18), Size = UDim2.fromOffset(320, 66), Parent = window }, function()
	if claiming or not (Net.Data and Net.Data.CanClaimLogin) then
		return
	end
	claiming = true
	local day = math.min(Net.Data.LoginDay or 1, DAYS)
	local result = Net.Ask("ClaimLogin")
	if result.Ok then
		local t = tiles[day]
		t.Done.Visible = true
		UI.PopIn(t.Done)
		task.wait(1.4)
		Rewards.Close()
	else
		Notify.Toast(result.Error or "Couldn't claim right now.", "error")
	end
	claiming = false
end)
claimButton:FindFirstChildOfClass("UIStroke").Thickness = 4

-- today's tile bobs up and down so it's easy to spot
task.spawn(function()
	while true do
		if window.Visible and Net.Data and Net.Data.CanClaimLogin then
			local t = tiles[math.min(Net.Data.LoginDay or 1, DAYS)]
			if t then
				t.Tile.Position = UDim2.fromOffset(t.Tile.Position.X.Offset, 84 + math.sin(os.clock() * 5) * 5)
			end
		end
		task.wait(0.03)
	end
end)

Net.ProfileChanged.Event:Connect(refresh)
Players.LocalPlayer:GetAttributeChangedSignal("VIP"):Connect(function()
	refresh(Net.Data)
end)

function Rewards.Open()
	refresh(Net.Data)
	if not window.Visible then
		UI.PopIn(window)
	end
	UI.Select(claimButton.BackgroundColor3 == C.Green and claimButton or close)
end

function Rewards.Close()
	local wasOpen = window.Visible
	window.Visible = false
	for _, t in tiles do
		t.Tile.Position = UDim2.fromOffset(t.Tile.Position.X.Offset, 84)
	end
	if wasOpen then
		UI.Deselect()
		Rewards.Closed:Fire()
	end
end

function Rewards.IsOpen()
	return window.Visible
end

-- Pop up by itself once when you join, if today's gift is waiting
local shownOnJoin = false
local function maybeShowOnJoin(p)
	if shownOnJoin or not p then
		return
	end
	shownOnJoin = true
	if p.CanClaimLogin then
		task.delay(1.5, function()
			if Rewards.CanAutoOpen == nil or Rewards.CanAutoOpen() then
				Rewards.Open()
			end
		end)
	end
end
Net.ProfileChanged.Event:Connect(maybeShowOnJoin)
maybeShowOnJoin(Net.Data)

return Rewards
