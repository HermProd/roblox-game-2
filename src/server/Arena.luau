-- Match arenas: a studded stage away from the lobby with a booth for every player (their name, guess
-- count and whether they've solved it) facing a big standings screen. Arenas are built when first
-- needed and reused. Players stand still in their booth while they play (the puzzle is on their screen).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local applyStuds = require(script.Parent.Studs)

local Arena = {}
Arena.__index = Arena

local MAX_BOOTHS = 8
local arenas = {}
local folder = nil

local DARK = Color3.fromRGB(35, 30, 55)
local TEAM_COLORS = { Color3.fromRGB(60, 150, 255), Color3.fromRGB(255, 90, 90) }
local BOOTH_COLORS = {
	Color3.fromRGB(255, 200, 40), Color3.fromRGB(80, 200, 120), Color3.fromRGB(70, 160, 255), Color3.fromRGB(255, 110, 170),
	Color3.fromRGB(170, 110, 255), Color3.fromRGB(255, 140, 60), Color3.fromRGB(60, 210, 210), Color3.fromRGB(240, 80, 80),
}

local function part(parent, props)
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	for key, value in props do
		p[key] = value
	end
	p.Parent = parent
	return p
end

local function label(parent, props)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = Enum.Font.FredokaOne
	l.TextScaled = true
	l.TextColor3 = Color3.new(1, 1, 1)
	for key, value in props do
		l[key] = value
	end
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 3
	stroke.Color = DARK
	stroke.Parent = l
	l.Parent = parent
	return l
end

local function surface(target, face, pixelsPerStud)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face or Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = pixelsPerStud or 40
	gui.LightInfluence = 0
	gui.Parent = target
	return gui
end

local function build(index)
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "Arenas"
		folder.Parent = workspace
	end
	local origin = CFrame.new(0, 0, 700 + (index - 1) * 260)
	local model = Instance.new("Model")
	model.Name = "Arena" .. index

	-- studded stage with a raised rim
	local floor = part(model, { Name = "Floor", Size = Vector3.new(110, 4, 80), CFrame = origin * CFrame.new(0, -2, 0), Color = Color3.fromRGB(90, 170, 255) })
	applyStuds(floor)
	for _, side in { -1, 1 } do
		local wall = part(model, { Name = "Rim", Size = Vector3.new(110, 3, 4), CFrame = origin * CFrame.new(0, 1.5, side * 38), Color = Color3.fromRGB(255, 205, 50) })
		applyStuds(wall)
		local sideWall = part(model, { Name = "Rim", Size = Vector3.new(4, 3, 80), CFrame = origin * CFrame.new(side * 53, 1.5, 0), Color = Color3.fromRGB(255, 205, 50) })
		applyStuds(sideWall)
	end
	-- a checkered strip down the middle, like a game show
	for i = -6, 6 do
		local tile = part(model, { Name = "Tile", Size = Vector3.new(7, 0.2, 7), CFrame = origin * CFrame.new(i * 7, 0.1, 6), Color = i % 2 == 0 and Color3.new(1, 1, 1) or Color3.fromRGB(255, 120, 170) })
		applyStuds(tile)
	end

	-- the big standings screen
	local screenSpot = origin * CFrame.new(0, 0, -30)
	for _, side in { -1, 1 } do
		local pillar = part(model, { Name = "ScreenPillar", Size = Vector3.new(4, 24, 4), CFrame = screenSpot * CFrame.new(side * 26, 12, 0), Color = Color3.fromRGB(255, 205, 50) })
		applyStuds(pillar, nil, true)
	end
	local screen = part(model, { Name = "Screen", Size = Vector3.new(48, 20, 1), CFrame = screenSpot * CFrame.new(0, 14, 0), Color = DARK })
	local screenGui = surface(screen, Enum.NormalId.Back, 20)
	local title = label(screenGui, { Size = UDim2.new(1, 0, 0.16, 0), Position = UDim2.fromScale(0, 0.02), Text = Config.GameName, TextColor3 = Color3.fromRGB(255, 215, 60) })
	local modeLabel = label(screenGui, { Size = UDim2.new(1, 0, 0.09, 0), Position = UDim2.fromScale(0, 0.18), Text = "" })
	local rows = {}
	for i = 1, MAX_BOOTHS do
		rows[i] = label(screenGui, {
			Size = UDim2.new(0.9, 0, 0.08, 0),
			Position = UDim2.new(0.05, 0, 0.29 + (i - 1) * 0.088, 0),
			Text = "",
			TextXAlignment = Enum.TextXAlignment.Left,
		})
	end
	part(model, { Name = "ScreenFrame", Size = Vector3.new(50, 22, 0.6), CFrame = screen.CFrame * CFrame.new(0, 0, -0.8), Color = Color3.fromRGB(255, 205, 50) }) -- (behind the screen)

	-- booths in a line, facing the screen
	local booths = {}
	for i = 1, MAX_BOOTHS do
		local x = (i - (MAX_BOOTHS + 1) / 2) * 11.5
		local spot = origin * CFrame.new(x, 0, 18) -- (they face -Z, the screen)
		local pad = part(model, { Name = "BoothPad", Size = Vector3.new(9, 1.2, 9), CFrame = spot * CFrame.new(0, 0.6, 0), Color = BOOTH_COLORS[i] })
		applyStuds(pad)
		local desk = part(model, { Name = "Desk", Size = Vector3.new(7, 3.6, 1.6), CFrame = spot * CFrame.new(0, 3, -4), Color = Color3.fromRGB(245, 245, 250) })
		applyStuds(desk)
		local sign = part(model, { Name = "BoothSign", Size = Vector3.new(8, 3.4, 0.4), CFrame = spot * CFrame.new(0, 9.5, -4.4), Color = DARK })
		local back = surface(sign, Enum.NormalId.Back, 40) -- (the side facing the screen... and the crowd)
		local front = surface(sign, Enum.NormalId.Front, 40)
		local texts = {}
		for _, gui in { front, back } do
			table.insert(texts, {
				name = label(gui, { Size = UDim2.new(1, 0, 0.42, 0), Position = UDim2.fromScale(0, 0.04), Text = "" }),
				info = label(gui, { Size = UDim2.new(1, 0, 0.4, 0), Position = UDim2.fromScale(0, 0.52), Text = "", TextColor3 = Color3.fromRGB(255, 220, 120) }),
			})
		end
		for _, side in { -1, 1 } do
			part(model, { Name = "SignPost", Size = Vector3.new(0.6, 5, 0.6), CFrame = spot * CFrame.new(side * 3.6, 6.3, -4.4), Color = Color3.fromRGB(245, 245, 250) })
		end
		local glow = part(model, { Name = "SolvedGlow", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.3, 9.5, 9.5), CFrame = spot * CFrame.new(0, 1.3, 0) * CFrame.Angles(0, 0, math.pi / 2), Color = Color3.fromRGB(120, 255, 140), Material = Enum.Material.Neon, Transparency = 1, CanCollide = false })
		local sparkles = Instance.new("Sparkles")
		sparkles.SparkleColor = Color3.fromRGB(255, 230, 100)
		sparkles.Enabled = false
		sparkles.Parent = glow
		booths[i] = { spot = spot, pad = pad, texts = texts, glow = glow, sparkles = sparkles, color = BOOTH_COLORS[i] }
	end
	model.Parent = folder

	return setmetatable({ Index = index, Model = model, Booths = booths, Rows = rows, ModeLabel = modeLabel, Title = title, Free = true, Seats = {}, Info = {} }, Arena)
