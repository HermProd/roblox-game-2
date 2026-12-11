-- Background music: loops forever, a bit quieter during a puzzle. The 🔊 button (top right) turns it on/off.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local UI = require(script.Parent.UI)
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local C = UI.Colors

local Music = {}
local muted, inGame = false, false

local sound = Instance.new("Sound")
sound.Name = "MW_Music"
sound.SoundId = Config.Music
sound.Looped = true
sound.Volume = Config.MusicVolume
sound.Parent = SoundService

local function targetVolume()
	if muted then
		return 0
	end
	return inGame and Config.MusicVolumeInGame or Config.MusicVolume
end
local function update()
	UI.Tween(sound, 0.8, { Volume = targetVolume() })
end

local button
button = UI.Button({ Name = "MusicButton", Text = "🔊", Color = C.Purple, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 64), Size = UDim2.fromOffset(54, 54), ZIndex = 25, Parent = UI.Root }, function()
	muted = not muted
	button.Text = muted and "🔇" or "🔊"
	button.BackgroundColor3 = muted and C.Grey or C.Purple
	update()
end)

function Music.SetInGame(value)
	inGame = value
	update()
end

sound:Play()
return Music
