-- The ADMIN button and panel (only shown to admins; the server checks every admin action anyway).
-- Pick a player in this server, then give (or take) coins and give chair skins.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UI = require(script.Parent.UI)
local Net = require(script.Parent.Net)
local Notify = require(script.Parent.Notify)
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Format = require(Shared:WaitForChild("Format"))
local Crates = require(Shared:WaitForChild("Crates"))
local C = UI.Colors

local Admin = {}
local player = Players.LocalPlayer

local panel = UI.Panel({
	Name = "AdminPanel",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(820, 520),
	BackgroundColor3 = Color3.fromRGB(40, 35, 60),
	Visible = false,
	ZIndex = 40,
	Parent = UI.Root,
})
local title = UI.Label({ Text = "ADMIN", Position = UDim2.fromOffset(20, 10), Size = UDim2.fromOffset(300, 44), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = C.Red, Parent = panel })
UI.TextStroke(title, 2)
UI.Button({ Text = "X", Color = C.Red, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 12), Size = UDim2.fromOffset(48, 44), Parent = panel }, function()
	Admin.Close()
end)

-- left: the players in this server
local listLabel = UI.Label({ Text = "PLAYERS", Position = UDim2.fromOffset(20, 60), Size = UDim2.fromOffset(240, 28), TextColor3 = C.White, Parent = panel })
UI.TextStroke(listLabel, 2)
local playerList = UI.Make("ScrollingFrame", {
	BackgroundColor3 = Color3.fromRGB(25, 22, 40),
	BorderSizePixel = 0,
	Position = UDim2.fromOffset(20, 92),
	Size = UDim2.fromOffset(240, 360),
	CanvasSize = UDim2.new(),
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	ScrollBarThickness = 6,
	Parent = panel,
}, { UI.Make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }), UI.Make("UIPadding", { PaddingTop = UDim.new(0, 6), PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6) }) })
UI.Corner(playerList, 10)

local selected = nil -- { UserId, Name, Coins }
local targetLabel = UI.Label({ Text = "", Position = UDim2.fromOffset(280, 60), Size = UDim2.new(1, -300, 0, 32), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = C.Gold, Parent = panel })
UI.TextStroke(targetLabel, 2)
local function showTarget()
	targetLabel.Text = selected and ("Giving to: " .. selected.Name .. "  (" .. Format.Number(selected.Coins) .. " coins)") or "Pick a player on the left"
end

local refreshList
local firstButton = nil
refreshList = function()
	local result = Net.Ask("AdminPlayers")
	if not result.Ok then
		Notify.Toast(result.Error or "Couldn't load players.", "error")
		return
	end
	for _, child in playerList:GetChildren() do
		if child:IsA("TextButton") then
			child:Destroy()
		end
	end
	firstButton = nil
	for i, info in result.Players do
		local isMe = info.UserId == player.UserId
		local button = UI.Button({ Name = "AdminPlayer", Text = info.DisplayName .. (isMe and " (you)" or ""), Color = isMe and C.Purple or C.Blue, Size = UDim2.new(1, 0, 0, 40), LayoutOrder = isMe and 0 or i, Parent = playerList }, function()
			selected = info
			showTarget()
		end)
		if isMe then
			firstButton = button
			if not selected or selected.UserId == info.UserId then
				selected = info
			end
		elseif selected and selected.UserId == info.UserId then
			selected = info
		end
	end
	showTarget()
end
UI.Button({ Text = "REFRESH", Color = C.Grey, Position = UDim2.fromOffset(20, 460), Size = UDim2.fromOffset(240, 42), Parent = panel }, function()
	refreshList()
end)

-- right top: coins
local coinsLabel = UI.Label({ Text = "COINS", Position = UDim2.fromOffset(280, 100), Size = UDim2.fromOffset(200, 28), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = C.White, Parent = panel })
UI.TextStroke(coinsLabel, 2)
local function giveCoins(amount)
	if not selected then
		Notify.Toast("Pick a player first.", "error")
		return
	end
	local result = Net.Ask("AdminGiveCoins", selected.UserId, amount)
	if result.Ok then
		selected.Coins = result.Coins
		showTarget()
		Notify.Toast((amount > 0 and "Gave " or "Took ") .. Format.Number(math.abs(amount)) .. " coins (" .. selected.Name .. ")", "good")
	else
		Notify.Toast(result.Error or "Couldn't do that.", "error")
	end
