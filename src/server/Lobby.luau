-- The lobby: MOUNTAIN RIVER PARK. A little green valley ringed by mountains, with a river running
-- through it, wooden bridges, and places to hang out between matches.
--
--   Middle: the hub: the spawn and the central plaza (fountain, Daily Puzzle and Practice booths),
--           with the leaderboards, Word of the Day and the daily reward gift by the spawn.
--   East:   the 1V1 avenue: 5 Easy tables on one side and 5 Hard tables on the other.
--   West:   the 2V2 avenue (3 Easy, 3 Hard), and the FREE FOR ALL corner by the river (2 Easy, 2 Hard).
--   Beyond: the river and its flat wooden bridges, the campsite, a round hut, the waterfall and the dock.
--
-- Everything is smooth anchored parts (no terrain): flat grass, a part-built river, low-poly mountains.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")

local WordOfDay = require(ReplicatedStorage.Shared.WordOfDay)
local Crates = require(ReplicatedStorage.Shared.Crates)
local Leaderboards = require(script.Parent.Leaderboards)

local Lobby = {}

local SPAWN = CFrame.new(0, 4, 112)
local PLAZA = Vector3.new(0, 0, 62)
local MEADOW = Vector3.new(0, 0, -84) -- (north of the river: a picnic spot)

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
	local back = part({ Name = "ChairBack", Size = Vector3.new(2.6, 2.6, 0.4), CFrame = cf * CFrame.new(0, 3.3, 1.2), Color = color })
	local legs = part({ Name = "ChairLegs", Size = Vector3.new(2, 1.5, 2), CFrame = cf * CFrame.new(0, 0.75, 0), Color = WOOD_DARK, Material = Enum.Material.Wood })
	return seat, back, legs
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
-- A flat wooden bridge across the river at x: planks, railings and supports.
local function bridge(x, width)
	local rise = 0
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
-- Every table has its own queue: sit in one of its chairs to join, get up to leave.
local stations = {} -- { Mode, Difficulty, Id, Light, Trim, Status }
local STATUS_COLORS = { Open = GREEN, Filling = ORANGE, Starting = RED }
local TITLES = { Duel = "1V1", Teams = "2V2", FFA = "FREE FOR ALL" }

-- ===== Chair skins =====
-- While you sit in a table chair it shows your equipped skin; when you get up it goes back to normal.
local seated = {} -- [seat] = { Player, Back, Legs, Color, BackColor, Skin, Deco, Movers }

-- Tier 3 / VIP chairs are new models: extra glowing pieces built around the chair while you sit in it.
-- (seat space: x = sideways, y = up, +z = behind you; the back is at z = 1.2, its top at y = 2.8)
local function decoPart(holder, info, seat, props)
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Material = props.Material or Enum.Material.Neon
	p.Shape = props.Shape or Enum.PartType.Block
	p.Size = props.Size
	p.Transparency = props.Transparency or 0
	p.CFrame = seat.CFrame * (props.At or CFrame.new())
	p.Name = props.Name or "Deco"
	p.Parent = holder
	-- Tint: which skin color it follows (0 = seat color, 0.5 = back color; animated skins keep fading)
	table.insert(info.Deco, { Part = p, Tint = props.Tint or 0, Fixed = props.Color })
	if props.Color then
		p.Color = props.Color
	end
	if props.Move then
		table.insert(info.Movers, { Part = p, Move = props.Move })
	end
	return p
end

local GOLD_TRIM = Color3.fromRGB(255, 215, 70)

