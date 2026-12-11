-- The lobby: a classic studded baseplate world where players hang out between matches.
--   * The Matchmaking Circle in the middle: step up to a pad to queue for 1v1, 2v2 or Free For All,
--     or start Practice / the Daily Puzzle.
--   * Leaderboards (Most Wins, Today's Daily), the Word of the Day board, the Daily Reward station,
--     the Winner's Showcase (the last match winner, as a statue), benches to sit on, and decorations.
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
		local action = (mode == "Daily" or mode == "Practice") and "Play" or "Join queue"
		prompt(base, action, pad[2], function(player)
			if mode == "Daily" then
				hooks.Daily(player)
			elseif mode == "Practice" then
				hooks.Practice(player)
			else
				hooks.Queue(player, mode)
			end
		end)
	end

	-- Leaderboards (left side)
	local lbSpot = CFrame.new(-70, 0, -10) * CFrame.Angles(0, -math.pi / 2, 0)
	for i, kind in { "Wins", "Daily" } do
		local panel = board(lbSpot * CFrame.new((i - 1.5) * 30, 0, 0), 26, 22, kind == "Wins" and Color3.fromRGB(70, 160, 255) or GOLD)
		local gui = surface(panel, Enum.NormalId.Front, 20)
		label(gui, { Size = UDim2.new(1, 0, 0.12, 0), Position = UDim2.fromScale(0, 0.02), Text = kind == "Wins" and "MOST WINS" or "TODAY'S DAILY", TextColor3 = GOLD })
		local rows = {}
		for r = 1, 10 do
			rows[r] = label(gui, { Size = UDim2.new(0.92, 0, 0.075, 0), Position = UDim2.new(0.04, 0, 0.16 + (r - 1) * 0.082, 0), Text = "", TextXAlignment = Enum.TextXAlignment.Left })
		end
		local empty = label(gui, { Size = UDim2.new(0.9, 0, 0.1, 0), Position = UDim2.fromScale(0.05, 0.45), Text = kind == "Wins" and "No wins yet: be the first!" or "Nobody has solved today's Daily yet!", TextColor3 = Color3.fromRGB(200, 200, 220) })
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

	-- benches around the circle
	for i = 0, 5 do
		local angle = math.rad(i * 60 + 30)
		local position = Vector3.new(math.cos(angle) * 42, 0, -10 + math.sin(angle) * 42)
		bench(CFrame.lookAt(position, Vector3.new(0, 0, -10)) * CFrame.Angles(0, math.pi, 0), ({ Color3.fromRGB(255, 90, 90), Color3.fromRGB(70, 160, 255), GOLD })[i % 3 + 1])
	end

	-- decorations: blocky trees and stacked studded platforms to hop around on
	for _ = 1, 40 do
		local edge = MAP_SIZE / 2 - 12
		local x, z = rng:NextNumber(-edge, edge), rng:NextNumber(-edge, edge)
		if math.abs(x) > 90 or math.abs(z + 10) > 90 then
			tree(Vector3.new(x, 0, z), rng)
		end
	end
	local colors = { Color3.fromRGB(255, 90, 90), Color3.fromRGB(70, 160, 255), GOLD, Color3.fromRGB(80, 200, 120), Color3.fromRGB(170, 110, 255) }
	for i = 1, 9 do
		local height = 2 + i * 2.6
		studded(model, { Name = "HopBlock", Size = Vector3.new(6, 2, 6), CFrame = CFrame.new(-60 + math.sin(i) * 12, height, 70 + i * 6), Color = colors[i % #colors + 1] }, true)
	end

	model.Parent = workspace
	Leaderboards.Start()
end

return Lobby
