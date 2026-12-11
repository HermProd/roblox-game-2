-- The fancy chair skins, built and animated on each player's own device.
-- The server only says which skin a table chair is showing (the seat's "Skin" attribute, plus its colors,
-- material and particle effects). Everything that moves (spinning rings, orbiting orbs, flapping wings,
-- halos, fading colors) is made and moved here, every frame, so it's perfectly smooth and costs no
-- network traffic. Chairs far from the camera aren't animated (saves work on phones).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Crates = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Crates"))

local ChairSkins = {}
local FAR = 160 -- studs: chairs further than this from the camera stay still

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
	holder.Name = "SkinModel"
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
	return holder
end


local chairs = {} -- [seat] = { Back, Legs, Skin, Deco, Movers, Model }

local function refreshSeat(seat)
	local info = chairs[seat]
	if not info then
		return
	end
	if info.Model then
		info.Model:Destroy()
		info.Model = nil
	end
	local skinId = seat:GetAttribute("Skin")
	local skin = skinId and Crates.Skins[skinId] or nil
	info.Skin = skin
	info.Model = buildModel(seat, info, skin)
end

local function track(seat)
	if chairs[seat] then
		return
	end
	local backRef = seat:WaitForChild("ChairBack", 10)
	if not backRef or chairs[seat] then
		return
	end
	local legsRef = seat:FindFirstChild("ChairLegs")
	chairs[seat] = { Back = backRef.Value, Legs = legsRef and legsRef.Value, Deco = {}, Movers = {} }
	seat:GetAttributeChangedSignal("Skin"):Connect(function()
		local ok, err = pcall(refreshSeat, seat)
		if not ok then
			warn("[Middle Word] chair skin:", err)
		end
	end)
	pcall(refreshSeat, seat)
end

local function isSkinSeat(d)
	return d:IsA("Seat") and d:GetAttribute("SkinSeat") == true
end

task.spawn(function()
	local lobby = workspace:WaitForChild("Lobby")
	for _, d in lobby:GetDescendants() do
		if isSkinSeat(d) then
			task.spawn(track, d)
		end
	end
	lobby.DescendantAdded:Connect(function(d)
		if isSkinSeat(d) then
			task.spawn(track, d)
		end
	end)
end)

-- every frame: move the moving pieces; fade the colors of animated skins (20 times a second is plenty)
local lastColors = 0
local function near(seat, cameraPosition)
	if not cameraPosition then
		return true
	end
	local ok, distance = pcall(function()
		return (seat.Position - cameraPosition).Magnitude
	end)
	return not ok or type(distance) ~= "number" or distance < FAR
end
local function step()
	local now = os.clock()
	local camera = workspace.CurrentCamera
	local cameraPosition = camera and camera.CFrame.Position
	local doColors = now - lastColors > 0.05
	if doColors then
		lastColors = now
	end
	for seat, info in chairs do
		local skin = info.Skin
		if skin and near(seat, cameraPosition) then
			for _, m in info.Movers do
				m.Part.CFrame = seat.CFrame * m.Move(now)
			end
			if doColors and skin.Cycle then
				seat.Color = Crates.ColorAt(skin, now)
				info.Back.Color = Crates.ColorAt(skin, now, 0.5)
				for _, d in info.Deco do
					if not d.Fixed then
						d.Part.Color = Crates.ColorAt(skin, now, d.Tint)
					end
				end
			end
		end
	end
end
RunService.RenderStepped:Connect(function()
	pcall(step)
end)

return ChairSkins