-- Smooth Blender-made meshes for the fancy chairs (see tools/blender/README.md). Once ChairMeshes.fbx is
-- imported into Studio and the model is put in ReplicatedStorage as "ChairMeshes", these are used;
-- until then the chairs are built from parts (the code below works either way).
-- Each mesh's center and size in the chair's space (from tools/blender/meshes.json).
local MESHES = {
	PodShell = { Center = Vector3.new(0, 1.201, 0.364), Size = Vector3.new(3.455, 4.291, 2.73) },
	PodCushion = { Center = Vector3.new(0, 1.143, 0.243), Size = Vector3.new(2.183, 2.485, 2.171) },
	ThroneBody = { Center = Vector3.new(0, 2.064, 0.051), Size = Vector3.new(3.694, 5.673, 2.996) },
	ThroneTrim = { Center = Vector3.new(0, 3.195, 0.06), Size = Vector3.new(3.36, 5.89, 3.22) },
	Wing = { Center = Vector3.new(1.528, 0.887, 0), Size = Vector3.new(3.596, 2.175, 0.35) }, -- (center measured from the wing's root)
	Halo = { Center = Vector3.new(0, 0, 0), Size = Vector3.new(2.58, 0.28, 2.58) },
	HoverRing = { Center = Vector3.new(0, 0, 0), Size = Vector3.new(3.6, 0.28, 3.46) },
	Diamond = { Center = Vector3.new(0, -0.225, 0), Size = Vector3.new(1.24, 1.05, 1.24) },
}
local function meshTemplate(name)
	local folder = ReplicatedStorage:FindFirstChild("ChairMeshes")
	local found = folder and folder:FindFirstChild(name, true)
	return found and found:IsA("MeshPart") and found or nil
end
local function hasMeshes(...)
	for _, name in { ... } do
		if not meshTemplate(name) then
			return false
		end
	end
	return true
end
-- a copy of a mesh, placed by its center (At = where the mesh's own origin point goes, in chair space)
local function meshPart(holder, info, seat, name, props)
	local template = meshTemplate(name)
	local spec = MESHES[name]
	local p = template:Clone()
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, true
	local scale = props.Scale or 1
	local center = spec.Center * scale
	p.Size = spec.Size * scale
	p.Material = props.Material or Enum.Material.SmoothPlastic
	p.Reflectance = props.Reflectance or 0
	p.Transparency = props.Transparency or 0
	p.Name = name
	for _, child in p:GetChildren() do
		if child:IsA("SurfaceAppearance") or child:IsA("Decal") then
			child:Destroy()
		end
	end
	local at = props.At or CFrame.new()
	p.CFrame = seat.CFrame * at * CFrame.new(center)
	p.Parent = holder
	table.insert(info.Deco, { Part = p, Tint = props.Tint or 0, Fixed = props.Color })
	if props.Color then
		p.Color = props.Color
	end
	if props.Move then
		local move = props.Move
		table.insert(info.Movers, { Part = p, Move = function(t)
			return move(t) * CFrame.new(center)
		end })
	end
	return p
end
-- the chair's own seat and back disappear under a full mesh chair (you still sit in the same seat)
local function hideChair(info, seat)
	seat.Transparency = 1
	info.Back.Transparency = 1
	if info.Legs then
		info.Legs.Transparency = 1
	end
end

local MESH_BUILDERS = {
	-- an egg-shaped pod chair (Hover and Orbit chairs)
	Pod = function(mesh, _, hide)
		mesh("PodShell", { Tint = 0, Reflectance = 0.15, Look = "Body" })
		mesh("PodCushion", { Tint = 0.5, SkinMaterial = true })
		hide()
	end,
	Hover = function(mesh, add)
		mesh("HoverRing", { Material = Enum.Material.Neon, Tint = 0.5, Look = "Ring", Move = function(t)
			return CFrame.new(0, -1.15, 0) * CFrame.Angles(0, t * 1.5, 0)
		end })
		add({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.1, 2.7, 2.7), At = CFrame.new(0, -1.2, 0) * CFrame.Angles(0, 0, math.pi / 2), Transparency = 0.6 })
	end,
	Throne = function(mesh, _, hide)
		mesh("ThroneBody", { Tint = 0.5, Reflectance = 0.1, SkinMaterial = true, Look = "Body" })
		mesh("ThroneTrim", { Material = Enum.Material.Foil, Color = GOLD_TRIM, Reflectance = 0.2 })
		hide()
	end,
	Wings = function(mesh)
		for _, side in { -1, 1 } do
			mesh("Wing", { Material = Enum.Material.Neon, Tint = 0.5, Look = "Wings", Scale = 0.9, Move = function(t)
				-- swept back like folded bird wings, so they stay clear of the chair next to you
				-- (in 2v2 it's only 4.4 studs away) and of the throne's gold trim
				local flap = math.sin(t * 2.2) * math.rad(8)
				-- the right wing spreads to +x; the left one is the same wing turned around, with the sweep
				-- mirrored too (so both point backward)
				local turn = side == 1 and CFrame.new() or CFrame.Angles(0, math.pi, 0)
				return CFrame.new(side * 1.0, 2.8, 2.15) * turn * CFrame.Angles(0, math.rad(-65) * side, math.rad(20) + flap)
			end })
		end
	end,
	Halo = function(mesh)
		mesh("Halo", { Material = Enum.Material.Foil, Color = GOLD_TRIM, Reflectance = 0.2, Move = function(t)
			return CFrame.new(0, 6.7, 1.1) * CFrame.Angles(0, t * 1.2, 0)
		end })
	end,
	Diamond = function(mesh)
		mesh("Diamond", { Material = Enum.Material.Glass, Color = Color3.fromRGB(150, 235, 255), Transparency = 0.1, Reflectance = 0.3, Move = function(t)
			return CFrame.new(0, 7.2 + math.sin(t * 2) * 0.25, 1.2) * CFrame.Angles(0, t * 1.5, 0)
		end })
	end,
}
local MESHES_FOR = { Pod = { "PodShell", "PodCushion" }, Hover = { "HoverRing" }, Throne = { "ThroneBody", "ThroneTrim" }, Wings = { "Wing" }, Halo = { "Halo" }, Diamond = { "Diamond" } }

local MODEL_BUILDERS = {
	-- no legs: floats on a ring of light spinning under the seat
	Hover = function(add)
		for i = 1, 10 do
			local angle = i / 10 * math.pi * 2
			add({ Size = Vector3.new(0.45, 0.25, 0.45), Tint = 0.5, Move = function(t)
				local a = angle + t * 2
				return CFrame.new(math.cos(a) * 1.6, -1.1, math.sin(a) * 1.6) * CFrame.Angles(0, -a, 0)
			end })
		end
		add({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.15, 2.6, 2.6), At = CFrame.new(0, -1.15, 0) * CFrame.Angles(0, 0, math.pi / 2), Transparency = 0.45 })
	end,
	-- three glowing orbs circling high up (low down they went through the table and the next chair);
	-- on a throne they circle the crown/halo
	Orbit = function(add, model)
		local throne = table.find(model, "Throne") ~= nil
		local height, radius, back = throne and 6.7 or 4.4, throne and 1.9 or 2.2, throne and 1.1 or 0
		for i = 1, 3 do
			local phase = i / 3 * math.pi * 2
			add({ Shape = Enum.PartType.Ball, Size = Vector3.new(0.6, 0.6, 0.6), Tint = i / 3, Look = "Orbs", Move = function(t)
				local a = phase + t * 1.4
				return CFrame.new(math.cos(a) * radius, height + math.sin(t * 2 + phase) * 0.3, back + math.sin(a) * radius)
			end })
		end
	end,
	-- a tall back with a crown of points, and armrests
	Throne = function(add)
		add({ Material = Enum.Material.Glass, Size = Vector3.new(2.8, 2.2, 0.5), At = CFrame.new(0, 3.9, 1.25), Tint = 0.5 })
		add({ Size = Vector3.new(3, 0.3, 0.6), At = CFrame.new(0, 2.85, 1.25), Color = GOLD_TRIM })
		for _, x in { -1.1, 0, 1.1 } do
			local tall = x == 0 and 1.1 or 0.8
			add({ Size = Vector3.new(tall, tall, x == 0 and 0.8 or 0.7), At = CFrame.new(x, 5 + (x == 0 and 0.15 or 0), 1.25) * CFrame.Angles(0, 0, math.rad(45)), Color = GOLD_TRIM })
		end
		for _, side in { -1, 1 } do
			-- (stops short of the chair back so the two never overlap)
			add({ Material = Enum.Material.Glass, Size = Vector3.new(0.45, 0.5, 2.1), At = CFrame.new(side * 1.5, 0.75, -0.15), Tint = 0.5 })
			add({ Shape = Enum.PartType.Ball, Size = Vector3.new(0.7, 0.7, 0.7), At = CFrame.new(side * 1.5, 0.85, -1.25), Color = GOLD_TRIM })
		end
	end,
	-- two wings of glowing feathers behind the back, slowly flapping
	Wings = function(add)
		for _, side in { -1, 1 } do
			for f = 1, 5 do
				local spread = math.rad(6 + f * 10)
				local length = 3 - f * 0.3
				-- each feather a little further back so they don't sit in the same flat plane (that flickers)
				local depth = 1.95 + f * 0.05
				add({ Size = Vector3.new(0.6, length, 0.15), Tint = f / 5, Move = function(t)
					local flap = math.sin(t * 2.2) * math.rad(8)
					return CFrame.new(side * 0.4, 3, depth) * CFrame.Angles(0, side * math.rad(-20), side * -(spread + flap)) * CFrame.new(0, length / 2, 0)
				end })
			end
		end
	end,
	-- a spinning halo above the throne
	Halo = function(add)
		for i = 1, 12 do
			local angle = i / 12 * math.pi * 2
			add({ Shape = Enum.PartType.Ball, Size = Vector3.new(0.4, 0.4, 0.4), Color = GOLD_TRIM, Move = function(t)
				local a = angle + t * 1.5
				return CFrame.new(math.cos(a) * 1.2, 6.4, 1.1 + math.sin(a) * 1.2)
			end })
		end
	end,
	-- a big diamond floating and turning above the throne
	Diamond = function(add)
		add({ Material = Enum.Material.Glass, Size = Vector3.new(1.1, 1.1, 1.1), Transparency = 0.15, Color = Color3.fromRGB(150, 235, 255), Move = function(t)
			return CFrame.new(0, 7.2 + math.sin(t * 2) * 0.25, 1.2) * CFrame.Angles(0, t * 1.5, 0) * CFrame.Angles(math.rad(45), 0, math.rad(45))
		end })
	end,
}

local function buildModel(seat, info, skin)
	info.Deco, info.Movers = {}, {}
	seat.Transparency = 0
	info.Back.Transparency = 0
	if info.Legs then
		info.Legs.Transparency = 0
	end
	if not skin or not skin.Model then
		return
	end
	local holder = Instance.new("Model")
	holder.Name = "SkinEffect"
	-- a skin's Look gives some pieces a fixed color (e.g. the Cosmic Throne's purple body and pink wings)
	local function look(props)
		local color = props.Look and skin.Look and skin.Look[props.Look]
		if color then
			props.Color = color
		end
		return props
	end
	local function add(props)
		return decoPart(holder, info, seat, look(props))
	end
	-- the smooth mesh bodies look best shiny, not glowing: Neon skins use SmoothPlastic there
	local skinMaterial = skin.Material ~= "Neon" and Enum.Material[skin.Material] or Enum.Material.SmoothPlastic
	local function mesh(name, props)
		if props.SkinMaterial then
			props.Material = skinMaterial
		end
		return meshPart(holder, info, seat, name, look(props))
	end
	local function hide()
		hideChair(info, seat)
	end
	for _, piece in skin.Model do
		-- the Blender mesh version if it's been imported, otherwise the parts version
		if MESH_BUILDERS[piece] and hasMeshes(table.unpack(MESHES_FOR[piece])) then
			MESH_BUILDERS[piece](mesh, add, hide)
		elseif MODEL_BUILDERS[piece] then
			MODEL_BUILDERS[piece](add, skin.Model)
		end
	end
	if table.find(skin.Model, "Hover") and info.Legs then
		info.Legs.Transparency = 1
	end
	for _, d in info.Deco do
		if not d.Fixed then
			d.Part.Color = d.Tint < 0.25 and skin.Seat or skin.Back
		end
	end
	holder.Parent = seat
