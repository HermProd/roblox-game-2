-- Daily Puzzle streak reminders (Roblox "experience notifications"), following Roblox's rules: personal,
-- something you can act on, at most one a day. When a player with a Daily streak leaves, we note the
-- time their streak would be in danger; a few hours before it would break, whichever server is running
-- sends them: "Your 5-day Daily Puzzle streak ends soon! Solve today's puzzle to keep it going."
-- Coming back before then cancels it.
--
-- Roblox only delivers to players 13+ who turned notifications on (the client asks them after they
-- solve a Daily, see Rewards/Game). Needs setup in Studio + Creator Dashboard (see README):
--   1. Creator Dashboard > your game > Engagement > Notifications > Create a Notification String:
--        Your {streak}-day Daily Puzzle streak ends soon! Solve today's puzzle to keep it going.
--      then ... > Copy Asset ID, and paste it into Config.Notifications.StreakMessageId.
--   2. Studio: Toolbox > Creator Store > Models > Packages > "Open Cloud", put the OpenCloud model in
--      ServerScriptService (next to Server, not inside it).
-- Until both are done this does nothing (and never errors). The game also needs 100+ visits.
local MemoryStoreService = game:GetService("MemoryStoreService")
local ServerScriptService = game:GetService("ServerScriptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local PlayerData = require(script.Parent.PlayerData)

local Reminders = {}

local DAY = 86400
local KEEP = 3 * DAY -- (a reminder nobody sent is dropped after this long)

local map = nil
pcall(function()
	map = MemoryStoreService:GetSortedMap("MW_StreakReminders_v1")
end)

local function messageId()
	local id = Config.Notifications and Config.Notifications.StreakMessageId
	return type(id) == "string" and id ~= "" and id or nil
end

local sender = nil
local warned = false
local function getSender()
	if sender then
		return sender
	end
	local package = ServerScriptService:FindFirstChild("OpenCloud")
	local module = package and package:FindFirstChild("V2") and package.V2:FindFirstChild("UserNotification")
	if module then
		local ok, result = pcall(require, module)
		if ok then
			sender = result
		end
	end
	if not sender and not warned then
		warned = true
		warn("[Middle Word] Streak reminders are off: add the Open Cloud package to ServerScriptService (see Reminders.luau).")
	end
	return sender
end

-- When to remind someone (or nil): a few hours before their best Daily streak would break
function Reminders.When(data, now)
	local today = now // DAY
	local best, solvedToday = 0, false
	for _, record in { data.Daily, data.DailyHard } do
		if record.LastDay >= today - 1 and record.Streak > best then
			best = record.Streak
			solvedToday = record.LastDay == today
		end
	end
	if best < Config.Notifications.MinStreak then
		return nil
	end
	local hoursBefore = Config.Notifications.HoursBeforeReset * 3600
	-- solved today: the streak needs tomorrow's puzzle; otherwise it needs today's
	local deadline = (solvedToday and today + 2 or today + 1) * DAY
	local sendAt = math.max(deadline - hoursBefore, now + 3600) -- (never within an hour of leaving)
	if sendAt >= deadline then
		return nil -- (too late to help)
	end
	-- not right after they played: earliest the next UTC day if they already solved today
	if solvedToday then
		sendAt = math.max(sendAt, (today + 1) * DAY + 3600)
	end
	return sendAt, best
end

-- A player left: remember when to remind them
function Reminders.PlayerLeft(player)
	local data = PlayerData.Get(player)
	if not map or not data or not messageId() then
		return
	end
	local sendAt, streak = Reminders.When(data, os.time())
	if not sendAt then
		return
	end
	pcall(function()
		map:SetAsync(tostring(player.UserId), { Streak = streak }, KEEP, sendAt)
	end)
end

-- They're back: no reminder needed
function Reminders.PlayerJoined(player)
	if map then
		pcall(function()
			map:RemoveAsync(tostring(player.UserId))
		end)
	end
end

local function send(userId, streak)
	local oc = getSender()
	if not oc then
		return
	end
	local ok, result = pcall(oc.createUserNotification, userId, {
		payload = {
			messageId = messageId(),
			type = "MOMENT",
			parameters = { streak = { stringValue = tostring(streak) } },
			joinExperience = { launchData = "StreakReminder" },
			analyticsData = { category = "StreakReminder" },
		},
	})
	if not ok or (result and result.statusCode ~= 200) then
		warn("[Middle Word] Streak reminder not sent:", ok and result and result.statusCode or result)
	end
end

-- Every minute: send the reminders that are due (each one is claimed first, so two servers never both send it)
local function sendDue()
	if not map or not messageId() then
		return
	end
	local now = os.time()
	local ok, due = pcall(function()
		return map:GetRangeAsync(Enum.SortDirection.Ascending, 20, nil, { sortKey = now })
	end)
	if not ok or not due then
		return
	end
	for _, item in due do
		local token = game.JobId .. ":" .. Random.new():NextInteger(1, 1e9)
		local claimOk, value = pcall(function()
			return map:UpdateAsync(item.key, function(old, sortKey)
				if type(old) ~= "table" or old.Claimed then
					return nil -- (another server got it)
				end
				old.Claimed = token
				return old, sortKey
			end, 300)
		end)
		if claimOk and type(value) == "table" and value.Claimed == token then
			local userId = tonumber(item.key)
			if userId then
				send(userId, item.value.Streak or 1)
			end
			pcall(function()
				map:RemoveAsync(item.key)
			end)
		end
	end
end

function Reminders.Start()
	task.spawn(function()
		while true do
			task.wait(60)
			pcall(sendDue)
		end
	end)
end

return Reminders
