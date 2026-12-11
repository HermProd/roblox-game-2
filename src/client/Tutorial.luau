-- First-time tutorial: a glowing trail from you to the Daily Puzzle booth, a bouncing arrow over it
-- and a banner telling you what to do. Only for brand-new players (the server saves when it's done:
-- starting a Daily Puzzle, or pressing SKIP). Waits until the Daily Rewards window is closed.
local Players = game:GetService("Players")

local UI = require(script.Parent.UI)
local Net = require(script.Parent.Net)
local Rewards = require(script.Parent.Rewards)
local C = UI.Colors

local Tutorial = {}
local player = Players.LocalPlayer
local GOLD = Color3.fromRGB(255, 210, 60)

local banner = UI.Make("Frame", {
	Name = "TutorialBanner",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 70),
	Size = UDim2.fromOffset(640, 96),
	BackgroundColor3 = Color3.fromRGB(44, 28, 78),
	Visible = false,
	ZIndex = 20,
	Parent = UI.Root,
})
UI.Corner(banner, 16)
UI.Stroke(banner, 5, Color3.fromRGB(20, 14, 35))
local wave = UI.Label({ Text = "👋", Position = UDim2.fromOffset(10, 14), Size = UDim2.fromOffset(66, 66), ZIndex = 21, Parent = banner })
local bannerTitle = UI.Label({ Text = "WELCOME TO MIDDLE WORD!", Position = UDim2.fromOffset(84, 8), Size = UDim2.new(1, -200, 0, 36), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = GOLD, ZIndex = 21, Parent = banner })
UI.TextStroke(bannerTitle, 2)
local bannerText = UI.Label({ Text = "", Position = UDim2.fromOffset(84, 46), Size = UDim2.new(1, -200, 0, 42), TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = C.White, Font = Enum.Font.GothamBold, ZIndex = 21, Parent = banner })
UI.Button({ Name = "SkipTutorial", Text = "SKIP", Color = C.Grey, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, 0), Size = UDim2.fromOffset(96, 50), ZIndex = 21, Parent = banner }, function()
	Net.Ask("SkipTutorial")
	Tutorial.Stop()
end)

local running, inGame, ready = false, false, false
local beam, myAttachment, arrow = nil, nil, nil

local function target()
	local part = workspace:FindFirstChild("TutorialTarget")
	return part, part and part:FindFirstChild("Target")
end

-- the glowing trail from your character to the booth
local function attachBeam()
	if beam then
		beam:Destroy()
		beam = nil
	end
	if myAttachment then
		myAttachment:Destroy()
		myAttachment = nil
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local _, goal = target()
	if not root or not goal then
		return
	end
	myAttachment = Instance.new("Attachment")
	myAttachment.Name = "TutorialFrom"
	myAttachment.Position = Vector3.new(0, -2, 0)
	myAttachment.Parent = root
	beam = Instance.new("Beam")
	beam.Name = "TutorialBeam"
	beam.Attachment0, beam.Attachment1 = myAttachment, goal
	beam.Color = ColorSequence.new(GOLD, Color3.fromRGB(255, 255, 255))
	beam.Transparency = NumberSequence.new(0.1, 0.4)
	beam.LightEmission = 1
	beam.FaceCamera = true
	beam.Width0, beam.Width1 = 0.8, 1.6
	beam.Segments = 20
	beam.CurveSize0, beam.CurveSize1 = 4, -4
	beam.Parent = root
end

-- the bouncing arrow over the booth
local function makeArrow()
	local part = target()
	if not part or arrow then
		return
	end
	arrow = Instance.new("BillboardGui")
	arrow.Name = "TutorialArrow"
	arrow.AlwaysOnTop = true
	arrow.Size = UDim2.fromOffset(220, 150)
	arrow.StudsOffset = Vector3.new(0, 9, 0)
	arrow.Adornee = part
	local label = UI.Label({ Text = "DAILY PUZZLE", Size = UDim2.new(1, 0, 0, 40), TextColor3 = GOLD, Parent = arrow })
	UI.TextStroke(label, 3)
	local down = UI.Label({ Name = "Down", Text = "⬇", Position = UDim2.fromOffset(60, 40), Size = UDim2.fromOffset(100, 100), TextColor3 = GOLD, Parent = arrow })
	UI.TextStroke(down, 3)
	arrow.Parent = player:WaitForChild("PlayerGui")
end

local function setVisible(on)
	banner.Visible = on
	if beam then
		beam.Enabled = on
	end
	if arrow then
		arrow.Enabled = on
	end
end

function Tutorial.Stop()
	running = false
	banner.Visible = false
	for _, thing in { beam, myAttachment, arrow } do
		if thing then
			thing:Destroy()
		end
	end
	beam, myAttachment, arrow = nil, nil, nil
end

local function begin()
	if running then
		return
	end
	running = true
	bannerText.Text = "Follow the glowing trail to the DAILY PUZZLE booth and press Play!"
	attachBeam()
	makeArrow()
	setVisible(not inGame)
	UI.PopIn(banner)
	banner.Visible = not inGame
	-- update the hint as you get close, bounce the arrow and the wave
	task.spawn(function()
		while running do
			local t = os.clock()
			wave.Rotation = math.sin(t * 6) * 18
			if arrow then
				local down = arrow:FindFirstChild("Down")
				if down then
					down.Position = UDim2.fromOffset(60, 40 + math.abs(math.sin(t * 4)) * 14)
				end
			end
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			local part = target()
			if root and part then
				local ok, near = pcall(function()
					return (root.Position - part.Position).Magnitude < 14
				end)
				near = ok and near
				bannerText.Text = near and "Walk up to a window (EASY or HARD) and press Play  ·  E on keyboard, X on controller"
					or "Follow the glowing trail to the DAILY PUZZLE booth and press Play!"
				if not beam or beam.Parent ~= root then
					attachBeam()
					if beam then
						beam.Enabled = not inGame
					end
				end
			end
			task.wait(0.05)
		end
	end)
end

function Tutorial.SetInGame(value)
	inGame = value
	if running then
		setVisible(not value)
	end
end

local function check(p)
	if not p then
		return
	end
	if p.TutorialDone then
		if running then
			Tutorial.Stop()
		end
		return
	end
	if running or not ready then
		return
	end
	-- wait for the Daily Rewards window to close first
	if Rewards.IsOpen() then
		return
	end
	task.delay(0.5, function()
		if Net.Data and not Net.Data.TutorialDone and not Rewards.IsOpen() then
			begin()
		end
	end)
end

function Tutorial.Start()
	Net.ProfileChanged.Event:Connect(check)
	Rewards.Closed.Event:Connect(function()
		check(Net.Data)
	end)
	-- (if the Daily Rewards window is about to pop up, wait for it: it opens 1.5s after joining)
	task.delay(2.2, function()
		ready = true
		check(Net.Data)
	end)
end

return Tutorial