end

local function paint(seat, player)
	local info = seated[seat]
	if not info then
		return
	end
	for _, child in seat:GetChildren() do
		if child.Name == "SkinEffect" then
			child:Destroy()
		end
	end
	local skinId = player and player:GetAttribute("ChairSkin")
	local skin = skinId and skinId ~= Crates.Default and Crates.Skins[skinId]
	info.Skin = skin or nil
	buildModel(seat, info, skin or nil)
	if not skin then
		seat.Color, seat.Material, seat.Reflectance = info.Color, Enum.Material.SmoothPlastic, 0
		info.Back.Color, info.Back.Material = info.BackColor, Enum.Material.SmoothPlastic
		return
	end
	local material = Enum.Material[skin.Material] or Enum.Material.SmoothPlastic
	seat.Color, seat.Material = skin.Seat, material
	seat.Reflectance = (skin.Material == "Glass" or skin.Material == "Foil") and 0.25 or 0
	info.Back.Color, info.Back.Material = skin.Back, material
	for _, kind in skin.Effects or {} do
		local effect
		if kind == "Fire" then
			effect = Instance.new("Fire")
			effect.Color, effect.SecondaryColor, effect.Size, effect.Heat = skin.Seat, skin.Back, 3, 6
		elseif kind == "Sparkles" then
			effect = Instance.new("Sparkles")
			effect.SparkleColor = skin.Back
		elseif kind == "Glow" then
			effect = Instance.new("PointLight")
			effect.Color, effect.Range, effect.Brightness = skin.Seat, 10, 1.5
		elseif kind == "Stars" then
			-- little twinkling stars drifting up around the chair
			effect = Instance.new("ParticleEmitter")
			effect.Color = ColorSequence.new(Color3.new(1, 1, 1), skin.Back)
			effect.LightEmission = 1
			effect.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.3, 0.35), NumberSequenceKeypoint.new(1, 0) })
			effect.Transparency = NumberSequence.new(0, 0.4)
			effect.Lifetime = NumberRange.new(1.5, 2.5)
			effect.Rate = 10
			effect.Speed = NumberRange.new(0.6, 1.4)
			effect.SpreadAngle = Vector2.new(180, 180)
			effect.Rotation = NumberRange.new(0, 360)
			effect.RotSpeed = NumberRange.new(-90, 90)
		end
		if effect then
			effect.Name = "SkinEffect"
			effect.Parent = seat
		end
	end
