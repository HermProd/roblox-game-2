-- The lobby: MOUNTAIN RIVER PARK. A little green valley ringed by mountains, with a river running
-- through it, wooden bridges, and places to hang out between matches.
--
--   South:  the spawn and the central plaza (fountain, Daily Puzzle and Practice stalls, leaderboards,
--           Word of the Day, the daily reward gift and the Winner's Showcase, benches).
--   Middle: the river, crossed by the big arched bridge (and a smaller one in the west).
--   North:  the MATCH GROVE: picnic tables where you queue for 1v1, 2v2 and Free For All (an Easy and a
--           Hard table for each), with lanterns that show each queue's status.
--   West:   the campsite (tent, campfire), the second bridge, a round hut and the waterfall.
--   East:   the dock and a lookout tower.
--
-- Everything is smooth anchored parts (no terrain): flat grass, a part-built river, low-poly mountains.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")

local WordOfDay = require(ReplicatedStorage.Shared.WordOfDay)
local Leaderboards = require(script.Parent.Leaderboards)

local Lobby = {}

local SPAWN = CFrame.new(0, 4, 112)
local PLAZA = Vector3.new(0, 0, 62)
local GROVE = Vector3.new(0, 0, -84)

local DARK = Color3.fromRGB(35, 30, 55)
local GOLD = Color3.fromRGB(255, 205, 50)
local WHITE = Color3.fromRGB(245, 245, 250)
local WOOD = Color3.fromRGB(165, 105, 60)
local WOOD_DARK = Color3.fromRGB(125, 78, 45)
local WOOD_LIGHT = Color3.fromRGB(190, 130, 80)
local LEAF = Color3.fromRGB(95, 190, 60)
local LEAF_LIGHT = Color3.fromRGB(125, 210, 70)
local PINE = Color3.fromRGB(45, 145, 75)
local PINE_DARK = Color3.fromRGB(35, 120, 65)
local ROCK = { Color3.fromRGB(135, 138, 150), Color3.fromRGB(155, 158, 168), Color3.fromRGB(115, 118, 130) }
local GREEN = Color3.fromRGB(80, 210, 100)
local ORANGE = Color3.fromRGB(255, 160, 40)
local RED = Color3.fromRGB(255, 80, 80)
local BLUE = Color3.fromRGB(70, 150, 255)

local model = nil
local winnerSign, winnerStatue, winnerSpot = nil, nil, nil
local wordLabel, meaningLabel = nil, nil
local rng = Random.new(2024)

-- ===== The river: where it runs and how wide it is =====
local function riverZ(x)
	return -15 + 28 * math.sin(x / 55) + 8 * math.sin(x / 23)
end
local function riverSlope(x)
	return 28 / 55 * math.cos(x / 55) + 8 / 23 * math.cos(x / 23)
end
local function riverWidth(x)
	return 16 + 6 * math.sin(x / 37)
end

-- ===== Building blocks =====
local function part(props)
	local p = Instance.new(props.ClassName or "Part")
	props.ClassName = nil
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	for key, value in props do
		if key ~= "Parent" then
			p[key] = value
		end
	end
	p.Parent = props.Parent or model
	return p
end

-- a part stretched between two points (rails, ropes, beams)
local function beam(a, b, thickness, color, material)
	local length = (b - a).Magnitude
	return part({ Name = "Beam", Size = Vector3.new(thickness, thickness, length), CFrame = CFrame.lookAt((a + b) / 2, b), Color = color, Material = material or Enum.Material.Wood })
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
	gui.MaxDistance = 140
	gui.Parent = parent
	label(gui, { Size = UDim2.fromScale(1, 1), Text = text, TextColor3 = color or Color3.new(1, 1, 1) })
	return gui
end

local function prompt(parent, action, object, callback, distance)
	local p = Instance.new("ProximityPrompt")
	p.ActionText = action
	p.ObjectText = object
	p.HoldDuration = 0
	p.MaxActivationDistance = distance or 12
	p.RequiresLineOfSight = false
	p.KeyboardKeyCode = Enum.KeyCode.E -- PC: E, Xbox: X, phones: tap the prompt
	p.GamepadKeyCode = Enum.KeyCode.ButtonX
	p.Parent = parent
	p.Triggered:Connect(callback)
	return p
end

local function light(parent, color, range, brightness)
	local l = Instance.new("PointLight")
	l.Color = color
	l.Range = range or 16
	l.Brightness = brightness or 1.2
	l.Parent = parent
	return l
end

-- A wooden sign board on two posts. The front faces `target`.
local function board(position, target, width, height, color)
	local cf = CFrame.lookAt(position, Vector3.new(target.X, position.Y, target.Z))
	for _, side in { -1, 1 } do
		part({ Name = "BoardPost", Size = Vector3.new(1.6, height + 4, 1.6), CFrame = cf * CFrame.new(side * (width / 2 + 0.8), (height + 4) / 2, 0), Color = WOOD_DARK, Material = Enum.Material.Wood })
	end
	local panel = part({ Name = "Board", Size = Vector3.new(width, height, 1), CFrame = cf * CFrame.new(0, height / 2 + 4, 0), Color = DARK })
	part({ Name = "BoardTrim", Size = Vector3.new(width + 1, height + 1, 0.6), CFrame = panel.CFrame * CFrame.new(0, 0, 0.6), Color = color })
	part({ Name = "BoardRoof", Size = Vector3.new(width + 3, 0.8, 2.4), CFrame = cf * CFrame.new(0, height + 4.9, 0.2), Color = WOOD, Material = Enum.Material.Wood })
	return panel
end

-- A lantern on a post
local function lantern(position, height)
	height = height or 9
	part({ Name = "LanternPost", Size = Vector3.new(0.8, height, 0.8), Position = position + Vector3.new(0, height / 2, 0), Color = WOOD_DARK, Material = Enum.Material.Wood })
	part({ Name = "LanternCap", Size = Vector3.new(2.2, 0.5, 2.2), Position = position + Vector3.new(0, height + 1.7, 0), Color = DARK })
	local glow = part({ Name = "Lantern", Size = Vector3.new(1.6, 1.8, 1.6), Position = position + Vector3.new(0, height + 0.6, 0), Color = Color3.fromRGB(255, 220, 140), Material = Enum.Material.Neon })
	light(glow, Color3.fromRGB(255, 210, 150), 18, 1.4)
	return glow
end

-- Trees: a low-poly pine (stacked turned blocks) or a round leafy tree
local function pine(position, scale)
	scale = scale or 1
	part({ Name = "Trunk", Size = Vector3.new(1.4, 4, 1.4) * scale, Position = position + Vector3.new(0, 2 * scale, 0), Color = WOOD_DARK, Material = Enum.Material.Wood })
	local y = 3.5 * scale
	for i, size in { 9, 7, 5, 3 } do
		local h = (i == 4 and 3 or 3.4) * scale
		part({
			Name = "PineLeaves",
			Size = Vector3.new(size, h, size) * Vector3.new(scale, 1, scale),
			CFrame = CFrame.new(position + Vector3.new(0, y + h / 2, 0)) * CFrame.Angles(0, math.rad(45 * (i % 2) + rng:NextNumber(-8, 8)), 0),
			Color = i % 2 == 0 and PINE or PINE_DARK,
		})
		y += h * 0.78
	end
end

local function roundTree(position, scale)
	scale = scale or 1
	part({ Name = "Trunk", Size = Vector3.new(1.6, 6, 1.6) * scale, Position = position + Vector3.new(0, 3 * scale, 0), Color = WOOD_DARK, Material = Enum.Material.Wood })
	part({ Name = "Leaves", Shape = Enum.PartType.Ball, Size = Vector3.one * 9 * scale, Position = position + Vector3.new(0, 8 * scale, 0), Color = LEAF })
	part({ Name = "Leaves", Shape = Enum.PartType.Ball, Size = Vector3.one * 6 * scale, Position = position + Vector3.new(2.2, 10 * scale, 1) * Vector3.new(scale, 1, scale) + Vector3.new(position.X * (1 - scale), 0, position.Z * (1 - scale)), Color = LEAF_LIGHT })
end

local function bush(position, size)
	part({ Name = "Bush", Shape = Enum.PartType.Ball, Size = Vector3.one * size, Position = position + Vector3.new(0, size * 0.3, 0), Color = rng:NextNumber() < 0.5 and LEAF or PINE })
end

-- Grey blocky rocks, a few tumbled together
local function rocks(center, count, scale)
	for _ = 1, count do
		local s = rng:NextNumber(2, 5) * (scale or 1)
		part({
			Name = "Rock",
			Size = Vector3.new(s * rng:NextNumber(1, 1.6), s * rng:NextNumber(0.7, 1.1), s * rng:NextNumber(1, 1.5)),
			CFrame = CFrame.new(center + Vector3.new(rng:NextNumber(-3, 3), s * 0.25, rng:NextNumber(-3, 3)) * (scale or 1)) * CFrame.Angles(rng:NextNumber(-0.4, 0.4), rng:NextNumber(0, math.pi), rng:NextNumber(-0.4, 0.4)),
			Color = ROCK[rng:NextInteger(1, #ROCK)],
		})
	end
end

local FLOWER_COLORS = { Color3.fromRGB(255, 160, 40), Color3.fromRGB(255, 210, 60), Color3.fromRGB(255, 120, 170), WHITE, Color3.fromRGB(170, 120, 255) }
local function flowers(center)
	local color = FLOWER_COLORS[rng:NextInteger(1, #FLOWER_COLORS)]
	for _ = 1, 3 do
		local p = center + Vector3.new(rng:NextNumber(-1.5, 1.5), 0, rng:NextNumber(-1.5, 1.5))
		local h = rng:NextNumber(0.8, 1.6)
		part({ Name = "Stem", Size = Vector3.new(0.25, h, 0.25), Position = p + Vector3.new(0, h / 2, 0), Color = Color3.fromRGB(70, 160, 60), CanCollide = false })
		part({ Name = "Flower", Size = Vector3.new(0.9, 0.5, 0.9), CFrame = CFrame.new(p + Vector3.new(0, h + 0.2, 0)) * CFrame.Angles(0, rng:NextNumber(0, 3), 0), Color = color, CanCollide = false })
	end
end

-- A park bench you can sit on (faces the way `cf` looks)
local function bench(cf, color)
	local seat = part({ ClassName = "Seat", Name = "BenchSeat", Size = Vector3.new(6, 0.8, 2.2), CFrame = cf * CFrame.new(0, 1.6, 0), Color = color or WOOD, Material = Enum.Material.Wood })
	seat.TopSurface = Enum.SurfaceType.Smooth
	part({ Name = "BenchBack", Size = Vector3.new(6, 2.2, 0.5), CFrame = cf * CFrame.new(0, 3, 1.1), Color = color or WOOD, Material = Enum.Material.Wood })
	for _, side in { -1, 1 } do
		part({ Name = "BenchLeg", Size = Vector3.new(0.6, 1.4, 2), CFrame = cf * CFrame.new(side * 2.5, 0.7, 0), Color = WOOD_DARK, Material = Enum.Material.Wood })
	end
	return seat
end

-- A chair (a Seat with a back) that faces `target`
local function chair(position, target, color)
	local cf = CFrame.lookAt(position, Vector3.new(target.X, position.Y, target.Z))
	local seat = part({ ClassName = "Seat", Name = "Chair", Size = Vector3.new(2.6, 0.6, 2.6), CFrame = cf * CFrame.new(0, 1.8, 0), Color = color, Material = Enum.Material.SmoothPlastic })
	part({ Name = "ChairBack", Size = Vector3.new(2.6, 2.6, 0.4), CFrame = cf * CFrame.new(0, 3.3, 1.2), Color = color })
	part({ Name = "ChairLegs", Size = Vector3.new(2, 1.5, 2), CFrame = cf * CFrame.new(0, 0.75, 0), Color = WOOD_DARK, Material = Enum.Material.Wood })
	return seat
end

-- Fence: posts at the points, two rails between neighbours
local function fence(points)
	for i, p in points do
		part({ Name = "FencePost", Size = Vector3.new(0.8, 3.4, 0.8), Position = p + Vector3.new(0, 1.7, 0), Color = WOOD_DARK, Material = Enum.Material.Wood })
		local nextPoint = points[i + 1]
		if nextPoint then
			beam(p + Vector3.new(0, 2.8, 0), nextPoint + Vector3.new(0, 2.8, 0), 0.4, WOOD)
			beam(p + Vector3.new(0, 1.5, 0), nextPoint + Vector3.new(0, 1.5, 0), 0.4, WOOD)
		end
	end
end

-- ===== The ground =====
-- Everything is smooth parts (no terrain): flat bright grass, a clear blue river with rocky banks,
-- dirt paths and low-poly mountains, like a cartoon park.
local GRASS = Color3.fromRGB(110, 205, 65)
local GRASS_DARK = Color3.fromRGB(85, 175, 60)
local DIRT = Color3.fromRGB(190, 135, 85)
local WATER = Color3.fromRGB(70, 175, 255)
local WATER_TOP = -1 -- the water surface (the grass is at y = 0, the river bed at y = -4)
local RIVER_START, RIVER_END = -170, 200
local pathSegments = {} -- { a, b, width } (trees stay off them)

local function dirt(a, b, width)
	local flatA, flatB = Vector3.new(a.X, 0.1, a.Z), Vector3.new(b.X, 0.1, b.Z)
	local length = (flatB - flatA).Magnitude
	if length > 0.1 then
		part({ Name = "Path", Size = Vector3.new(width, 0.2, length), CFrame = CFrame.lookAt((flatA + flatB) / 2, flatB), Color = DIRT, CanCollide = false })
	end
	-- round the corners
	for _, point in { flatA, flatB } do
		part({ Name = "PathCorner", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.2, width, width), CFrame = CFrame.new(point) * CFrame.Angles(0, 0, math.pi / 2), Color = DIRT, CanCollide = false })
	end
	table.insert(pathSegments, { a, b, width })
end
local function path(points, width)
	for i = 1, #points - 1 do
		dirt(points[i], points[i + 1], width or 8)
	end
end

local function distanceToSegment(p, a, b)
	local ab = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
	local ap = Vector3.new(p.X - a.X, 0, p.Z - a.Z)
	local lengthSq = ab.X * ab.X + ab.Z * ab.Z
	local t = lengthSq > 0 and math.clamp((ap.X * ab.X + ap.Z * ab.Z) / lengthSq, 0, 1) or 0
	local dx, dz = ap.X - ab.X * t, ap.Z - ab.Z * t
	return math.sqrt(dx * dx + dz * dz)
end

-- a chunky low-poly mountain: a grassy base, a big grey rock standing on its corner, and a snowy tip
local function mountain(position, size)
	local yaw = rng:NextNumber(0, math.pi * 2)
	part({ Name = "MountainBase", Size = Vector3.new(size * 1.1, size * 0.3, size * 1.1), CFrame = CFrame.new(position + Vector3.new(0, size * 0.05, 0)) * CFrame.Angles(0, yaw, 0), Color = GRASS_DARK })
	local rock = size * 0.7
	local tilt = CFrame.Angles(0, yaw, 0) * CFrame.Angles(math.rad(35.26), 0, math.rad(45))
	local center = position + Vector3.new(0, size * 0.3, 0)
	part({ Name = "MountainRock", Size = Vector3.one * rock, CFrame = CFrame.new(center) * tilt, Color = ROCK[rng:NextInteger(1, #ROCK)] })
	local peak = center.Y + rock * 0.866
	local snow = rock * 0.3
	part({ Name = "MountainSnow", Size = Vector3.one * snow, CFrame = CFrame.new(Vector3.new(center.X, peak - snow * 0.866 + 0.6, center.Z)) * tilt, Color = WHITE })
end

local function buildGround()
	workspace.Terrain:Clear() -- (no terrain at all; the old terrain lobby is wiped if the place still has it)

	-- the river bed under everything (only seen through the water)
	part({ Name = "RiverBed", Size = Vector3.new(560, 2, 560), Position = Vector3.new(0, -5, 0), Color = Color3.fromRGB(45, 120, 190) })
	-- flat grass: one big piece at each end, and strips along the river with a gap for the water
	local west = RIVER_START - (-280)
	part({ Name = "Grass", Size = Vector3.new(west, 4, 560), Position = Vector3.new(-280 + west / 2, -2, 0), Color = GRASS })
	local east = 280 - RIVER_END
	part({ Name = "Grass", Size = Vector3.new(east, 4, 560), Position = Vector3.new(RIVER_END + east / 2, -2, 0), Color = GRASS })
	local STRIP = 4
	for x0 = RIVER_START, RIVER_END - STRIP, STRIP do
		local x = x0 + STRIP / 2
		local z, half = riverZ(x), riverWidth(x) / 2
		local northEdge, southEdge = z - half - 1, z + half + 1
		part({ Name = "Grass", Size = Vector3.new(STRIP, 4, northEdge + 280), Position = Vector3.new(x, -2, (northEdge - 280) / 2), Color = GRASS })
		part({ Name = "Grass", Size = Vector3.new(STRIP, 4, 280 - southEdge), Position = Vector3.new(x, -2, (southEdge + 280) / 2), Color = GRASS })
		part({ Name = "Water", Size = Vector3.new(STRIP, 0.6, southEdge - northEdge + 3), Position = Vector3.new(x, WATER_TOP - 0.3, z), Color = WATER, Transparency = 0.15, Reflectance = 0.05, CanCollide = false })
	end
	-- grey rocky banks along both sides (they also hide the steps between the grass strips)
	for x0 = RIVER_START, RIVER_END - STRIP, STRIP do
		local x1 = x0 + STRIP
		local nearBridge = math.abs(x0 + 2) < 9 or math.abs(x0 + 2 + 100) < 8 or math.abs(x0 + 2 - 85) < 7
		if not nearBridge then
			for _, side in { -1, 1 } do
				local a = Vector3.new(x0, 0, riverZ(x0) + side * (riverWidth(x0) / 2 + 1))
				local b = Vector3.new(x1, 0, riverZ(x1) + side * (riverWidth(x1) / 2 + 1))
				local top = rng:NextNumber(0.2, 0.9)
				local mid = (a + b) / 2 + Vector3.new(0, top - 1.25, 0)
				part({ Name = "Bank", Size = Vector3.new(4, 2.5, (b - a).Magnitude + 1.2), CFrame = CFrame.lookAt(mid, mid + (b - a)), Color = ROCK[rng:NextInteger(1, #ROCK)] })
			end
		end
	end
	-- lily pads
	for _, x in { -140, -118, -62, -40, 28, 52, 118, 140 } do
		local z = riverZ(x) + rng:NextNumber(-3, 3)
		part({ Name = "LilyPad", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.2, 3, 3), CFrame = CFrame.new(x, WATER_TOP + 0.1, z) * CFrame.Angles(0, 0, math.pi / 2), Color = Color3.fromRGB(80, 185, 70), CanCollide = false })
	end

	-- low-poly mountains all the way around
	for side = 1, 4 do
		local along = -230
		while along <= 230 do
			local size = rng:NextNumber(55, 85)
			local out = 205 + rng:NextNumber(0, 25)
			local x, z
			if side == 1 then
				x, z = along, -out
			elseif side == 2 then
				x, z = along, out
			elseif side == 3 then
				x, z = -out, along
			else
				x, z = out, along
			end
			mountain(Vector3.new(x, 0, z), size)
			along += rng:NextNumber(40, 55)
		end
	end
end

-- ===== Bridges =====
-- An arched wooden bridge across the river at x. Walkable planks, railings, supports and lanterns.
local function bridge(x, width, rise)
	local z = riverZ(x)
	local slope = riverSlope(x)
	local length = riverWidth(x) + 14
	local dirLength = math.sqrt(slope * slope + 1)
	local dir = Vector3.new(-slope / dirLength, 0, 1 / dirLength) -- straight across the river (pointing south)
	local base = CFrame.lookAt(Vector3.new(x, 0, z), Vector3.new(x, 0, z) + dir)
	local count = math.floor(length / 2)
	local function arch(t)
		return rise * math.sin(math.pi * t)
	end
	for i = 0, count do
		local t = i / count
		local along = -length / 2 + t * length
		local tilt = math.atan(rise * math.pi / length * math.cos(math.pi * t))
		part({
			Name = "Plank",
			Size = Vector3.new(width, 0.6, 2.3),
			CFrame = base * CFrame.new(0, arch(t) + 0.3, along) * CFrame.Angles(tilt, 0, 0),
			Color = i % 2 == 0 and WOOD or WOOD_LIGHT,
			Material = Enum.Material.Wood,
		})
	end
	-- railings
	local postEvery = 3
	for _, sideX in { -width / 2 + 0.4, width / 2 - 0.4 } do
		local last = nil
		for i = 0, count, postEvery do
			local t = i / count
			local along = -length / 2 + t * length
			local foot = (base * CFrame.new(sideX, arch(t) + 0.6, along)).Position
			part({ Name = "RailPost", Size = Vector3.new(0.7, 3.4, 0.7), Position = foot + Vector3.new(0, 1.7, 0), Color = WOOD_DARK, Material = Enum.Material.Wood })
			if last then
				beam(last + Vector3.new(0, 3.2, 0), foot + Vector3.new(0, 3.2, 0), 0.5, WOOD)
				beam(last + Vector3.new(0, 1.8, 0), foot + Vector3.new(0, 1.8, 0), 0.35, WOOD)
			end
			last = foot
		end
		-- lanterns on both ends
		for _, endAlong in { -length / 2, length / 2 } do
			local spot = (base * CFrame.new(sideX * 1.15, 0, endAlong)).Position
			lantern(spot, 5)
		end
	end
	-- supports down into the water
	for _, t in { 0.22, 0.5, 0.78 } do
		local along = -length / 2 + t * length
		for _, sideX in { -width / 2 + 0.6, width / 2 - 0.6 } do
			local top = arch(t)
			local spot = (base * CFrame.new(sideX, 0, along)).Position
			part({ Name = "Support", Size = Vector3.new(1.2, top + 8, 1.2), Position = spot + Vector3.new(0, (top - 8) / 2, 0), Color = WOOD_DARK, Material = Enum.Material.Wood })
		end
		local spot = (base * CFrame.new(0, arch(t) - 0.6, along)).Position
		part({ Name = "CrossBeam", Size = Vector3.new(width, 0.8, 0.8), CFrame = CFrame.lookAt(spot, spot + dir) , Color = WOOD_DARK, Material = Enum.Material.Wood })
	end
	-- where each end of the bridge meets the path: south end, north end
	local center = Vector3.new(x, 0, z)
	return center + dir * (length / 2 + 2), center - dir * (length / 2 + 2)
end

-- ===== Matchmaking tables =====
local stations = {} -- { Mode, Difficulty, Lantern, Light, Status, Title }
local STATUS_COLORS = { Open = GREEN, Filling = ORANGE, Starting = RED }

local function station(mode, difficulty, center, hooks)
	local accent = difficulty == "Easy" and GREEN or RED
	local title = ({ Duel = "1V1", Teams = "2V2", FFA = "FREE FOR ALL" })[mode]
	local facing = CFrame.lookAt(center, Vector3.new(GROVE.X, 0, GROVE.Z + 30)) -- (the sign side faces the grove path)

	if mode == "FFA" then
		-- a big round table with eight chairs
		part({ Name = "TableTop", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.8, 11, 11), CFrame = CFrame.new(center + Vector3.new(0, 3, 0)) * CFrame.Angles(0, 0, math.pi / 2), Color = WOOD, Material = Enum.Material.Wood })
		part({ Name = "TableTrim", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.5, 11.6, 11.6), CFrame = CFrame.new(center + Vector3.new(0, 2.85, 0)) * CFrame.Angles(0, 0, math.pi / 2), Color = accent })
		part({ Name = "TableLeg", Size = Vector3.new(2, 2.6, 2), Position = center + Vector3.new(0, 1.3, 0), Color = WOOD_DARK, Material = Enum.Material.Wood })
		local colors = { RED, ORANGE, GOLD, GREEN, BLUE, Color3.fromRGB(170, 110, 255), Color3.fromRGB(255, 120, 170), WHITE }
		for i = 1, 8 do
			local a = (i - 1) / 8 * math.pi * 2
			chair(center + Vector3.new(math.cos(a) * 8, 0, math.sin(a) * 8), center, colors[i])
		end
	else
		-- a wooden picnic table
		part({ Name = "TableTop", Size = Vector3.new(6, 0.8, mode == "Teams" and 9 or 6), CFrame = facing * CFrame.new(0, 3, 0), Color = WOOD, Material = Enum.Material.Wood })
		part({ Name = "TableCloth", Size = Vector3.new(2, 0.2, mode == "Teams" and 9.2 or 6.2), CFrame = facing * CFrame.new(0, 3.45, 0), Color = accent })
		for _, sz in { -1, 1 } do
			part({ Name = "TableLeg", Size = Vector3.new(5, 2.6, 0.8), CFrame = facing * CFrame.new(0, 1.3, sz * (mode == "Teams" and 3.4 or 2)), Color = WOOD_DARK, Material = Enum.Material.Wood })
		end
		if mode == "Duel" then
			-- two chairs facing each other
			chair((facing * CFrame.new(-5, 0, 0)).Position, center, accent)
			chair((facing * CFrame.new(5, 0, 0)).Position, center, accent)
		else
			-- two blue chairs against two red chairs
			for _, sz in { -2.2, 2.2 } do
				chair((facing * CFrame.new(-5, 0, sz)).Position, (facing * CFrame.new(0, 0, sz)).Position, BLUE)
				chair((facing * CFrame.new(5, 0, sz)).Position, (facing * CFrame.new(0, 0, sz)).Position, RED)
			end
		end
	end

	-- a post with a hanging lantern over the table (its color shows the queue status) and a sign
	local postSpot = (facing * CFrame.new(0, 0, mode == "FFA" and -8.5 or -7)).Position
	part({ Name = "LampPost", Size = Vector3.new(1, 13, 1), Position = postSpot + Vector3.new(0, 6.5, 0), Color = WOOD_DARK, Material = Enum.Material.Wood })
	local armEnd = Vector3.new(center.X, 12.5, center.Z)
	beam(postSpot + Vector3.new(0, 12.5, 0), armEnd, 0.6, WOOD_DARK)
	beam(armEnd, armEnd - Vector3.new(0, 2.2, 0), 0.15, DARK, Enum.Material.Metal)
	local lamp = part({ Name = "StatusLantern", Size = Vector3.new(2, 2.2, 2), Position = armEnd - Vector3.new(0, 3.3, 0), Color = GREEN, Material = Enum.Material.Neon })
	part({ Name = "LanternCap", Size = Vector3.new(2.6, 0.5, 2.6), Position = armEnd - Vector3.new(0, 2.1, 0), Color = DARK })
	local glow = light(lamp, GREEN, 20, 1.6)

	local signCf = CFrame.lookAt(postSpot + Vector3.new(0, 8, 0), postSpot + Vector3.new(0, 8, 0) + (facing.LookVector * -1)) -- faces away from the table
	signCf = CFrame.lookAt(signCf.Position, signCf.Position - facing.LookVector) * CFrame.new(0, 0, -0.7)
	local sign = part({ Name = "StationSign", Size = Vector3.new(9, 5, 0.5), CFrame = signCf, Color = DARK })
	part({ Name = "SignTrim", Size = Vector3.new(9.6, 5.6, 0.3), CFrame = signCf * CFrame.new(0, 0, 0.3), Color = accent })
	local gui = surface(sign, Enum.NormalId.Front, 40)
	local titleLabel = label(gui, { Size = UDim2.new(1, 0, 0.42, 0), Position = UDim2.fromScale(0, 0.04), Text = title, TextColor3 = GOLD })
	label(gui, { Size = UDim2.new(1, 0, 0.2, 0), Position = UDim2.fromScale(0, 0.46), Text = string.upper(difficulty), TextColor3 = accent })
	local status = label(gui, { Size = UDim2.new(0.94, 0, 0.26, 0), Position = UDim2.fromScale(0.03, 0.7), Text = "" })

	-- the prompt (on an invisible spot over the table, so it shows from every side)
	local anchor = part({ Name = "QueueSpot", Size = Vector3.new(1, 1, 1), Position = center + Vector3.new(0, 4.5, 0), Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false })
	prompt(anchor, "Join / leave queue", title .. " · " .. difficulty, function(player)
		hooks.Table(player, mode, difficulty)
	end, 14)
	billboard(anchor, title .. " · " .. string.upper(difficulty), accent, Vector3.new(0, 10, 0))

	table.insert(stations, { Mode = mode, Difficulty = difficulty, Lantern = lamp, Light = glow, Status = status, Title = titleLabel })
end

local function updateStations(hooks)
	for _, s in stations do
		local info = hooks.QueueStatus and hooks.QueueStatus(s.Mode, s.Difficulty)
		if info then
			local state, text
			if info.Starting then
				state, text = "Starting", "MATCH STARTING!"
			elseif info.StartsIn then
				state, text = "Filling", info.Count .. "/" .. info.Max .. " · starts in " .. info.StartsIn
			elseif info.Count > 0 then
				state, text = "Filling", info.Count .. "/" .. info.Needed .. " · need " .. (info.Needed - info.Count) .. " more!"
			else
				state, text = "Open", s.Mode == "Duel" and "Waiting for players" or ("Open · 0/" .. info.Needed)
			end
			s.Status.Text = text
			s.Lantern.Color = STATUS_COLORS[state]
			s.Light.Color = STATUS_COLORS[state]
		end
	end
end

-- ===== Other places =====
-- A market-style stall (Daily Puzzle / Practice) with a striped canopy
local function stall(position, target, title, color, onUse)
	local cf = CFrame.lookAt(position, Vector3.new(target.X, 0, target.Z))
	local counter = part({ Name = "StallCounter", Size = Vector3.new(10, 3.4, 3), CFrame = cf * CFrame.new(0, 1.7, 0), Color = WOOD, Material = Enum.Material.Wood })
	part({ Name = "StallTop", Size = Vector3.new(10.6, 0.5, 3.6), CFrame = cf * CFrame.new(0, 3.65, 0), Color = WOOD_LIGHT, Material = Enum.Material.Wood })
	for _, sx in { -4.6, 4.6 } do
		part({ Name = "StallPost", Size = Vector3.new(0.8, 9, 0.8), CFrame = cf * CFrame.new(sx, 4.5, 2.5), Color = WOOD_DARK, Material = Enum.Material.Wood })
	end
	for i = 0, 4 do
		part({ Name = "Canopy", Size = Vector3.new(2.4, 0.5, 6), CFrame = cf * CFrame.new(-4.8 + i * 2.4, 9.2, 0.6) * CFrame.Angles(math.rad(-14), 0, 0), Color = i % 2 == 0 and color or WHITE })
	end
	local sign = part({ Name = "StallSign", Size = Vector3.new(9, 2.6, 0.4), CFrame = cf * CFrame.new(0, 11.2, 2.6), Color = DARK })
	local gui = surface(sign, Enum.NormalId.Front, 40)
	label(gui, { Size = UDim2.fromScale(0.96, 0.9), Position = UDim2.fromScale(0.02, 0.05), Text = title, TextColor3 = color })
	prompt(counter, "Choose difficulty", title, onUse, 12)
	return counter
end

-- A round hut with a stepped roof (like a yurt)
local function hut(position)
	part({ Name = "HutWall", Shape = Enum.PartType.Cylinder, Size = Vector3.new(8, 18, 18), CFrame = CFrame.new(position + Vector3.new(0, 4, 0)) * CFrame.Angles(0, 0, math.pi / 2), Color = Color3.fromRGB(190, 130, 85) })
	for i, d in { 21, 16, 11, 6 } do
		part({ Name = "HutRoof", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1.6, d, d), CFrame = CFrame.new(position + Vector3.new(0, 7.8 + i * 1.4, 0)) * CFrame.Angles(0, 0, math.pi / 2), Color = i % 2 == 0 and Color3.fromRGB(150, 95, 60) or Color3.fromRGB(170, 110, 70) })
	end
	local door = CFrame.lookAt(position, Vector3.new(position.X + 10, 0, position.Z + 6)) * CFrame.new(0, 0, -9)
	part({ Name = "HutDoor", Size = Vector3.new(4, 6, 1), CFrame = door * CFrame.new(0, 3, 0), Color = WOOD_DARK, Material = Enum.Material.Wood })
	part({ Name = "HutDoorFrame", Size = Vector3.new(5, 7, 0.6), CFrame = door * CFrame.new(0, 3.5, 0.4), Color = WOOD_LIGHT, Material = Enum.Material.Wood })
end

local function tent(position, color)
	local h, w, l = 5, 7, 8
	part({ ClassName = "WedgePart", Name = "Tent", Size = Vector3.new(l, h, w / 2), CFrame = CFrame.new(position + Vector3.new(0, h / 2, -w / 4)), Color = color })
	part({ ClassName = "WedgePart", Name = "Tent", Size = Vector3.new(l, h, w / 2), CFrame = CFrame.new(position + Vector3.new(0, h / 2, w / 4)) * CFrame.Angles(0, math.pi, 0), Color = color })
	part({ Name = "TentDoor", Size = Vector3.new(0.3, 3, 2), Position = position + Vector3.new(l / 2 + 0.05, 1.5, 0), Color = DARK })
end

local function campfire(position)
	for i = 0, 5 do
		local a = i / 6 * math.pi * 2
		part({ Name = "FireStone", Size = Vector3.new(1.4, 1, 1.4), CFrame = CFrame.new(position + Vector3.new(math.cos(a) * 2.2, 0.4, math.sin(a) * 2.2)) * CFrame.Angles(0, a, 0.2), Color = ROCK[i % 3 + 1] })
	end
	for _, a in { 0, math.pi / 2 } do
		part({ Name = "Log", Shape = Enum.PartType.Cylinder, Size = Vector3.new(3.4, 0.8, 0.8), CFrame = CFrame.new(position + Vector3.new(0, 0.5, 0)) * CFrame.Angles(0, a, 0.25), Color = WOOD_DARK, Material = Enum.Material.Wood })
	end
	local core = part({ Name = "Fire", Size = Vector3.new(1, 1, 1), Position = position + Vector3.new(0, 1, 0), Transparency = 1, CanCollide = false })
	local fire = Instance.new("Fire")
	fire.Size = 5
	fire.Heat = 9
	fire.Parent = core
	light(core, Color3.fromRGB(255, 150, 60), 22, 2)
	-- log seats around it
	for i = 0, 2 do
		local a = i / 3 * math.pi * 2 + 0.5
		local spot = position + Vector3.new(math.cos(a) * 6, 0, math.sin(a) * 6)
		local seat = part({ ClassName = "Seat", Name = "LogSeat", Size = Vector3.new(5, 1.2, 1.6), CFrame = CFrame.lookAt(spot + Vector3.new(0, 0.6, 0), position + Vector3.new(0, 0.6, 0)) * CFrame.Angles(0, math.pi / 2, 0), Color = WOOD, Material = Enum.Material.Wood })
		seat.TopSurface = Enum.SurfaceType.Smooth
	end
end

local function waterfall(position)
	-- a stack of big grey rocks with water pouring down its face into the river
	part({ Name = "Cliff", Size = Vector3.new(22, 34, 46), Position = position + Vector3.new(-12, 15, 0), Color = ROCK[1] })
	part({ Name = "Cliff", Size = Vector3.new(18, 18, 18), CFrame = CFrame.new(position + Vector3.new(-14, 33, 12)) * CFrame.Angles(0.3, 0.6, 0.2), Color = ROCK[3] })
	part({ Name = "Cliff", Size = Vector3.new(16, 16, 16), CFrame = CFrame.new(position + Vector3.new(-14, 32, -13)) * CFrame.Angles(-0.2, 0.9, 0.3), Color = ROCK[2] })
	for i = 1, 14 do
		local y = rng:NextNumber(0, 28)
		local z = rng:NextNumber(-18, 18)
		if math.abs(z) > 6 or y > 26 then
			local s = rng:NextNumber(5, 10)
			part({ Name = "CliffRock", Size = Vector3.new(s, s * 0.9, s), CFrame = CFrame.new(position + Vector3.new(rng:NextNumber(-6, 0), y, z)) * CFrame.Angles(rng:NextNumber(-0.3, 0.3), rng:NextNumber(0, 3), rng:NextNumber(-0.3, 0.3)), Color = ROCK[rng:NextInteger(1, #ROCK)] })
		end
	end
	local fall = part({ Name = "Waterfall", Size = Vector3.new(1.5, 28, 10), Position = position + Vector3.new(0.5, 12.5, 0), Color = Color3.fromRGB(120, 210, 255), Transparency = 0.15, CanCollide = false })
	part({ Name = "WaterfallShine", Size = Vector3.new(0.4, 28, 3), Position = position + Vector3.new(1.4, 12.5, -1.5), Color = Color3.fromRGB(220, 245, 255), Material = Enum.Material.Neon, Transparency = 0.3, CanCollide = false })
	local foam = part({ Name = "Foam", Size = Vector3.new(4, 1, 12), Position = position + Vector3.new(3, -1, 0), Transparency = 1, CanCollide = false })
	local emitter = Instance.new("ParticleEmitter")
	emitter.Color = ColorSequence.new(Color3.new(1, 1, 1))
	emitter.Size = NumberSequence.new(1.5, 3)
	emitter.Transparency = NumberSequence.new(0.3, 1)
	emitter.Lifetime = NumberRange.new(0.8, 1.6)
	emitter.Rate = 40
	emitter.Speed = NumberRange.new(4, 8)
	emitter.SpreadAngle = Vector2.new(40, 40)
	emitter.EmissionDirection = Enum.NormalId.Top
	emitter.Parent = foam
	return fall
end

local function lighting()
	Lighting.ClockTime = 14.5
	Lighting.Brightness = 2.4
	Lighting.OutdoorAmbient = Color3.fromRGB(150, 150, 165)
	Lighting.GlobalShadows = true
	if not Lighting:FindFirstChildOfClass("Atmosphere") then
		local atmosphere = Instance.new("Atmosphere")
		atmosphere.Density = 0.22
		atmosphere.Haze = 0.8
		atmosphere.Color = Color3.fromRGB(200, 225, 255)
		atmosphere.Decay = Color3.fromRGB(140, 180, 230)
		atmosphere.Parent = Lighting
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

	-- Remove the template's grey Baseplate and its spawn (they fought with the lobby's ground)
	for _, child in workspace:GetChildren() do
		if child:IsA("BasePart") and child.Name == "Baseplate" then
			child:Destroy()
		elseif child:IsA("SpawnLocation") then
			child:Destroy()
		end
	end
	lighting()
	buildGround()

	-- ===== Bridges and paths =====
	local mainSouth, mainNorth = bridge(0, 10, 3.5)
	local westSouth, westNorth = bridge(-100, 7, 2.5)
	path({ Vector3.new(0, 0, 118), Vector3.new(0, 0, 86) }, 10) -- spawn to the plaza
	path({ Vector3.new(0, 0, 38), Vector3.new(mainSouth.X, 0, mainSouth.Z + 6), mainSouth }, 9) -- plaza to the big bridge
	path({ mainNorth, Vector3.new(mainNorth.X, 0, mainNorth.Z - 10), Vector3.new(0, 0, -50), GROVE }, 9) -- bridge to the grove
	path({ Vector3.new(-28, 0, -100), Vector3.new(-40, 0, -72), Vector3.new(-22, 0, -50), Vector3.new(0, 0, -50), Vector3.new(22, 0, -50), Vector3.new(40, 0, -72), Vector3.new(28, 0, -100), Vector3.new(0, 0, -112), Vector3.new(-28, 0, -100) }, 7) -- loop around the grove
	path({ Vector3.new(-24, 0, 62), Vector3.new(-60, 0, 58), Vector3.new(-95, 0, 40), Vector3.new(westSouth.X, 0, westSouth.Z + 8), westSouth }, 7) -- west: plaza, campsite, small bridge
	path({ westNorth, Vector3.new(westNorth.X - 6, 0, westNorth.Z - 20), Vector3.new(-118, 0, -76) }, 6) -- to the hut
	path({ Vector3.new(-95, 0, 40), Vector3.new(-130, 0, 8) }, 6) -- to the waterfall view
	path({ Vector3.new(24, 0, 62), Vector3.new(60, 0, 48), Vector3.new(85, 0, 30) }, 7) -- east: plaza to the dock
	path({ Vector3.new(40, 0, -72), Vector3.new(72, 0, -95) }, 7) -- grove to the lookout tower

	-- ===== Spawn and central plaza =====
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "Spawn"
	spawn.Anchored = true
	spawn.Size = Vector3.new(14, 1, 14)
	spawn.CFrame = CFrame.new(0, 0.5, 112)
	spawn.Color = Color3.fromRGB(230, 220, 200)
	spawn.Material = Enum.Material.SmoothPlastic
	spawn.TopSurface = Enum.SurfaceType.Smooth
	spawn.Duration = 0
	spawn.Neutral = true
	spawn.Parent = model
	local decal = spawn:FindFirstChildOfClass("Decal")
	if decal then
		decal:Destroy()
	end
	part({ Name = "SpawnRim", Size = Vector3.new(16, 0.8, 16), Position = Vector3.new(0, 0.4, 112), Color = WOOD, Material = Enum.Material.Wood })

	-- plaza: a round stone floor with a fountain in the middle
	part({ Name = "Plaza", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.6, 50, 50), CFrame = CFrame.new(PLAZA + Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, 0, math.pi / 2), Color = Color3.fromRGB(215, 205, 190) })
	part({ Name = "PlazaRim", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.5, 53, 53), CFrame = CFrame.new(PLAZA + Vector3.new(0, 0.25, 0)) * CFrame.Angles(0, 0, math.pi / 2), Color = Color3.fromRGB(165, 150, 135) })
	part({ Name = "FountainBasin", Shape = Enum.PartType.Cylinder, Size = Vector3.new(2.2, 15, 15), CFrame = CFrame.new(PLAZA + Vector3.new(0, 1.4, 0)) * CFrame.Angles(0, 0, math.pi / 2), Color = ROCK[2] })
	part({ Name = "FountainWater", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.4, 13, 13), CFrame = CFrame.new(PLAZA + Vector3.new(0, 2.4, 0)) * CFrame.Angles(0, 0, math.pi / 2), Color = Color3.fromRGB(80, 180, 255), Transparency = 0.2 })
	part({ Name = "FountainPillar", Shape = Enum.PartType.Cylinder, Size = Vector3.new(5, 2.4, 2.4), CFrame = CFrame.new(PLAZA + Vector3.new(0, 4.5, 0)) * CFrame.Angles(0, 0, math.pi / 2), Color = ROCK[1] })
	local bowl = part({ Name = "FountainBowl", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1, 6, 6), CFrame = CFrame.new(PLAZA + Vector3.new(0, 7.3, 0)) * CFrame.Angles(0, 0, math.pi / 2), Color = ROCK[2] })
	local spray = Instance.new("ParticleEmitter")
	spray.Color = ColorSequence.new(Color3.fromRGB(170, 225, 255))
	spray.Size = NumberSequence.new(0.6, 0.2)
	spray.Transparency = NumberSequence.new(0.2, 1)
	spray.Lifetime = NumberRange.new(0.9, 1.2)
	spray.Rate = 60
	spray.Speed = NumberRange.new(9, 12)
	spray.SpreadAngle = Vector2.new(18, 18)
	spray.Acceleration = Vector3.new(0, -28, 0)
	spray.EmissionDirection = Enum.NormalId.Top
	spray.Parent = bowl
	billboard(bowl, "MIDDLE WORD", GOLD, Vector3.new(0, 8, 0))

	-- Daily Puzzle and Practice stalls on the plaza
	stall(PLAZA + Vector3.new(-15, 0, -14), PLAZA, "DAILY PUZZLE", GOLD, function(player)
		hooks.OpenPlay(player, "Daily")
	end)
	stall(PLAZA + Vector3.new(15, 0, -14), PLAZA, "PRACTICE", Color3.fromRGB(170, 110, 255), function(player)
		hooks.OpenPlay(player, "Practice")
	end)

	-- benches around the plaza (off the paths)
	for _, deg in { 32, 58, 122, 148, 212, 238, 302, 328 } do
		local a = math.rad(deg)
		local spot = PLAZA + Vector3.new(math.cos(a) * 29, 0, math.sin(a) * 29)
		bench(CFrame.lookAt(spot, PLAZA) * CFrame.Angles(0, math.pi, 0))
	end
	for _, deg in { 45, 135, 225, 315 } do
		local a = math.rad(deg)
		lantern(PLAZA + Vector3.new(math.cos(a) * 26, 0, math.sin(a) * 26))
	end

	-- leaderboards (west of the plaza) and the Word of the Day (east)
	local boardInfo = {
		Wins = { "MOST WINS", BLUE, "No wins yet: be the first!" },
		Daily = { "TODAY'S EASY DAILY", GOLD, "Nobody has solved today's Easy Daily yet!" },
		DailyHard = { "TODAY'S HARD DAILY", RED, "Nobody has solved today's Hard Daily yet!" },
	}
	for i, kind in { "Wins", "Daily", "DailyHard" } do
		local info = boardInfo[kind]
		local spot = PLAZA + Vector3.new(-44, 0, (i - 2) * 26)
		local panel = board(spot, Vector3.new(PLAZA.X, 0, spot.Z), 22, 20, info[2])
		local gui = surface(panel, Enum.NormalId.Front, 20)
		label(gui, { Size = UDim2.new(1, 0, 0.12, 0), Position = UDim2.fromScale(0, 0.02), Text = info[1], TextColor3 = GOLD })
		local rows = {}
		for r = 1, 10 do
			rows[r] = label(gui, { Size = UDim2.new(0.92, 0, 0.075, 0), Position = UDim2.new(0.04, 0, 0.16 + (r - 1) * 0.082, 0), Text = "", TextXAlignment = Enum.TextXAlignment.Left })
		end
		local empty = label(gui, { Size = UDim2.new(0.9, 0, 0.1, 0), Position = UDim2.fromScale(0.05, 0.45), Text = info[3], TextColor3 = Color3.fromRGB(200, 200, 220) })
		Leaderboards.AddBoard(kind, rows, empty)
	end
	local wotdSpot = PLAZA + Vector3.new(44, 0, 0)
	local wotd = board(wotdSpot, Vector3.new(PLAZA.X, 0, wotdSpot.Z), 26, 16, Color3.fromRGB(170, 110, 255))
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

	-- daily reward gift and the Winner's Showcase, by the spawn path
	local giftSpot = Vector3.new(-20, 0, 94)
	part({ Name = "RewardBase", Size = Vector3.new(10, 1, 10), Position = giftSpot + Vector3.new(0, 0.5, 0), Color = WOOD, Material = Enum.Material.Wood })
	local gift = part({ Name = "GiftBox", Size = Vector3.new(5, 5, 5), Position = giftSpot + Vector3.new(0, 3.5, 0), Color = RED })
	part({ Name = "Ribbon", Size = Vector3.new(5.2, 5.2, 1), CFrame = gift.CFrame, Color = GOLD })
	part({ Name = "Ribbon", Size = Vector3.new(1, 5.2, 5.2), CFrame = gift.CFrame, Color = GOLD })
	billboard(gift, "DAILY REWARD", GOLD, Vector3.new(0, 5, 0))
	prompt(gift, "Claim", "Daily Reward", function(player)
		hooks.ClaimLogin(player)
	end)
	local podium = CFrame.new(20, 0, 94)
	part({ Name = "Podium", Size = Vector3.new(10, 3, 10), CFrame = podium * CFrame.new(0, 1.5, 0), Color = GOLD })
	part({ Name = "Podium", Size = Vector3.new(7, 2, 7), CFrame = podium * CFrame.new(0, 4, 0), Color = WHITE })
	winnerSpot = podium * CFrame.new(0, 5, 0) * CFrame.Angles(0, math.pi, 0) -- (the statue faces the spawn)
	local showcase = part({ Name = "ShowcaseSign", Size = Vector3.new(12, 4, 0.5), CFrame = podium * CFrame.new(0, 2.5, 5.6) * CFrame.Angles(0, math.pi, 0), Color = DARK })
	local showcaseGui = surface(showcase, Enum.NormalId.Front, 30)
	label(showcaseGui, { Size = UDim2.new(1, 0, 0.35, 0), Position = UDim2.fromScale(0, 0.03), Text = "WINNER'S SHOWCASE", TextColor3 = GOLD })
	winnerSign = label(showcaseGui, { Size = UDim2.new(1, 0, 0.55, 0), Position = UDim2.fromScale(0, 0.4), Text = "Win a match to stand here!" })

	-- lanterns along the main path
	for _, z in { 100, 76 } do
		lantern(Vector3.new(-7, 0, z))
		lantern(Vector3.new(7, 0, z))
	end
	-- fences along the river bank by the plaza (a gap for the bridge)
	for _, range in { { -44, -14 }, { 14, 44 } } do
		local points = {}
		for x = range[1], range[2], 5 do
			table.insert(points, Vector3.new(x, 0, riverZ(x) + riverWidth(x) / 2 + 4.5))
		end
		fence(points)
	end

	-- ===== The Match Grove =====
	station("Duel", "Easy", GROVE + Vector3.new(-22, 0, 22), hooks)
	station("Duel", "Hard", GROVE + Vector3.new(22, 0, 22), hooks)
	station("Teams", "Easy", GROVE + Vector3.new(-40, 0, -4), hooks)
	station("Teams", "Hard", GROVE + Vector3.new(40, 0, -4), hooks)
	station("FFA", "Easy", GROVE + Vector3.new(-16, 0, -24), hooks)
	station("FFA", "Hard", GROVE + Vector3.new(16, 0, -24), hooks)
	-- the grove's big sign, and a welcome arch at the end of the bridge path
	local title = board(Vector3.new(0, 0, -128), Vector3.new(0, 0, 0), 46, 12, GOLD)
	local titleGui = surface(title, Enum.NormalId.Front, 14)
	label(titleGui, { Size = UDim2.new(1, 0, 0.6, 0), Position = UDim2.fromScale(0, 0.05), Text = "MIDDLE WORD", TextColor3 = GOLD })
	label(titleGui, { Size = UDim2.new(1, 0, 0.25, 0), Position = UDim2.fromScale(0, 0.68), Text = "MATCH GROVE: walk up to a table to play!" })
	for _, sx in { -6, 6 } do
		part({ Name = "ArchPost", Size = Vector3.new(1.4, 12, 1.4), Position = Vector3.new(sx, 6, -46), Color = WOOD_DARK, Material = Enum.Material.Wood })
		lantern(Vector3.new(sx * 1.35, 0, -46), 6)
	end
	local arch = part({ Name = "ArchSign", Size = Vector3.new(14, 3, 0.8), Position = Vector3.new(0, 12.5, -46), Color = WOOD, Material = Enum.Material.Wood })
	local archGui = surface(arch, Enum.NormalId.Back, 30)
	label(archGui, { Size = UDim2.fromScale(0.96, 0.9), Position = UDim2.fromScale(0.02, 0.05), Text = "MATCH GROVE", TextColor3 = GOLD })
	-- string lights over the grove paths
	local corners = { Vector3.new(-40, 0, -60), Vector3.new(40, 0, -60), Vector3.new(40, 0, -108), Vector3.new(-40, 0, -108) }
	for i, c in corners do
		part({ Name = "LightPole", Size = Vector3.new(0.8, 14, 0.8), Position = c + Vector3.new(0, 7, 0), Color = WOOD_DARK, Material = Enum.Material.Wood })
		local n = corners[i % #corners + 1]
		beam(c + Vector3.new(0, 13.5, 0), n + Vector3.new(0, 13.5, 0), 0.12, DARK, Enum.Material.Metal)
		for k = 1, 7 do
			local p = c:Lerp(n, k / 8) + Vector3.new(0, 13.2 - math.sin(k / 8 * math.pi) * 2, 0)
			part({ Name = "StringBulb", Shape = Enum.PartType.Ball, Size = Vector3.one * 0.8, Position = p, Color = FLOWER_COLORS[(k + i) % #FLOWER_COLORS + 1], Material = Enum.Material.Neon, CanCollide = false })
		end
	end

	-- ===== West: campsite, hut, waterfall =====
	local camp = Vector3.new(-104, 0, 58)
	tent(camp + Vector3.new(-10, 0, -4), Color3.fromRGB(255, 140, 60))
	tent(camp + Vector3.new(-8, 0, 10), Color3.fromRGB(80, 170, 255))
	campfire(camp + Vector3.new(4, 0, 4))
	lantern(camp + Vector3.new(12, 0, -6), 6)
	-- a picnic table near the camp
	local picnic = CFrame.new(-72, 0, 78)
	part({ Name = "PicnicTop", Size = Vector3.new(10, 0.8, 4), CFrame = picnic * CFrame.new(0, 3, 0), Color = WOOD, Material = Enum.Material.Wood })
	for _, sz in { -3.4, 3.4 } do
		bench(picnic * CFrame.new(0, 0, sz) * CFrame.Angles(0, sz > 0 and 0 or math.pi, 0), WOOD_LIGHT)
	end
	hut(Vector3.new(-124, 0, -86))
	waterfall(Vector3.new(-166, 0, riverZ(-166)))
	-- waterfall lookout spot with a bench and a fence
	local view = Vector3.new(-134, 0, 4)
	bench(CFrame.lookAt(view, Vector3.new(-166, 0, riverZ(-166))) * CFrame.Angles(0, math.pi, 0) * CFrame.new(0, 0, 0))
	fence({ Vector3.new(-144, 0, -2), Vector3.new(-138, 0, -6), Vector3.new(-130, 0, -8), Vector3.new(-122, 0, -8) })

	-- ===== East: dock and lookout =====
	local dockZ = riverZ(85) + riverWidth(85) / 2
	local dockStart, dockEnd = Vector3.new(85, 0, dockZ + 6), Vector3.new(85, 0, dockZ - 10)
	local dockLength = (dockStart - dockEnd).Magnitude
	for i = 0, math.floor(dockLength / 2) do
		local p = dockStart:Lerp(dockEnd, i / math.floor(dockLength / 2))
		part({ Name = "DockPlank", Size = Vector3.new(7, 0.5, 2.1), Position = p + Vector3.new(0, 0.45, 0), Color = i % 2 == 0 and WOOD or WOOD_LIGHT, Material = Enum.Material.Wood })
	end
	for _, t in { 0.35, 0.7, 1 } do
		for _, sx in { -3.2, 3.2 } do
			local p = dockStart:Lerp(dockEnd, t) + Vector3.new(sx, 0, 0)
			part({ Name = "DockPost", Size = Vector3.new(0.9, 9, 0.9), Position = p + Vector3.new(0, -2.5, 0), Color = WOOD_DARK, Material = Enum.Material.Wood })
		end
	end
	lantern(dockEnd + Vector3.new(3.2, 0.7, 0), 4)
	bench(CFrame.lookAt(dockEnd + Vector3.new(0, 0.7, 2.5), dockEnd + Vector3.new(0, 0.7, -10)) * CFrame.Angles(0, math.pi, 0))
	-- a little rowboat tied up by the dock
	local boat = CFrame.new(dockEnd + Vector3.new(-6.5, -1.2, 2))
	part({ Name = "Boat", Size = Vector3.new(4, 0.6, 8), CFrame = boat, Color = Color3.fromRGB(230, 90, 70) })
	for _, sx in { -1.9, 1.9 } do
		part({ Name = "BoatSide", Size = Vector3.new(0.4, 1.4, 8), CFrame = boat * CFrame.new(sx, 0.7, 0), Color = WHITE })
	end
	part({ Name = "BoatSeat", Size = Vector3.new(3.4, 0.4, 1.2), CFrame = boat * CFrame.new(0, 0.9, 0), Color = WOOD, Material = Enum.Material.Wood })
	-- lookout tower: a raised deck with stairs up the west side
	local deck = Vector3.new(112, 11.6, -95)
	part({ Name = "LookoutDeck", Size = Vector3.new(16, 0.8, 16), Position = deck, Color = WOOD, Material = Enum.Material.Wood })
	local deckCorners = { Vector3.new(-7.6, 0, -7.6), Vector3.new(7.6, 0, -7.6), Vector3.new(7.6, 0, 7.6), Vector3.new(-7.6, 0, 7.6) }
	for i, c in deckCorners do
		part({ Name = "DeckPost", Size = Vector3.new(1, 15, 1), Position = Vector3.new(deck.X + c.X, 7.5, deck.Z + c.Z), Color = WOOD_DARK, Material = Enum.Material.Wood })
		if i ~= 4 then -- (the open side is where the stairs come up)
			local n = deckCorners[i % 4 + 1]
			beam(deck + c + Vector3.new(0, 3, 0), deck + n + Vector3.new(0, 3, 0), 0.5, WOOD)
		end
	end
	for k = 1, 15 do
		local top = k * 0.8
		part({ Name = "Stair", Size = Vector3.new(2, top, 6), Position = Vector3.new(deck.X - 8 - (15 - k) * 2 - 1, top / 2, deck.Z), Color = k % 2 == 0 and WOOD or WOOD_LIGHT, Material = Enum.Material.Wood })
	end
	local scope = part({ Name = "Telescope", Shape = Enum.PartType.Cylinder, Size = Vector3.new(3, 0.8, 0.8), CFrame = CFrame.new(deck + Vector3.new(0, 4, -4)) * CFrame.Angles(0, math.rad(60), math.rad(20)), Color = DARK, Material = Enum.Material.Metal })
	part({ Name = "TelescopeStand", Size = Vector3.new(0.5, 3.2, 0.5), Position = deck + Vector3.new(0, 2, -4), Color = DARK, Material = Enum.Material.Metal })
	billboard(scope, "LOOKOUT", GOLD, Vector3.new(0, 5, 0))

	-- ===== Nature: rocks on the banks, trees, bushes, flowers =====
	local bridgeXs = { 0, -100, 85 }
	for x = -150, 190, 9 do
		local nearBridge = false
		for _, bx in bridgeXs do
			if math.abs(x - bx) < 14 then
				nearBridge = true
			end
		end
		if not nearBridge and rng:NextNumber() < 0.75 then
			local side = rng:NextNumber() < 0.5 and -1 or 1
			local z = riverZ(x) + side * (riverWidth(x) / 2 + 1)
			rocks(Vector3.new(x + rng:NextNumber(-3, 3), -0.5, z), rng:NextInteger(1, 3), 0.9)
		end
	end
	-- places trees must keep away from (x, z, radius)
	local keepClear = {
		{ PLAZA.X, PLAZA.Z, 52 }, { 0, 112, 14 }, { -20, 94, 9 }, { 20, 94, 9 },
		{ GROVE.X, GROVE.Z, 60 }, { 0, -128, 26 }, { -104, 58, 22 }, { -72, 78, 10 },
		{ -124, -86, 16 }, { -166, riverZ(-166), 24 }, { -134, 4, 10 }, { 85, 18, 14 }, { 98, -95, 24 },
	}
	local placed = {}
	local function clear(x, z, radius)
		if math.abs(x) > 150 or math.abs(z) > 145 then
			return false
		end
		if math.abs(z - riverZ(x)) < riverWidth(x) / 2 + 5 + radius then
			return false
		end
		for _, seg in pathSegments do
			if distanceToSegment(Vector3.new(x, 0, z), seg[1], seg[2]) < seg[3] / 2 + 2.5 + radius then
				return false
			end
		end
		for _, spot in keepClear do
			if (x - spot[1]) ^ 2 + (z - spot[2]) ^ 2 < (spot[3] + radius) ^ 2 then
				return false
			end
		end
		for _, p in placed do
			if (p.X - x) ^ 2 + (p.Z - z) ^ 2 < (p.Y + radius) ^ 2 then
				return false
			end
		end
		return true
	end
	local function scatter(count, radius, make, minX, maxX, minZ, maxZ)
		local made = 0
		for _ = 1, count * 12 do
			if made >= count then
				break
			end
			local x, z = rng:NextNumber(minX, maxX), rng:NextNumber(minZ, maxZ)
			if clear(x, z, radius) then
				table.insert(placed, Vector3.new(x, radius, z))
				make(Vector3.new(x, 0, z))
				made += 1
			end
		end
	end
	-- forests at the foot of the mountains
	scatter(26, 5, function(p) pine(p, rng:NextNumber(0.9, 1.5)) end, -150, 150, -145, -115)
	scatter(18, 5, function(p) pine(p, rng:NextNumber(0.9, 1.5)) end, -150, -110, -145, 145)
	scatter(18, 5, function(p) pine(p, rng:NextNumber(0.9, 1.5)) end, 110, 150, -145, 145)
	scatter(14, 5, function(p) pine(p, rng:NextNumber(0.9, 1.4)) end, -150, 150, 120, 145)
	-- round trees around the park and by the river
	scatter(28, 5, function(p) roundTree(p, rng:NextNumber(0.8, 1.25)) end, -140, 140, -110, 125)
	scatter(26, 2.5, function(p) bush(p, rng:NextNumber(2.5, 4.5)) end, -145, 145, -140, 140)
	scatter(40, 1.6, flowers, -145, 145, -140, 140)
	-- a few big boulders out in the grass
	scatter(10, 4, function(p) rocks(p, rng:NextInteger(2, 4), 1.4) end, -145, 145, -140, 140)

	-- an invisible wall at the foot of the mountains (so nobody climbs out of the valley).
	-- Fully transparent, so the camera looks straight through it.
	for _, wall in {
		{ Vector3.new(340, 200, 2), Vector3.new(0, 100, -158) },
		{ Vector3.new(340, 200, 2), Vector3.new(0, 100, 158) },
		{ Vector3.new(2, 200, 340), Vector3.new(-160, 100, 0) },
		{ Vector3.new(2, 200, 340), Vector3.new(160, 100, 0) },
	} do
		part({ Name = "Boundary", Size = wall[1], Position = wall[2], Transparency = 1, CanCollide = true })
	end

	model.Parent = workspace
	Leaderboards.Start()

	-- keep the matchmaking tables' signs and lanterns up to date
	task.spawn(function()
		while true do
			pcall(updateStations, hooks)
			task.wait(1)
		end
	end)
end

return Lobby
