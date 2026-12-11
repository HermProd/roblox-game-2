-- Toasts (small messages at the top) and big announcements across the middle of the screen.
local UI = require(script.Parent.UI)
local Net = require(script.Parent.Net)
local C = UI.Colors

local Notify = {}

local holder = UI.Make("Frame", {
	Name = "Toasts",
	BackgroundTransparency = 1,
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 74),
	Size = UDim2.fromOffset(560, 300),
	ZIndex = 50,
	Parent = UI.Root,
}, {
	UI.Make("UIListLayout", {
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		Padding = UDim.new(0, 6),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}),
})

local kinds = {
	info = C.Blue,
	error = C.Red,
	gold = C.Gold,
	good = C.Green,
}

local order = 0
function Notify.Toast(text, kind)
	order += 1
	local color = kinds[kind or "info"] or C.Blue
	local toast = UI.Make("Frame", {
		BackgroundColor3 = color,
		Size = UDim2.fromOffset(0, 40),
		AutomaticSize = Enum.AutomaticSize.X,
		LayoutOrder = order,
		ZIndex = 50,
		Parent = holder,
	})
	UI.Corner(toast, 12)
	UI.Stroke(toast, 3)
	UI.Make("UIPadding", { PaddingLeft = UDim.new(0, 16), PaddingRight = UDim.new(0, 16), Parent = toast })
	local label = UI.Label({
		Text = text,
		TextScaled = false,
		TextSize = 22,
		TextColor3 = C.White,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromScale(0, 1),
		ZIndex = 51,
		Parent = toast,
	})
	UI.TextStroke(label, 2)
	UI.PopIn(toast)
	task.delay(3.5, function()
		UI.Tween(toast, 0.3, { BackgroundTransparency = 1 })
		UI.Tween(label, 0.3, { TextTransparency = 1 })
		task.wait(0.3)
		toast:Destroy()
	end)
end

local banner = UI.Make("Frame", {
	Name = "Announce",
	BackgroundTransparency = 1,
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.32),
	Size = UDim2.fromOffset(800, 140),
	Visible = false,
	ZIndex = 60,
	Parent = UI.Root,
})
local bannerTitle = UI.Label({ Size = UDim2.fromScale(1, 0.62), TextColor3 = C.Gold, ZIndex = 61, Parent = banner })
UI.TextStroke(bannerTitle, 4)
local bannerSub = UI.Label({ Position = UDim2.fromScale(0, 0.64), Size = UDim2.fromScale(1, 0.32), TextColor3 = C.White, ZIndex = 61, Parent = banner })
UI.TextStroke(bannerSub, 3)

local bannerToken = 0
function Notify.Announce(title, subtitle)
	bannerToken += 1
	local token = bannerToken
	bannerTitle.Text = title
	bannerSub.Text = subtitle or ""
	bannerTitle.TextTransparency, bannerSub.TextTransparency = 0, 0
	UI.PopIn(banner)
	task.delay(3, function()
		if token ~= bannerToken then
			return
		end
		UI.Tween(bannerTitle, 0.4, { TextTransparency = 1 })
		UI.Tween(bannerSub, 0.4, { TextTransparency = 1 })
		task.wait(0.4)
		if token == bannerToken then
			banner.Visible = false
		end
	end)
end

Net.Toast.OnClientEvent:Connect(Notify.Toast)
Net.Announce.OnClientEvent:Connect(Notify.Announce)

return Notify
