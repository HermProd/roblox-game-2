-- The lobby: a classic studded baseplate world where players hang out between matches.
--   * The Matchmaking Circle in the middle: step up to a pad to queue for 1v1, 2v2 or Free For All,
--     or start Practice / the Daily Puzzle.
--   * Leaderboards (Most Wins, today's Easy and Hard Daily), the Word of the Day board, the Daily Reward
--     station, the Winner's Showcase (the last match winner, as a statue), benches to sit on.
--   * Decorations: lamp posts, flower beds, giant letter blocks, a hop-up tower, trees, and blocky snowy
--     mountains all around the edge.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WordOfDay = require(ReplicatedStorage.Shared.WordOfDay)
local applyStuds = require(script.Parent.Studs)
local Leaderboards = require(script.Parent.Leaderboards)

local Lobby = {}

local DARK = Color3.fromRGB(35, 30, 55)
local GOLD = Color3.fromRGB(255, 205, 50)
local WHITE = Color3.fromRGB(245, 245, 250)
local SPAWN = CFrame.new(0, 4, 52)
local MAP_SIZE = 370 -- the lobby floor is MAP_SIZE x MAP_SIZE studs (was 420: about 22% less ground)
local FLOOR_GREEN = Color3.fromRGB(75, 151, 75) -- one green for the whole floor

local model = nil
local winnerSign, winnerStatue, winnerSpot = nil, nil, nil
local wordLabel, meaningLabel = nil, nil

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

local function studded(parent, props, allSides)
	local p = part(parent, props)
	applyStuds(p, nil, allSides)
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
	gui.PixelsPerStud = pixelsPerStud or 30
	gui.LightInfluence = 0
	gui.Parent = target
	return gui
end

local function billboard(parent, text, color, offset)
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(260, 70)
	gui.StudsOffset = offset or Vector3.new(0, 5, 0)
	gui.MaxDistance = 120
	gui.Parent = parent
	label(gui, { Size = UDim2.fromScale(1, 1), Text = text, TextColor3 = color or Color3.new(1, 1, 1) })
	return gui
end

-- A sign board on two posts, facing the way `cf` looks (-Z side is the front)
local function board(cf, width, height, color)
	for _, side in { -1, 1 } do
		studded(model, { Name = "BoardPost", Size = Vector3.new(2, height + 4, 2), CFrame = cf * CFrame.new(side * (width / 2 + 1), (height + 4) / 2, 0), Color = color }, true)
	end
	local panel = part(model, { Name = "Board", Size = Vector3.new(width, height, 1), CFrame = cf * CFrame.new(0, height / 2 + 4, 0), Color = DARK })
	part(model, { Name = "BoardTrim", Size = Vector3.new(width + 1, height + 1, 0.6), CFrame = panel.CFrame * CFrame.new(0, 0, 0.6), Color = color })
	return panel
end

local function prompt(parent, action, object, callback)
	local p = Instance.new("ProximityPrompt")
	p.ActionText = action
	p.ObjectText = object
	p.HoldDuration = 0
	p.MaxActivationDistance = 12
	p.RequiresLineOfSight = false
	p.KeyboardKeyCode = Enum.KeyCode.E
	p.GamepadKeyCode = Enum.KeyCode.ButtonX
	p.Parent = parent
	p.Triggered:Connect(callback)
	return p
end

-- A blocky tree
local function tree(position, rng)
	local height = rng:NextInteger(6, 10)
	studded(model, { Name = "Trunk", Size = Vector3.new(2, height, 2), Position = position + Vector3.new(0, height / 2, 0), Color = Color3.fromRGB(125, 85, 50) }, true)
	local leaves = rng:NextInteger(7, 10)
	studded(model, { Name = "Leaves", Size = Vector3.new(leaves, leaves * 0.8, leaves), Position = position + Vector3.new(0, height + leaves * 0.3, 0), Color = Color3.fromRGB(60, 175, 70) }, true)
	studded(model, { Name = "Leaves", Size = Vector3.new(leaves * 0.6, leaves * 0.5, leaves * 0.6), Position = position + Vector3.new(0, height + leaves * 0.85, 0), Color = Color3.fromRGB(80, 195, 85) }, true)
end

-- A classic park bench you can sit on
local function bench(cf, color)
	local seat = Instance.new("Seat")
	seat.Name = "BenchSeat"
	seat.Anchored = true
	seat.Size = Vector3.new(6, 1, 2.4)
	seat.CFrame = cf * CFrame.new(0, 1.6, 0)
	seat.Color = color
	seat.TopSurface = Enum.SurfaceType.Smooth
	seat.Parent = model
	applyStuds(seat)
	studded(model, { Name = "BenchBack", Size = Vector3.new(6, 2.4, 0.6), CFrame = cf * CFrame.new(0, 3.2, 1.2), Color = color }, true)
	for _, side in { -1, 1 } do
		part(model, { Name = "BenchLeg", Size = Vector3.new(0.6, 1.2, 2), CFrame = cf * CFrame.new(side * 2.6, 0.6, 0), Color = Color3.fromRGB(90, 90, 100) })
	end
end

-- A blocky studded mountain: stacked layers, grass at the bottom, rock in the middle, snow on top.
-- Each step is taller than a jump, so nobody climbs out of the lobby.
local MOUNTAIN_COLORS = {
	Color3.fromRGB(60, 130, 60),
	Color3.fromRGB(115, 115, 120),
	Color3.fromRGB(140, 140, 145),
	Color3.fromRGB(245, 245, 250),
}
local function mountain(position, width, height, turn)
	local layerHeight = height / #MOUNTAIN_COLORS
	local bottom = -2
	for i, color in MOUNTAIN_COLORS do
		local size = width * (1 - (i - 1) * 0.24)
		studded(model, {
			Name = "Mountain",
			Size = Vector3.new(size, layerHeight + (i == 1 and 2 or 0), size),
			CFrame = CFrame.new(position.X, bottom + (layerHeight + (i == 1 and 2 or 0)) / 2, position.Z) * CFrame.Angles(0, turn + i * 0.12, 0),
			Color = color,
		})
		bottom += layerHeight + (i == 1 and 2 or 0)
	end
end

-- A lamp post with a warm light
local function lamp(position)
	part(model, { Name = "LampPost", Size = Vector3.new(0.8, 10, 0.8), Position = position + Vector3.new(0, 5, 0), Color = DARK })
	studded(model, { Name = "LampBase", Size = Vector3.new(2, 1, 2), Position = position + Vector3.new(0, 0.5, 0), Color = DARK }, true)
	local bulb = part(model, { Name = "LampLight", Size = Vector3.new(1.8, 1.8, 1.8), Position = position + Vector3.new(0, 10.6, 0), Color = Color3.fromRGB(255, 230, 150), Material = Enum.Material.Neon })
	local light = Instance.new("PointLight")
	light.Range = 18
	light.Brightness = 1.2
	light.Color = Color3.fromRGB(255, 220, 160)
	light.Parent = bulb
end

-- A little flower bed: a studded planter with blocky flowers
local function flowerBed(position, rng)
	studded(model, { Name = "Planter", Size = Vector3.new(8, 1.2, 4), Position = position + Vector3.new(0, 0.6, 0), Color = Color3.fromRGB(125, 85, 50) }, true)
	part(model, { Name = "Soil", Size = Vector3.new(7, 0.2, 3), Position = position + Vector3.new(0, 1.25, 0), Color = Color3.fromRGB(90, 60, 40) })
	local colors = { Color3.fromRGB(255, 90, 90), Color3.fromRGB(255, 205, 50), Color3.fromRGB(170, 110, 255), Color3.fromRGB(255, 140, 200), WHITE }
	for x = -3, 3, 1.5 do
		for z = -0.75, 0.75, 1.5 do
			local stem = rng:NextNumber(0.8, 1.6)
			part(model, { Name = "Stem", Size = Vector3.new(0.3, stem, 0.3), Position = position + Vector3.new(x, 1.3 + stem / 2, z), Color = Color3.fromRGB(60, 160, 60) })
			part(model, { Name = "Flower", Size = Vector3.new(0.9, 0.9, 0.9), Position = position + Vector3.new(x, 1.3 + stem + 0.3, z), Color = colors[rng:NextInteger(1, #colors)] })
		end
	end
end

-- A giant toy block with a letter on every side
local function letterBlock(cf, letter, color)
	local block = studded(model, { Name = "LetterBlock", Size = Vector3.new(7, 7, 7), CFrame = cf, Color = color }, true)
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back, Enum.NormalId.Left, Enum.NormalId.Right } do
		local gui = surface(block, face, 30)
		local l = label(gui, { Size = UDim2.fromScale(0.8, 0.8), Position = UDim2.fromScale(0.1, 0.1), Text = letter })
		l.TextColor3 = WHITE
	end
	return block
end

function Lobby.SpawnCFrame()
	return SPAWN
end

-- Gets a character out of a bench/chair (a seated character can't be teleported: the seat holds on to it)
function Lobby.Unseat(character)
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.SeatPart then
		local weld = humanoid.SeatPart:FindFirstChild("SeatWeld")
		if weld then
			weld:Destroy()
		end
		humanoid.Sit = false
	end
end

function Lobby.SendToLobby(player)
	local character = player.Character
	if character then
		Lobby.Unseat(character)
		local offset = Vector3.new(math.random(-8, 8), 0, math.random(-4, 4))
		character:PivotTo(SPAWN + offset)
	end
end

-- The Winner's Showcase: the last multiplayer winner as a statue on the podium
function Lobby.SetWinner(info)
	local winner = info.Winners[1]
	if not winner or not winnerSign then
		return
	end
	local names = {}
	for _, w in info.Winners do
		table.insert(names, w.Name)
	end
	winnerSign.Text = table.concat(names, " & ") .. "\nwon " .. info.Mode .. " in " .. winner.Guesses .. " guesses!"
	if winnerStatue then
		winnerStatue:Destroy()
		winnerStatue = nil
	end
	local ok, statue = pcall(function()
		return Players:CreateHumanoidModelFromUserId(winner.UserId)
	end)
	if ok and statue then
		for _, p in statue:GetDescendants() do
			if p:IsA("BasePart") then
				p.Anchored = true
				p.CanCollide = false
			end
		end
		local humanoid = statue:FindFirstChildOfClass("Humanoid")
		if humanoid then
			humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		end
		statue.Name = "WinnerStatue"
		statue.Parent = model
		local _, size = statue:GetBoundingBox()
		statue:PivotTo(winnerSpot * CFrame.new(0, size.Y / 2, 0))
		winnerStatue = statue
	end
end

function Lobby.Build(hooks)
	model = Instance.new("Model")
	model.Name = "Lobby"
	local rng = Random.new(2024)

	-- Remove the grey Baseplate that comes with Studio's Baseplate template. Its top is at the same height
	-- as the green floor, so the two flickered between grey and green (and it sat under the arenas too).
	for _, child in workspace:GetChildren() do
		if child:IsA("BasePart") and child.Name == "Baseplate" then
			child:Destroy()
		elseif child:IsA("SpawnLocation") then -- (the template's spawn; the lobby makes its own)
			child:Destroy()
		end
	end

	-- classic studded baseplate
	studded(model, { Name = "Baseplate", Size = Vector3.new(MAP_SIZE, 4, MAP_SIZE), CFrame = CFrame.new(0, -2, 0), Color = FLOOR_GREEN })
	-- a white studded path ring and paths
	studded(model, { Name = "Path", Size = Vector3.new(12, 0.3, 120), CFrame = CFrame.new(0, 0.15, 40), Color = Color3.fromRGB(220, 220, 225) })
	studded(model, { Name = "Path", Size = Vector3.new(150, 0.3, 12), CFrame = CFrame.new(0, 0.15, -4), Color = Color3.fromRGB(220, 220, 225) })

	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "Spawn"
	spawn.Anchored = true
	spawn.Size = Vector3.new(12, 1, 12)
	spawn.CFrame = CFrame.new(0, 0.5, 52)
	spawn.Color = Color3.fromRGB(160, 165, 175)
	spawn.Duration = 0
	spawn.Neutral = true
	spawn.Parent = model
	applyStuds(spawn)
	local decal = spawn:FindFirstChildOfClass("Decal")
	if decal then
		decal:Destroy()
	end

	-- giant title sign
	local titleSpot = CFrame.new(0, 0, -80) * CFrame.Angles(0, math.pi, 0)
	local title = board(titleSpot, 70, 18, GOLD)
	local titleGui = surface(title, Enum.NormalId.Front, 12)
	label(titleGui, { Size = UDim2.new(1, 0, 0.62, 0), Position = UDim2.fromScale(0, 0.06), Text = "MIDDLE WORD", TextColor3 = GOLD })
	label(titleGui, { Size = UDim2.new(1, 0, 0.22, 0), Position = UDim2.fromScale(0, 0.7), Text = "Find the secret word between two words!" })
	-- big blocky letters on top
	for i, color in { Color3.fromRGB(255, 90, 90), Color3.fromRGB(255, 170, 40), GOLD, Color3.fromRGB(80, 200, 120), Color3.fromRGB(70, 160, 255), Color3.fromRGB(170, 110, 255) } do
		studded(model, { Name = "TopBlock", Size = Vector3.new(8, 8, 8), CFrame = titleSpot * CFrame.new((i - 3.5) * 11, 27, 0) * CFrame.Angles(0, (i % 2) * 0.3, 0), Color = color }, true)
	end

	-- Matchmaking Circle
	local circle = studded(model, { Name = "MatchCircle", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1, 60, 60), CFrame = CFrame.new(0, 0.5, -10) * CFrame.Angles(0, 0, math.pi / 2), Color = WHITE })
	circle.Material = Enum.Material.SmoothPlastic
	part(model, { Name = "MatchRing", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1.05, 62, 62), CFrame = CFrame.new(0, 0.45, -10) * CFrame.Angles(0, 0, math.pi / 2), Color = GOLD, Material = Enum.Material.Neon })
	local center = studded(model, { Name = "MatchSign", Size = Vector3.new(14, 14, 14), CFrame = CFrame.new(0, 8, -10) * CFrame.Angles(0, math.rad(45), 0), Color = Color3.fromRGB(255, 120, 170) }, true)
	billboard(center, "PLAY!", GOLD, Vector3.new(0, 11, 0))
	local pads = {
		{ "Duel", "1v1 DUEL", Color3.fromRGB(255, 90, 90), -60 },
		{ "Teams", "2v2 TEAMS", Color3.fromRGB(70, 160, 255), -20 },
		{ "FFA", "FREE FOR ALL", Color3.fromRGB(80, 200, 120), 20 },
		{ "Daily", "DAILY PUZZLE", GOLD, 60 },
		{ "Practice", "PRACTICE", Color3.fromRGB(170, 110, 255), 180 },
	}
	for _, pad in pads do
		local angle = math.rad(pad[4] + 90)
		local position = Vector3.new(math.cos(angle) * 21, 1.5, -10 + math.sin(angle) * 21)
		local base = studded(model, { Name = "Pad_" .. pad[1], Size = Vector3.new(10, 1.2, 10), CFrame = CFrame.lookAt(position, Vector3.new(0, 1.5, -10)), Color = pad[3] })
		part(model, { Name = "PadGlow", Size = Vector3.new(10.6, 0.8, 10.6), CFrame = base.CFrame * CFrame.new(0, -0.3, 0), Color = pad[3], Material = Enum.Material.Neon })
		billboard(base, pad[2], pad[3], Vector3.new(0, 5, 0))
		local mode = pad[1]
		prompt(base, "Choose difficulty", pad[2], function(player)
			hooks.OpenPlay(player, mode)
		end)
	end

	-- Leaderboards (left side)
	local lbSpot = CFrame.new(-70, 0, -10) * CFrame.Angles(0, -math.pi / 2, 0)
	local boardInfo = {
		Wins = { "MOST WINS", Color3.fromRGB(70, 160, 255), "No wins yet: be the first!" },
		Daily = { "TODAY'S EASY DAILY", GOLD, "Nobody has solved today's Easy Daily yet!" },
		DailyHard = { "TODAY'S HARD DAILY", Color3.fromRGB(255, 90, 90), "Nobody has solved today's Hard Daily yet!" },
	}
	for i, kind in { "Wins", "Daily", "DailyHard" } do
		local info = boardInfo[kind]
		local panel = board(lbSpot * CFrame.new((i - 2) * 30, 0, 0), 26, 22, info[2])
		local gui = surface(panel, Enum.NormalId.Front, 20)
		label(gui, { Size = UDim2.new(1, 0, 0.12, 0), Position = UDim2.fromScale(0, 0.02), Text = info[1], TextColor3 = GOLD })
		local rows = {}
		for r = 1, 10 do
			rows[r] = label(gui, { Size = UDim2.new(0.92, 0, 0.075, 0), Position = UDim2.new(0.04, 0, 0.16 + (r - 1) * 0.082, 0), Text = "", TextXAlignment = Enum.TextXAlignment.Left })
		end
		local empty = label(gui, { Size = UDim2.new(0.9, 0, 0.1, 0), Position = UDim2.fromScale(0.05, 0.45), Text = info[3], TextColor3 = Color3.fromRGB(200, 200, 220) })
		Leaderboards.AddBoard(kind, rows, empty)
	end

	-- Word of the Day (right side)
	local wotd = board(CFrame.new(70, 0, -10) * CFrame.Angles(0, math.pi / 2, 0), 30, 18, Color3.fromRGB(170, 110, 255))
	local wotdGui = surface(wotd, Enum.NormalId.Front, 20)
	label(wotdGui, { Size = UDim2.new(1, 0, 0.15, 0), Position = UDim2.fromScale(0, 0.04), Text = "WORD OF THE DAY", TextColor3 = GOLD })
	wordLabel = label(wotdGui, { Size = UDim2.new(1, 0, 0.3, 0), Position = UDim2.fromScale(0, 0.24), Text = "" })
	meaningLabel = label(wotdGui, { Size = UDim2.new(0.9, 0, 0.36, 0), Position = UDim2.fromScale(0.05, 0.58), Text = "", TextWrapped = true, TextColor3 = Color3.fromRGB(220, 215, 255) })
	local function updateWord()
		local word, meaning = WordOfDay.Today()
		wordLabel.Text = string.upper(word)
		meaningLabel.Text = meaning
	end
	updateWord()
	task.spawn(function()
		while true do
			task.wait(300)
			updateWord()
		end
	end)

	-- Daily Reward station
	local kiosk = CFrame.new(46, 0, 34)
	studded(model, { Name = "RewardBase", Size = Vector3.new(12, 1, 12), CFrame = kiosk * CFrame.new(0, 0.5, 0), Color = Color3.fromRGB(255, 120, 170) })
	local gift = studded(model, { Name = "GiftBox", Size = Vector3.new(5, 5, 5), CFrame = kiosk * CFrame.new(0, 3.5, 0), Color = Color3.fromRGB(255, 90, 90) }, true)
	part(model, { Name = "Ribbon", Size = Vector3.new(5.2, 5.2, 1), CFrame = gift.CFrame, Color = GOLD })
	part(model, { Name = "Ribbon", Size = Vector3.new(1, 5.2, 5.2), CFrame = gift.CFrame, Color = GOLD })
	billboard(gift, "DAILY REWARD", GOLD, Vector3.new(0, 5, 0))
	prompt(gift, "Claim", "Daily Reward", function(player)
		hooks.ClaimLogin(player)
	end)

	-- Winner's Showcase
	local podium = CFrame.new(-46, 0, 34)
	studded(model, { Name = "Podium", Size = Vector3.new(10, 3, 10), CFrame = podium * CFrame.new(0, 1.5, 0), Color = GOLD }, true)
	studded(model, { Name = "Podium", Size = Vector3.new(7, 2, 7), CFrame = podium * CFrame.new(0, 4, 0), Color = WHITE }, true)
	winnerSpot = podium * CFrame.new(0, 5, 0) * CFrame.Angles(0, math.pi, 0)
	local showcase = part(model, { Name = "ShowcaseSign", Size = Vector3.new(12, 4, 0.5), CFrame = podium * CFrame.new(0, 2.5, -5.4), Color = DARK })
	local showcaseGui = surface(showcase, Enum.NormalId.Front, 30)
	label(showcaseGui, { Size = UDim2.new(1, 0, 0.35, 0), Position = UDim2.fromScale(0, 0.03), Text = "WINNER'S SHOWCASE", TextColor3 = GOLD })
	winnerSign = label(showcaseGui, { Size = UDim2.new(1, 0, 0.55, 0), Position = UDim2.fromScale(0, 0.4), Text = "Win a match to stand here!" })

	-- Places that must stay clear of trees (x, z, radius): signs, stations, paths, the play circle...
	local keepClear = {
		{ 0, -10, 70 }, -- the play circle, benches and decorations around it
		{ 0, -80, 45 }, -- title sign
		{ -70, -10, 40 }, { 70, -10, 30 }, -- leaderboards, Word of the Day
		{ 46, 34, 14 }, { -46, 34, 14 }, -- daily reward, winner's showcase
		{ -60, 100, 32 }, -- hop blocks
	}
	local function isClear(x, z, radius)
		if math.abs(x) < 12 and z > -25 and z < 115 then
			return false -- the main path
		end
		if math.abs(z + 4) < 12 and math.abs(x) < 82 then
			return false -- the cross path
		end
		for _, spot in keepClear do
			local dx, dz = x - spot[1], z - spot[2]
			if dx * dx + dz * dz < (spot[3] + radius) ^ 2 then
				return false
			end
		end
		return true
	end

	-- benches around the circle (on the diagonals, so they're not in the way of the paths)
	local benchColors = { Color3.fromRGB(255, 90, 90), Color3.fromRGB(70, 160, 255), GOLD, Color3.fromRGB(80, 200, 120) }
	for i, deg in { 30, 60, 120, 150, 210, 240, 300, 330 } do
		local angle = math.rad(deg)
		local position = Vector3.new(math.cos(angle) * 42, 0, -10 + math.sin(angle) * 42)
		bench(CFrame.lookAt(position, Vector3.new(0, 0, -10)) * CFrame.Angles(0, math.pi, 0), benchColors[(i - 1) % #benchColors + 1])
	end

	-- a ring of studded posts around the play circle, with gaps where the paths come in
	for deg = 0, 359, 12 do
		local nearPath = deg % 90 <= 12 or deg % 90 >= 78
		if not nearPath then
			local angle = math.rad(deg)
			studded(model, { Name = "RingPost", Size = Vector3.new(1.6, 2.4, 1.6), Position = Vector3.new(math.cos(angle) * 34, 1.2, -10 + math.sin(angle) * 34), Color = deg % 24 == 0 and GOLD or WHITE }, true)
		end
	end

	-- flower beds between the benches
	for _, deg in { 45, 135, 225, 315 } do
		local angle = math.rad(deg)
		local position = Vector3.new(math.cos(angle) * 50, 0, -10 + math.sin(angle) * 50)
		flowerBed(position, rng)
	end
	for _, z in { 20, 35, 70, 85 } do -- and along the main path
		flowerBed(Vector3.new(-12, 0, z), rng)
		flowerBed(Vector3.new(12, 0, z), rng)
	end

	-- lamp posts along the paths
	for _, z in { 12, 28, 44, 62, 78, 94 } do
		lamp(Vector3.new(-7.5, 0, z))
		lamp(Vector3.new(7.5, 0, z))
	end
	for _, x in { -56, -40, 40, 56 } do
		lamp(Vector3.new(x, 0, -11.5))
		lamp(Vector3.new(x, 0, 3.5))
	end

	-- giant toy letter blocks spelling WORD, on the corners by the title sign
	local blockColors = { Color3.fromRGB(255, 90, 90), Color3.fromRGB(70, 160, 255), GOLD, Color3.fromRGB(80, 200, 120) }
	for i, letter in { "W", "O", "R", "D" } do
		local side = i <= 2 and -1 or 1
		local x = side * (48 + ((i - 1) % 2) * 8)
		letterBlock(CFrame.new(x, 3.5, -56) * CFrame.Angles(0, math.rad(i * 9 - 20), 0), letter, blockColors[i])
	end
	letterBlock(CFrame.new(-52, 10.5, -56) * CFrame.Angles(0, 0.3, 0), "?", Color3.fromRGB(170, 110, 255))
	letterBlock(CFrame.new(52, 10.5, -56) * CFrame.Angles(0, -0.3, 0), "!", Color3.fromRGB(255, 170, 40))

	-- stacked studded platforms to hop up (a little staircase tower)
	local colors = { Color3.fromRGB(255, 90, 90), Color3.fromRGB(70, 160, 255), GOLD, Color3.fromRGB(80, 200, 120), Color3.fromRGB(170, 110, 255) }
	for i = 1, 10 do
		local angle = i * 0.9
		studded(model, { Name = "HopBlock", Size = Vector3.new(6, 2, 6), Position = Vector3.new(-60 + math.cos(angle) * 12, 1 + i * 2.6, 100 + math.sin(angle) * 12), Color = colors[i % #colors + 1] }, true)
	end
	studded(model, { Name = "HopTop", Size = Vector3.new(4, 30, 4), Position = Vector3.new(-60, 15, 100), Color = WHITE }, true)

	-- mountains all around the edge (half on the floor, half past it), with ground underneath them
	local half = MAP_SIZE / 2
	studded(model, { Name = "OuterGround", Size = Vector3.new(MAP_SIZE + 200, 2, MAP_SIZE + 200), CFrame = CFrame.new(0, -3, 0), Color = Color3.fromRGB(60, 130, 60) })
	for side = 1, 4 do
		local along = -half
		while along <= half do
			local width = rng:NextNumber(48, 66)
			local height = rng:NextNumber(42, 80)
			local out = half + rng:NextNumber(4, 14)
			local position
			if side == 1 then
				position = Vector3.new(along, 0, -out)
			elseif side == 2 then
				position = Vector3.new(along, 0, out)
			elseif side == 3 then
				position = Vector3.new(-out, 0, along)
			else
				position = Vector3.new(out, 0, along)
			end
			mountain(position, width, height, rng:NextNumber(-0.3, 0.3))
			along += width * 0.6
		end
	end
	-- an invisible wall just past the edge, in case someone gets over a mountain step
	for _, wall in {
		{ Vector3.new(MAP_SIZE + 60, 300, 2), Vector3.new(0, 150, -half - 30) },
		{ Vector3.new(MAP_SIZE + 60, 300, 2), Vector3.new(0, 150, half + 30) },
		{ Vector3.new(2, 300, MAP_SIZE + 60), Vector3.new(-half - 30, 150, 0) },
		{ Vector3.new(2, 300, MAP_SIZE + 60), Vector3.new(half + 30, 150, 0) },
	} do
		part(model, { Name = "Boundary", Size = wall[1], Position = wall[2], Transparency = 1, CanCollide = true })
	end

	-- blocky trees: a forest along the foot of the mountains, plus some around the lobby, never on top of anything
	local placed = {}
	local function tryTree(x, z)
		if not isClear(x, z, 6) then
			return
		end
		for _, other in placed do
			if (other.X - x) ^ 2 + (other.Z - z) ^ 2 < 12 ^ 2 then
				return
			end
		end
		table.insert(placed, Vector3.new(x, 0, z))
		tree(Vector3.new(x, 0, z), rng)
	end
	local inner = half - 50
	for _ = 1, 220 do
		local t = rng:NextNumber(-inner, inner)
		local depth = rng:NextNumber(-12, 6)
		local sideTree = rng:NextInteger(1, 4)
		if sideTree == 1 then
			tryTree(t, -inner + depth)
		elseif sideTree == 2 then
			tryTree(t, inner - depth)
		elseif sideTree == 3 then
			tryTree(-inner + depth, t)
		else
			tryTree(inner - depth, t)
		end
	end
	for _ = 1, 60 do
		tryTree(rng:NextNumber(-inner, inner), rng:NextNumber(-inner, inner))
	end

	model.Parent = workspace
	Leaderboards.Start()
end

return Lobby
