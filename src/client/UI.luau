-- Small helpers for building the screens: colors, rounded panels, chunky buttons, tweens.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local SoundService = game:GetService("SoundService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UI = {}

UI.Colors = {
	Ink = Color3.fromRGB(35, 30, 55),
	Panel = Color3.fromRGB(250, 247, 240),
	PanelDark = Color3.fromRGB(230, 224, 212),
	Blue = Color3.fromRGB(60, 140, 255),
	Green = Color3.fromRGB(70, 200, 100),
	Red = Color3.fromRGB(240, 80, 80),
	Gold = Color3.fromRGB(255, 200, 50),
	Purple = Color3.fromRGB(150, 90, 240),
	Orange = Color3.fromRGB(255, 150, 50),
	Grey = Color3.fromRGB(150, 150, 165),
	White = Color3.new(1, 1, 1),
}
local C = UI.Colors

UI.Font = Enum.Font.FredokaOne

local player = Players.LocalPlayer
UI.Root = Instance.new("ScreenGui")
UI.Root.Name = "MiddleWordUI"
UI.Root.ResetOnSpawn = false
UI.Root.IgnoreGuiInset = true
UI.Root.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
UI.Root.Parent = player:WaitForChild("PlayerGui")

-- Scale everything a bit down on small screens (phones) and up on big ones (TVs)
local scale = Instance.new("UIScale")
scale.Parent = UI.Root
local function rescale()
	local size = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
	scale.Scale = math.clamp(math.min(size.X / 1280, size.Y / 720) * 1.05, 0.55, 1.4)
end
rescale()
workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)

function UI.IsGamepad()
	return UserInputService:GetLastInputType().Name:find("Gamepad") ~= nil
end
function UI.IsTouch()
	return UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
end

function UI.Make(className, props, children)
	local inst = Instance.new(className)
	for key, value in props or {} do
		if key ~= "Parent" then
			inst[key] = value
		end
	end
	for _, child in children or {} do
		child.Parent = inst
	end
	if props and props.Parent then
		inst.Parent = props.Parent
	end
	return inst
end

function UI.Corner(parent, radius)
	return UI.Make("UICorner", { CornerRadius = UDim.new(0, radius or 12), Parent = parent })
end

function UI.Stroke(parent, thickness, color)
	return UI.Make("UIStroke", {
		Thickness = thickness or 3,
		Color = color or C.Ink,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = parent,
	})
end

function UI.TextStroke(label, thickness)
	return UI.Make("UIStroke", { Thickness = thickness or 2, Color = C.Ink, Parent = label })
end

function UI.Tween(inst, time, props, style, direction)
	local tween = TweenService:Create(inst, TweenInfo.new(time, style or Enum.EasingStyle.Quad, direction or Enum.EasingDirection.Out), props)
	tween:Play()
	return tween
end

function UI.Panel(props)
	local frame = UI.Make("Frame", {
		BackgroundColor3 = C.Panel,
		BorderSizePixel = 0,
	})
	for key, value in props do
		frame[key] = value
	end
	UI.Corner(frame, 16)
	UI.Stroke(frame, 4)
	return frame
end

function UI.Label(props)
	local label = UI.Make("TextLabel", {
		BackgroundTransparency = 1,
		Font = UI.Font,
		TextColor3 = C.Ink,
		TextScaled = true,
	})
	for key, value in props do
		label[key] = value
	end
	return label
end

-- A chunky button that squishes when pressed. Works with mouse, touch and controller.
-- Plays one of Config.GameSounds (only on this player's device). pitch = extra pitch change (optional).
local soundObjects = {}
function UI.Sound(name, pitch)
	local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
	local info = Config.GameSounds and Config.GameSounds[name]
	if not info then
		return
	end
	local sound = soundObjects[name]
	if not sound then
		sound = Instance.new("Sound")
		sound.Name = "MW_Sfx_" .. name
		sound.SoundId = info.Id
		sound.Volume = info.Volume or 0.5
		sound.Parent = SoundService
		soundObjects[name] = sound
	end
	sound.PlaybackSpeed = (info.Pitch or 1) * (pitch or 1)
	pcall(SoundService.PlayLocalSound, SoundService, sound)
end

function UI.Button(props, onClick)
	local color = props.Color or C.Blue
	props.Color = nil
	local button = UI.Make("TextButton", {
		BackgroundColor3 = color,
		AutoButtonColor = false,
		Font = UI.Font,
		TextColor3 = C.White,
		TextScaled = true,
		Selectable = true,
		BorderSizePixel = 0,
	})
	for key, value in props do
		button[key] = value
	end
	UI.Corner(button, 12)
	UI.Stroke(button, 3)
	UI.TextStroke(button, 2)
	UI.Make("UIPadding", {
		PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8),
		PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6),
		Parent = button,
	})
	local s = UI.Make("UIScale", { Parent = button })
	button.MouseEnter:Connect(function()
		UI.Tween(s, 0.12, { Scale = 1.05 })
	end)
	button.MouseLeave:Connect(function()
		UI.Tween(s, 0.12, { Scale = 1 })
	end)
	button.SelectionGained:Connect(function()
		UI.Tween(s, 0.12, { Scale = 1.07 })
	end)
	button.SelectionLost:Connect(function()
		UI.Tween(s, 0.12, { Scale = 1 })
	end)
	button.Activated:Connect(function()
		UI.Sound("Click")
		s.Scale = 0.9
		UI.Tween(s, 0.25, { Scale = 1 }, Enum.EasingStyle.Back)
		if onClick then
			onClick()
		end
	end)
	return button
end

-- Pops a frame in (scale from small, with a little bounce)
function UI.PopIn(frame)
	local s = frame:FindFirstChildOfClass("UIScale") or UI.Make("UIScale", { Parent = frame })
	s.Scale = 0.6
	frame.Visible = true
	UI.Tween(s, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
end

function UI.Shake(frame)
	local start = frame.Position
	task.spawn(function()
		for i = 1, 6 do
			frame.Position = start + UDim2.fromOffset((i % 2 == 0 and -1 or 1) * (12 - i * 2), 0)
			task.wait(0.03)
		end
		frame.Position = start
	end)
end

-- Point the controller at a button (so Xbox players can just press A)
function UI.Select(object)
	if UI.IsGamepad() and object and object.Visible then
		GuiService.SelectedObject = object
	end
end

function UI.Deselect()
	GuiService.SelectedObject = nil
end

function UI.FormatTime(seconds)
	seconds = math.max(0, math.floor(seconds))
	return string.format("%d:%02d", seconds // 60, seconds % 60)
end

return UI
