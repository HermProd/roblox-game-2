-- Gives a part's top the big blocky stud look (floors, platforms, walls).
-- With Config.StudTexture set to the uploaded assets/StudTile.png image id, the top gets that
-- texture; without it, the part falls back to Roblox's small built-in studs.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)

local function textureId()
	local id = Config.StudTexture
	if type(id) == "number" and id > 0 then
		return "rbxassetid://" .. id
	elseif type(id) == "string" and id ~= "" then
		return if id:match("^%d+$") then "rbxassetid://" .. id else id
	end
	return nil
end

local SIDES = { "Top", "Front", "Back", "Left", "Right" }

-- studsPerTile: how many studs wide one bump is (default: Config.StudSize).
-- allSides: studs on the sides too (canyon walls), not just the top.
return function(part: BasePart, studsPerTile: number?, allSides: boolean?)
	local faces = allSides and SIDES or { "Top" }
	if Config.UseStuds == false then
		for _, face in faces do
			part[face .. "Surface"] = Enum.SurfaceType.Smooth
		end
		return
	end
	local id = textureId()
	for _, face in faces do
		part[face .. "Surface"] = if id then Enum.SurfaceType.Smooth else Enum.SurfaceType.Studs
	end
	for _, old in part:GetChildren() do
		if old.Name == "StudTexture" then
			old:Destroy()
		end
	end
	if not id then
		return
	end
	for _, face in faces do
		local texture = Instance.new("Texture")
		texture.Name = "StudTexture"
		texture.Texture = id
		texture.Face = Enum.NormalId[face]
		texture.StudsPerTileU = studsPerTile or Config.StudSize or 4
		texture.StudsPerTileV = studsPerTile or Config.StudSize or 4
		texture.Parent = part
	end
end