end

-- Animated skins (Tier 3 and a few others) keep fading through their colors while someone sits in them
local function animateChairs(now)
	for seat, info in seated do
		local skin = info.Skin
		if skin and skin.Cycle then
			seat.Color = Crates.ColorAt(skin, now)
			info.Back.Color = Crates.ColorAt(skin, now, 0.5)
			for _, d in info.Deco or {} do
				if not d.Fixed then
					d.Part.Color = Crates.ColorAt(skin, now, d.Tint)
				end
			end
		end
	end
end

-- The moving pieces (spinning rings, orbiting orbs, flapping wings) move every frame
local function moveChairParts(now)
	for seat, info in seated do
		for _, m in info.Movers or {} do
			m.Part.CFrame = seat.CFrame * m.Move(now)
		end
	end
end

-- Repaint the chair a player is sitting in (after they equip a new skin)
function Lobby.RefreshSkin(player)
	for seat, info in seated do
		if info.Player == player then
			paint(seat, player)
		end
	end
end

-- Sitting in this table chair queues you; standing up leaves the queue
local function tableSeat(seat, back, legs, onSit, onStand)
	seated[seat] = { Player = nil, Back = back, Legs = legs, Color = seat.Color, BackColor = back.Color }
	seat:GetPropertyChangedSignal("Occupant"):Connect(function()
		local info = seated[seat]
		local humanoid = seat.Occupant
		local player = humanoid and Players:GetPlayerFromCharacter(humanoid.Parent)
		local previous = info.Player
		info.Player = player
		paint(seat, player)
		if previous and previous ~= player then
			onStand(previous)
		end
		if player and player ~= previous then
			onSit(player)
		end
	end)
end

-- a table at center; its sign stands on the side facing `target` (the path)
local function station(mode, difficulty, center, target, hooks)
	local id = #stations + 1
	local accent = difficulty == "Easy" and GREEN or RED
	local title = TITLES[mode]
	local facing = CFrame.lookAt(center, Vector3.new(target.X, 0, target.Z))
	local function seatAt(seat, back, legs, side)
		tableSeat(seat, back, legs, function(player)
			hooks.Sit(player, mode, difficulty, id, side)
		end, function(player)
			hooks.Stand(player, mode, difficulty, id)
		end)
	end

	if mode == "FFA" then
		-- a big round table with eight chairs
		part({ Name = "TableTop", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.8, 11, 11), CFrame = CFrame.new(center + Vector3.new(0, 3, 0)) * CFrame.Angles(0, 0, math.pi / 2), Color = WOOD, Material = Enum.Material.Wood })
		part({ Name = "TableTrim", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.5, 11.6, 11.6), CFrame = CFrame.new(center + Vector3.new(0, 2.85, 0)) * CFrame.Angles(0, 0, math.pi / 2), Color = accent })
		part({ Name = "TableLeg", Size = Vector3.new(2, 2.6, 2), Position = center + Vector3.new(0, 1.3, 0), Color = WOOD_DARK, Material = Enum.Material.Wood })
		local colors = { RED, ORANGE, GOLD, GREEN, BLUE, Color3.fromRGB(170, 110, 255), Color3.fromRGB(255, 120, 170), WHITE }
		for i = 1, 8 do
			local a = (i - 0.5) / 8 * math.pi * 2
			seatAt(chair(center + Vector3.new(math.cos(a) * 8, 0, math.sin(a) * 8), center, colors[i]))
		end
	else
		-- a wooden picnic table
		local long = mode == "Teams" and 9 or 6
		part({ Name = "TableTop", Size = Vector3.new(6, 0.8, long), CFrame = facing * CFrame.new(0, 3, 0), Color = WOOD, Material = Enum.Material.Wood })
		part({ Name = "TableCloth", Size = Vector3.new(2, 0.2, long + 0.2), CFrame = facing * CFrame.new(0, 3.45, 0), Color = accent })
		for _, sz in { -1, 1 } do
			part({ Name = "TableLeg", Size = Vector3.new(5, 2.6, 0.8), CFrame = facing * CFrame.new(0, 1.3, sz * (long / 2 - 1)), Color = WOOD_DARK, Material = Enum.Material.Wood })
		end
		if mode == "Duel" then
			-- two chairs facing each other
			seatAt(chair((facing * CFrame.new(-5, 0, 0)).Position, center, accent))
			seatAt(chair((facing * CFrame.new(5, 0, 0)).Position, center, accent))
		else
			-- two blue chairs against two red chairs
			for _, sz in { -2.2, 2.2 } do
				local blueSeat, blueBack, blueLegs = chair((facing * CFrame.new(-5, 0, sz)).Position, (facing * CFrame.new(0, 0, sz)).Position, BLUE)
				seatAt(blueSeat, blueBack, blueLegs, 1)
				local redSeat, redBack, redLegs = chair((facing * CFrame.new(5, 0, sz)).Position, (facing * CFrame.new(0, 0, sz)).Position, RED)
				seatAt(redSeat, redBack, redLegs, 2)
			end
		end
	end

	-- a wooden sign post on the path side: mode, difficulty and the live queue status.
	-- The colored bar on top and the frame show the status: green open, orange filling, red starting.
	local ahead = ({ Duel = 6.5, Teams = 7.5, FFA = 10 })[mode]
	local postSpot = (facing * CFrame.new(0, 0, -ahead)).Position
	part({ Name = "SignPost", Size = Vector3.new(0.8, 6, 0.8), Position = postSpot + Vector3.new(0, 3, 0), Color = WOOD_DARK, Material = Enum.Material.Wood })
	local signCf = CFrame.lookAt(postSpot + Vector3.new(0, 7.6, 0), postSpot + Vector3.new(0, 7.6, 0) + facing.LookVector) * CFrame.new(0, 0, -0.5)
	local sign = part({ Name = "StationSign", Size = Vector3.new(8, 4.4, 0.4), CFrame = signCf, Color = DARK })
	local trim = part({ Name = "SignTrim", Size = Vector3.new(8.6, 5, 0.3), CFrame = signCf * CFrame.new(0, 0, 0.3), Color = GREEN })
	local bar = part({ Name = "StatusLight", Size = Vector3.new(8.6, 0.6, 0.6), CFrame = signCf * CFrame.new(0, 2.8, 0.1), Color = GREEN, Material = Enum.Material.Neon })
	local gui = surface(sign, Enum.NormalId.Front, 40)
	label(gui, { Size = UDim2.new(1, 0, 0.4, 0), Position = UDim2.fromScale(0, 0.04), Text = title, TextColor3 = GOLD })
	label(gui, { Size = UDim2.new(1, 0, 0.2, 0), Position = UDim2.fromScale(0, 0.45), Text = string.upper(difficulty), TextColor3 = accent })
	local status = label(gui, { Size = UDim2.new(0.94, 0, 0.26, 0), Position = UDim2.fromScale(0.03, 0.7), Text = "" })

	table.insert(stations, { Mode = mode, Difficulty = difficulty, Id = id, Light = bar, Trim = trim, Status = status })
