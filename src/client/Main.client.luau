-- Starts everything on the player's side.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local folder = script.Parent
require(folder:WaitForChild("UI"))
require(folder:WaitForChild("Notify"))
require(folder:WaitForChild("Shop"))
require(folder:WaitForChild("Menus"))
require(folder:WaitForChild("Game"))
require(folder:WaitForChild("ChairSkins"))

print(Config.GameName .. ": client started")