end
for i, amount in { 100, 1000, 10000, 100000, -1000 } do
	UI.Button({ Name = "AdminCoins", Text = (amount > 0 and "+" or "") .. Format.Number(amount), Color = amount > 0 and C.Green or C.Red, Position = UDim2.fromOffset(280 + (i - 1) * 104, 132), Size = UDim2.fromOffset(96, 44), Parent = panel }, function()
		giveCoins(amount)
	end)
end
local amountBox = UI.Make("TextBox", { Name = "AdminAmount", PlaceholderText = "Other amount", Text = "", Font = UI.Font, TextScaled = true, BackgroundColor3 = C.Panel, TextColor3 = C.Ink, ClearTextOnFocus = false, Position = UDim2.fromOffset(280, 184), Size = UDim2.fromOffset(200, 40), Parent = panel })
UI.Corner(amountBox, 10)
UI.Button({ Text = "GIVE", Color = C.Green, Position = UDim2.fromOffset(488, 184), Size = UDim2.fromOffset(100, 40), Parent = panel }, function()
	local amount = tonumber((string.gsub(amountBox.Text, "[^%d%-]", "")))
	if amount then
		giveCoins(amount)
	else
		Notify.Toast("Type a number first.", "error")
	end
end)

-- right bottom: chair skins
local skinsLabel = UI.Label({ Text = "CHAIR SKINS", Position = UDim2.fromOffset(280, 236), Size = UDim2.fromOffset(240, 28), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = C.White, Parent = panel })
UI.TextStroke(skinsLabel, 2)
local function giveSkin(id)
	if not selected then
		Notify.Toast("Pick a player first.", "error")
		return
	end
	local result = Net.Ask("AdminGiveSkin", selected.UserId, id)
	if result.Ok then
		Notify.Toast(result.Given > 0 and ("Gave " .. (id == "ALL" and (result.Given .. " skins") or Crates.Skins[id].Name) .. " to " .. selected.Name) or (selected.Name .. " already has that."), "good")
	else
		Notify.Toast(result.Error or "Couldn't do that.", "error")
	end
end
UI.Button({ Name = "AdminAllSkins", Text = "GIVE ALL SKINS", Color = C.Orange, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -20, 0, 230), Size = UDim2.fromOffset(220, 40), Parent = panel }, function()
	giveSkin("ALL")
end)
local skinGrid = UI.Make("ScrollingFrame", {
	BackgroundColor3 = Color3.fromRGB(25, 22, 40),
	BorderSizePixel = 0,
	Position = UDim2.fromOffset(280, 278),
	Size = UDim2.new(1, -300, 0, 224),
	CanvasSize = UDim2.new(),
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	ScrollBarThickness = 6,
	Parent = panel,
}, { UI.Make("UIGridLayout", { CellSize = UDim2.fromOffset(122, 40), CellPadding = UDim2.fromOffset(6, 6), SortOrder = Enum.SortOrder.LayoutOrder }), UI.Make("UIPadding", { PaddingTop = UDim.new(0, 6), PaddingLeft = UDim.new(0, 6) }) })
UI.Corner(skinGrid, 10)
for order, id in Crates.SortedSkinIds() do
	if id ~= Crates.Default then
		local skin = Crates.Skins[id]
		local button = UI.Button({ Name = "AdminSkin", Text = skin.Name, Color = Crates.Rarities[skin.Rarity].Color, LayoutOrder = order, Parent = skinGrid }, function()
			giveSkin(id)
		end)
		button.TextScaled = true
	end
end

-- ===== the HUD button =====
local adminButton = nil
function Admin.Init(hud, closeOthers)
	adminButton = UI.Button({ Name = "AdminButton", Text = "ADMIN", Color = C.Red, Position = UDim2.fromOffset(112, 196), Size = UDim2.fromOffset(150, 44), Visible = player:GetAttribute("IsAdmin") == true, Parent = hud }, function()
		if panel.Visible then
			Admin.Close()
		else
			closeOthers()
			UI.PopIn(panel)
			refreshList()
			UI.Select(firstButton)
		end
	end)
	player:GetAttributeChangedSignal("IsAdmin"):Connect(function()
		adminButton.Visible = player:GetAttribute("IsAdmin") == true
	end)
end

function Admin.Close()
	panel.Visible = false
	UI.Deselect()
end

function Admin.IsOpen()
	return panel.Visible
end

return Admin