end

local function updateStations(hooks)
	for _, s in stations do
		local info = hooks.QueueStatus and hooks.QueueStatus(s.Mode, s.Difficulty, s.Id)
		if info then
			local state, text
			if info.Starting then
				state, text = "Starting", "MATCH STARTING!"
			elseif info.StartsIn then
				state, text = "Filling", info.Count .. "/" .. info.Max .. " · starts in " .. info.StartsIn
			elseif info.Count > 0 then
				state, text = "Filling", info.Count .. "/" .. info.Needed .. " · need " .. (info.Needed - info.Count) .. " more!"
			else
				state, text = "Open", "Sit down to play!"
			end
			s.Status.Text = text
			s.Light.Color = STATUS_COLORS[state]
			s.Trim.Color = STATUS_COLORS[state]
		end
	end
end

-- a big wooden sign naming an area
local function areaSign(position, target, title, subtitle)
	local panel = board(position, target, 20, 7, GOLD)
	local gui = surface(panel, Enum.NormalId.Front, 24)
	label(gui, { Size = UDim2.new(1, 0, 0.6, 0), Position = UDim2.fromScale(0, 0.04), Text = title, TextColor3 = GOLD })
	label(gui, { Size = UDim2.new(1, 0, 0.3, 0), Position = UDim2.fromScale(0, 0.66), Text = subtitle })
end

-- ===== The fountain =====
-- A white stone fountain with three tiers of water, a gold top and flowers around it.
local STONE = Color3.fromRGB(232, 228, 218)
local STONE_DARK = Color3.fromRGB(200, 194, 182)
local FOUNTAIN_WATER = Color3.fromRGB(85, 190, 255)
local function disc(name, center, y, diameter, height, color, extra)
	local props = { Name = name, Shape = Enum.PartType.Cylinder, Size = Vector3.new(height, diameter, diameter), CFrame = CFrame.new(center + Vector3.new(0, y, 0)) * CFrame.Angles(0, 0, math.pi / 2), Color = color }
	for key, value in extra or {} do
		props[key] = value
	end
	return part(props)
end
local function waterDrops(parent, direction, speed, rate)
	local e = Instance.new("ParticleEmitter")
	e.Color = ColorSequence.new(Color3.fromRGB(190, 235, 255))
	e.Size = NumberSequence.new(0.5, 0.25)
	e.Transparency = NumberSequence.new(0.15, 1)
	e.Lifetime = NumberRange.new(0.5, 0.8)
	e.Rate = rate
	e.Speed = NumberRange.new(speed, speed * 1.3)
	e.SpreadAngle = Vector2.new(10, 10)
	e.Acceleration = Vector3.new(0, -30, 0)
	e.EmissionDirection = direction
	e.Parent = parent