end

-- A free arena (builds a new one if they're all busy)
function Arena.Acquire()
	for _, arena in arenas do
		if arena.Free then
			arena.Free = false
			return arena
		end
	end
	local arena = build(#arenas + 1)
	table.insert(arenas, arena)
	arena.Free = false
	return arena
end

local function setText(booth, name, info)
	for _, t in booth.texts do
		t.name.Text = name
		t.info.Text = info
	end
end

function Arena:SetMode(text)
	self.ModeLabel.Text = text
end

-- Puts each player in a booth (spread out from the middle) and keeps them there
function Arena:Seat(players, teams)
	local count = #players
	local first = math.floor((MAX_BOOTHS - count) / 2) + 1
	for i, player in players do
		local booth = self.Booths[first + i - 1]
		self.Seats[player] = booth
		local color = teams and teams[player] and TEAM_COLORS[teams[player]] or booth.color
		booth.pad.Color = color
		setText(booth, player.DisplayName, "0 guesses")
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if root and humanoid then
			if humanoid.SeatPart then -- (someone sitting on a bench: get them up first)
				local weld = humanoid.SeatPart:FindFirstChild("SeatWeld")
				if weld then
					weld:Destroy()
				end
				humanoid.Sit = false
			end
			character:PivotTo(booth.spot * CFrame.new(0, 4.5, 0))
			humanoid:SetAttribute("NormalSpeed", humanoid.WalkSpeed)
			humanoid:SetAttribute("NormalJump", humanoid.JumpPower)
			humanoid.WalkSpeed = 0
			humanoid.JumpPower = 0
			humanoid:SetAttribute("NormalJumpHeight", humanoid.JumpHeight)
			humanoid.JumpHeight = 0
		end
	end
	self:Redraw()
end

-- A player's guesses/solved changed
function Arena:Update(player, info)
	self.Info[player] = info
	local booth = self.Seats[player]
	if booth then
		local status
		if info.Solved then
			status = "SOLVED in " .. info.Count .. "!"
		elseif info.Gone then
			status = "Left the game"
		elseif info.GaveUp then
			status = "Gave up"
		else
			status = info.Count .. (info.Count == 1 and " guess" or " guesses")
		end
		setText(booth, player.DisplayName, status)
		booth.glow.Transparency = info.Solved and 0.2 or 1
		booth.sparkles.Enabled = info.Solved == true
	end
	self:Redraw()
end

-- Standings on the big screen: solved first (fewest guesses), then everyone else
function Arena:Redraw()
	local list = {}
	for player, info in self.Info do
		if self.Seats[player] then
			table.insert(list, info)
		end
	end
	table.sort(list, function(a, b)
		if a.Solved ~= b.Solved then
			return a.Solved
		end
		if a.Solved then
			if a.Count ~= b.Count then
				return a.Count < b.Count
			end
			return (a.Time or 0) < (b.Time or 0)
		end
		return (a.Progress or 0) > (b.Progress or 0)
	end)
	for i, row in self.Rows do
		local info = list[i]
		if info then
			local mark = info.Solved and ("SOLVED  " .. info.Count .. " guesses") or (info.Count .. " guesses")
			row.Text = i .. ".  " .. info.Name .. "   —   " .. mark
			row.TextColor3 = info.Solved and Color3.fromRGB(140, 255, 150) or Color3.new(1, 1, 1)
		else
			row.Text = ""
		end
	end
end

-- Match over: let everyone move again and clear the arena for the next match
function Arena:Release()
	for player in self.Seats do
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			humanoid.WalkSpeed = humanoid:GetAttribute("NormalSpeed") or 16
			humanoid.JumpPower = humanoid:GetAttribute("NormalJump") or 50
			humanoid.JumpHeight = humanoid:GetAttribute("NormalJumpHeight") or 7.2
		end
	end
	for i, booth in self.Booths do
		setText(booth, "", "")
		booth.glow.Transparency = 1
		booth.sparkles.Enabled = false
		booth.pad.Color = BOOTH_COLORS[i]
	end
	for _, row in self.Rows do
		row.Text = ""
	end
	self.ModeLabel.Text = ""
	self.Seats = {}
	self.Info = {}
	self.Free = true
end

return Arena