end
local function fountain(center)
	-- a lighter stone ring in the plaza floor
	disc("PlazaInlay", center, 0.6, 30, 0.2, STONE_DARK)
	-- the big basin, filled to the brim
	disc("FountainBasin", center, 1.6, 20, 2, STONE)
	disc("FountainRim", center, 2.85, 21, 0.5, WHITE)
	disc("FountainWater", center, 3, 18.6, 0.3, FOUNTAIN_WATER, { Transparency = 0.1, Reflectance = 0.1, CanCollide = false })
	disc("FountainShine", center, 3.08, 12, 0.2, Color3.fromRGB(150, 220, 255), { Transparency = 0.3, CanCollide = false })
	-- middle tier
	disc("FountainPillar", center, 5, 3.2, 4, STONE_DARK)
	disc("FountainBowlBase", center, 6.8, 6, 0.8, STONE)
	disc("FountainBowl", center, 7.5, 10, 0.9, WHITE)
	disc("FountainWater", center, 7.9, 9, 0.2, FOUNTAIN_WATER, { Transparency = 0.1, CanCollide = false })
	-- top tier
	disc("FountainPillar", center, 9.4, 1.8, 2.6, STONE_DARK)
	disc("FountainTopBowl", center, 10.9, 5, 0.7, WHITE)
	disc("FountainWater", center, 11.2, 4.2, 0.2, FOUNTAIN_WATER, { Transparency = 0.1, CanCollide = false })
	local top = part({ Name = "FountainTop", Shape = Enum.PartType.Ball, Size = Vector3.one * 1.6, Position = center + Vector3.new(0, 12.2, 0), Color = GOLD, Material = Enum.Material.Neon })
	-- water shooting up from the top, and spilling over the edges of both bowls
	waterDrops(top, Enum.NormalId.Top, 10, 50)
	for i = 1, 8 do
		local a = i / 8 * math.pi * 2
		local spill = part({ Name = "Spill", Size = Vector3.one * 0.5, Position = center + Vector3.new(math.cos(a) * 4.9, 7.8, math.sin(a) * 4.9), Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false })
		waterDrops(spill, Enum.NormalId.Bottom, 1, 14)
		local small = part({ Name = "Spill", Size = Vector3.one * 0.4, Position = center + Vector3.new(math.cos(a) * 2.4, 11.1, math.sin(a) * 2.4), Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false })
		waterDrops(small, Enum.NormalId.Bottom, 1, 8)
	end
	-- flowers around the basin
	for i = 1, 12 do
		local a = (i + 0.5) / 12 * math.pi * 2
		local spot = center + Vector3.new(math.cos(a) * 11.6, 0.9, math.sin(a) * 11.6)
		part({ Name = "FountainBush", Shape = Enum.PartType.Ball, Size = Vector3.new(1.8, 1.4, 1.8), Position = spot, Color = LEAF, CanCollide = false })
		part({ Name = "FountainFlower", Shape = Enum.PartType.Ball, Size = Vector3.one * 0.8, Position = spot + Vector3.new(0, 0.6, 0), Color = FLOWER_COLORS[i % #FLOWER_COLORS + 1], CanCollide = false })
	end
	billboard(top, "MIDDLE WORD", GOLD, Vector3.new(0, 6, 0))
end

-- ===== Other places =====
-- A market-style booth (Daily Puzzle / Practice) with a striped canopy and one window per difficulty:
-- step up to a window and press X / E / tap to start that game straight away.
local DIFF_COLORS = { Easy = GREEN, Normal = GOLD, Hard = RED }
local function stall(position, target, title, color, difficulties, onUse)
	local cf = CFrame.lookAt(position, Vector3.new(target.X, 0, target.Z))
	local width = #difficulties * 4.6 + 1.6
	part({ Name = "StallCounter", Size = Vector3.new(width, 3.4, 3), CFrame = cf * CFrame.new(0, 1.7, 0), Color = WOOD, Material = Enum.Material.Wood })
	part({ Name = "StallTop", Size = Vector3.new(width + 0.6, 0.5, 3.6), CFrame = cf * CFrame.new(0, 3.65, 0), Color = WOOD_LIGHT, Material = Enum.Material.Wood })
	for _, sx in { -width / 2 + 0.4, width / 2 - 0.4 } do
		part({ Name = "StallPost", Size = Vector3.new(0.8, 9, 0.8), CFrame = cf * CFrame.new(sx, 4.5, 2.5), Color = WOOD_DARK, Material = Enum.Material.Wood })
	end
	local stripes = math.ceil(width / 2.4)
	for i = 0, stripes - 1 do
		part({ Name = "Canopy", Size = Vector3.new(width / stripes, 0.5, 6), CFrame = cf * CFrame.new(-width / 2 + (i + 0.5) * width / stripes, 9.2, 0.6) * CFrame.Angles(math.rad(-14), 0, 0), Color = i % 2 == 0 and color or WHITE })
	end
	local sign = part({ Name = "StallSign", Size = Vector3.new(width - 1, 2.6, 0.4), CFrame = cf * CFrame.new(0, 11.2, 2.6), Color = DARK })
	local gui = surface(sign, Enum.NormalId.Front, 40)
	label(gui, { Size = UDim2.fromScale(0.96, 0.9), Position = UDim2.fromScale(0.02, 0.05), Text = title, TextColor3 = color })
	for i, difficulty in difficulties do
		local x = (i - (#difficulties + 1) / 2) * 4.6
		local plate = part({ Name = "WindowSign", Size = Vector3.new(4, 1.4, 0.2), CFrame = cf * CFrame.new(x, 2.2, -1.6), Color = DIFF_COLORS[difficulty] })
		local plateGui = surface(plate, Enum.NormalId.Front, 40)
		label(plateGui, { Size = UDim2.fromScale(0.96, 0.9), Position = UDim2.fromScale(0.02, 0.05), Text = string.upper(difficulty), TextColor3 = WHITE })
		local spot = part({ Name = "Window", Size = Vector3.new(1, 1, 1), CFrame = cf * CFrame.new(x, 4.5, -2), Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false })
		prompt(spot, "Play", title .. " · " .. difficulty, function(player)
			onUse(player, difficulty)
		end, 6)
	end
	return cf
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
	local mainSouth, mainNorth = bridge(0, 10)
	local westSouth, westNorth = bridge(-100, 7)
	path({ Vector3.new(0, 0, 118), Vector3.new(0, 0, 86) }, 10) -- spawn to the plaza
	path({ Vector3.new(0, 0, 38), Vector3.new(mainSouth.X, 0, mainSouth.Z + 6), mainSouth }, 9) -- plaza to the big bridge
	path({ mainNorth, Vector3.new(mainNorth.X, 0, mainNorth.Z - 10), MEADOW }, 8) -- bridge to the picnic meadow
	path({ Vector3.new(24, 0, 72), Vector3.new(148, 0, 72) }, 7) -- the 1V1 avenue
	path({ Vector3.new(148, 0, 72), Vector3.new(148, 0, 44), Vector3.new(92, 0, 30) }, 6) -- on to the dock
	path({ Vector3.new(-24, 0, 72), Vector3.new(-92, 0, 72) }, 7) -- the 2V2 avenue
	path({ Vector3.new(-92, 0, 72), Vector3.new(-102, 0, 46), Vector3.new(westSouth.X, 0, westSouth.Z + 8), westSouth }, 6) -- west: the small bridge
	path({ Vector3.new(-92, 0, 72), Vector3.new(-114, 0, 94) }, 6) -- to the campsite
	path({ westNorth, Vector3.new(westNorth.X - 6, 0, westNorth.Z - 20), Vector3.new(-118, 0, -76) }, 6) -- to the hut
	path({ Vector3.new(-102, 0, 46), Vector3.new(-130, 0, 8) }, 6) -- to the waterfall view
	path({ Vector3.new(-18, 0, 44), Vector3.new(-48, 0, 34), Vector3.new(-48, 0, -20) }, 6) -- the Free For All corner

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
	fountain(PLAZA)

	-- Daily Puzzle and Practice booths on the plaza: each window starts that game right away
	local dailyStall = stall(PLAZA + Vector3.new(-15, 0, -14), PLAZA, "DAILY PUZZLE", GOLD, { "Easy", "Hard" }, function(player, difficulty)
		hooks.Play(player, "Daily", difficulty)
	end)
	-- where the first-time tutorial arrow points (in front of the Daily Puzzle booth's windows)
	local tutorialTarget = part({ Name = "TutorialTarget", Size = Vector3.new(1, 1, 1), CFrame = dailyStall * CFrame.new(0, 3, -4), Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false, Parent = workspace })
	local attachment = Instance.new("Attachment")
	attachment.Name = "Target"
	attachment.Parent = tutorialTarget
	stall(PLAZA + Vector3.new(15, 0, -14), PLAZA, "PRACTICE", Color3.fromRGB(170, 110, 255), { "Easy", "Normal", "Hard" }, function(player, difficulty)
		hooks.Play(player, "Practice", difficulty)
	end)

	-- benches around the plaza (off the paths)
	for _, deg in { 32, 58, 122, 148, 212, 238, 302, 328 } do
		local a = math.rad(deg)
		local spot = PLAZA + Vector3.new(math.cos(a) * 29, 0, math.sin(a) * 29)
		bench(CFrame.lookAt(spot, PLAZA) * CFrame.Angles(0, math.pi, 0))
	end
	-- leaderboards and the Word of the Day in a row by the spawn, facing the plaza
	local boardInfo = {
		Wins = { "MOST WINS", BLUE, "No wins yet: be the first!" },
		Daily = { "TODAY'S EASY DAILY", GOLD, "Nobody has solved today's Easy Daily yet!" },
		DailyHard = { "TODAY'S HARD DAILY", RED, "Nobody has solved today's Hard Daily yet!" },
	}
	local boardX = { Wins = -56, Daily = -30, DailyHard = 30 }
	for _, kind in { "Wins", "Daily", "DailyHard" } do
		local info = boardInfo[kind]
		local spot = Vector3.new(boardX[kind], 0, 104)
		local panel = board(spot, Vector3.new(spot.X, 0, 0), 22, 20, info[2])
		local gui = surface(panel, Enum.NormalId.Front, 20)
		label(gui, { Size = UDim2.new(1, 0, 0.12, 0), Position = UDim2.fromScale(0, 0.02), Text = info[1], TextColor3 = GOLD })
		local rows = {}
		for r = 1, 10 do
			rows[r] = label(gui, { Size = UDim2.new(0.92, 0, 0.075, 0), Position = UDim2.new(0.04, 0, 0.16 + (r - 1) * 0.082, 0), Text = "", TextXAlignment = Enum.TextXAlignment.Left })
		end
		local empty = label(gui, { Size = UDim2.new(0.9, 0, 0.1, 0), Position = UDim2.fromScale(0.05, 0.45), Text = info[3], TextColor3 = Color3.fromRGB(200, 200, 220) })
		Leaderboards.AddBoard(kind, rows, empty)
	end
	local wotdSpot = Vector3.new(58, 0, 104)
	local wotd = board(wotdSpot, Vector3.new(wotdSpot.X, 0, 0), 26, 16, Color3.fromRGB(170, 110, 255))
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

	-- the daily reward gift, next to the spawn
	local giftSpot = Vector3.new(-16, 0, 118)
	part({ Name = "RewardBase", Size = Vector3.new(10, 1, 10), Position = giftSpot + Vector3.new(0, 0.5, 0), Color = WOOD, Material = Enum.Material.Wood })
	local gift = part({ Name = "GiftBox", Size = Vector3.new(5, 5, 5), Position = giftSpot + Vector3.new(0, 3.5, 0), Color = RED })
	part({ Name = "Ribbon", Size = Vector3.new(5.2, 5.2, 1), CFrame = gift.CFrame, Color = GOLD })
	part({ Name = "Ribbon", Size = Vector3.new(1, 5.2, 5.2), CFrame = gift.CFrame, Color = GOLD })
	billboard(gift, "DAILY REWARD", GOLD, Vector3.new(0, 5, 0))
	prompt(gift, "Claim", "Daily Reward", function(player)
		hooks.ClaimLogin(player)
	end)

	-- fences along the river bank by the plaza (a gap for the bridge)
	for _, range in { { -44, -14 }, { 14, 44 } } do
		local points = {}
		for x = range[1], range[2], 5 do
			table.insert(points, Vector3.new(x, 0, riverZ(x) + riverWidth(x) / 2 + 4.5))
		end
		fence(points)
	end

	-- ===== Matchmaking tables, right by the plaza =====
	-- 1V1 avenue (east): 5 Easy tables on the north side, 5 Hard on the south side, signs facing the path
	for i = 1, 5 do
		local x = 32 + (i - 1) * 24
		station("Duel", "Easy", Vector3.new(x, 0, 57), Vector3.new(x, 0, 72), hooks)
		station("Duel", "Hard", Vector3.new(x, 0, 87), Vector3.new(x, 0, 72), hooks)
	end
	areaSign(Vector3.new(154, 0, 72), Vector3.new(0, 0, 72), "1V1", "Green tables: Easy  ·  Red tables: Hard")
	-- 2V2 avenue (west): 3 Easy tables on the north side, 3 Hard on the south side
	for i = 1, 3 do
		local x = -38 - (i - 1) * 23
		station("Teams", "Easy", Vector3.new(x, 0, 56), Vector3.new(x, 0, 72), hooks)
		station("Teams", "Hard", Vector3.new(x, 0, 88), Vector3.new(x, 0, 72), hooks)
	end
	areaSign(Vector3.new(-110, 0, 70), Vector3.new(-50, 0, 72), "2V2", "Green tables: Easy  ·  Red tables: Hard")
	-- Free For All corner (north-west, by the river): 2 Easy and 2 Hard round tables
	for _, x in { -30, -66 } do
		station("FFA", "Easy", Vector3.new(x, 0, 26), Vector3.new(-48, 0, 26), hooks)
		station("FFA", "Hard", Vector3.new(x, 0, -8), Vector3.new(-48, 0, -8), hooks)
	end
	areaSign(Vector3.new(-48, 0, -28), Vector3.new(-48, 0, 20), "FREE FOR ALL", "Easy: nearer the plaza  ·  Hard: by the river")

	-- the park's big sign across the river, and a picnic spot in the meadow
	local title = board(Vector3.new(0, 0, -128), Vector3.new(0, 0, 0), 46, 12, GOLD)
	local titleGui = surface(title, Enum.NormalId.Front, 14)
	label(titleGui, { Size = UDim2.new(1, 0, 0.6, 0), Position = UDim2.fromScale(0, 0.05), Text = "MIDDLE WORD", TextColor3 = GOLD })
	label(titleGui, { Size = UDim2.new(1, 0, 0.25, 0), Position = UDim2.fromScale(0, 0.68), Text = "MOUNTAIN RIVER PARK" })
	local picnic = CFrame.new(MEADOW)
	part({ Name = "PicnicTop", Size = Vector3.new(10, 0.8, 4), CFrame = picnic * CFrame.new(0, 3, 0), Color = WOOD, Material = Enum.Material.Wood })
	for _, sz in { -3.4, 3.4 } do
		bench(picnic * CFrame.new(0, 0, sz) * CFrame.Angles(0, sz > 0 and 0 or math.pi, 0), WOOD_LIGHT)
	end

	-- ===== West: campsite, hut, waterfall =====
	local camp = Vector3.new(-124, 0, 100)
	tent(camp + Vector3.new(-10, 0, -4), Color3.fromRGB(255, 140, 60))
	tent(camp + Vector3.new(-8, 0, 10), Color3.fromRGB(80, 170, 255))
	campfire(camp + Vector3.new(4, 0, 4))
	hut(Vector3.new(-124, 0, -86))
	waterfall(Vector3.new(-166, 0, riverZ(-166)))
	-- waterfall lookout spot with a bench and a fence
	local view = Vector3.new(-134, 0, 4)
	bench(CFrame.lookAt(view, Vector3.new(-166, 0, riverZ(-166))) * CFrame.Angles(0, math.pi, 0) * CFrame.new(0, 0, 0))
	fence({ Vector3.new(-144, 0, -2), Vector3.new(-138, 0, -6), Vector3.new(-130, 0, -8), Vector3.new(-122, 0, -8) })

	-- ===== East: the dock =====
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
	bench(CFrame.lookAt(dockEnd + Vector3.new(0, 0.7, 2.5), dockEnd + Vector3.new(0, 0.7, -10)) * CFrame.Angles(0, math.pi, 0))
	-- a little rowboat tied up by the dock
	local boat = CFrame.new(dockEnd + Vector3.new(-6.5, -1.2, 2))
	part({ Name = "Boat", Size = Vector3.new(4, 0.6, 8), CFrame = boat, Color = Color3.fromRGB(230, 90, 70) })
	for _, sx in { -1.9, 1.9 } do
		part({ Name = "BoatSide", Size = Vector3.new(0.4, 1.4, 8), CFrame = boat * CFrame.new(sx, 0.7, 0), Color = WHITE })
	end
	part({ Name = "BoatSeat", Size = Vector3.new(3.4, 0.4, 1.2), CFrame = boat * CFrame.new(0, 0.9, 0), Color = WOOD, Material = Enum.Material.Wood })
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
		{ PLAZA.X, PLAZA.Z, 34 }, { 0, 112, 14 }, { -16, 118, 8 },
		{ -56, 104, 13 }, { -30, 104, 13 }, { 30, 104, 13 }, { 58, 104, 15 },
		{ -48, 9, 36 }, { -110, 70, 11 }, { 154, 72, 11 }, { -48, -28, 11 },
		{ MEADOW.X, MEADOW.Z, 12 }, { 0, -128, 26 }, { -124, 100, 22 },
		{ -124, -86, 16 }, { -166, riverZ(-166), 24 }, { -134, 4, 10 }, { 85, 18, 14 },
	}
	for i = 1, 5 do
		table.insert(keepClear, { 32 + (i - 1) * 24, 72, 22 })
	end
	for i = 1, 3 do
		table.insert(keepClear, { -38 - (i - 1) * 23, 72, 24 })
	end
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

	-- keep the matchmaking tables' signs up to date, and the animated chair skins moving
	task.spawn(function()
		while true do
			pcall(updateStations, hooks)
			task.wait(1)
		end
	end)
	task.spawn(function()
		while true do
			pcall(animateChairs, os.clock())
			task.wait(0.1)
		end
	end)
	task.spawn(function()
		while true do
			pcall(moveChairParts, os.clock())
			task.wait()
		end
	end)
end

return Lobby
