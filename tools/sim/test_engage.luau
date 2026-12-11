-- Daily quests, the weekly Wins board (+ prizes), streak reminders and sound effects
local got = {}
local toasts = {}
CLIENT_EVENTS = setmetatable({}, { __index = function(_, name) return function(player, ...)
	got[name .. ":" .. player.Name] = table.pack(...)
	if name == "Toast" then table.insert(toasts, (...)) end
end end })
SIDE = "server"
SIM.runScript("src/server/Main.server.luau")
SIM.advance(1)
local Server = game:GetService("ServerScriptService").Server
local Match = SIM.req(Server.Match)
local Matchmaking = SIM.req(Server.Matchmaking)
local PlayerData = SIM.req(Server.PlayerData)
local Quests = SIM.req(Server.Quests)
local Leaderboards = SIM.req(Server.Leaderboards)
local Reminders = SIM.req(Server.Reminders)
local Dictionary = SIM.req(Server.Dictionary)
local Config = SIM.req(game:GetService("ReplicatedStorage").Shared.Config)
local Request = game:GetService("ReplicatedStorage").Remotes.Request

local p1 = SIM.newPlayer(101, "Jace")
SIM.Players.PlayerAdded:Fire(p1)
SIM.advance(2)
local data = PlayerData.Get(p1)

-- ===== quests =====
local profile = got["Profile:Jace"][1]
assert(profile.Quests and #profile.Quests == 3, "no quests in the profile")
assert(profile.QuestsReset and profile.QuestsReset > 0 and profile.QuestsReset <= 86400)
local ids = {}
for _, e in data.Quests.List do ids[e.Id] = true end
local n = 0 for _ in ids do n += 1 end
assert(n == 3, "quests should be 3 different ones")
-- same quests after rejoining (same day)
local again = table.clone(data.Quests.List)
data.Quests = { Day = -1, List = {} }
Quests.Ensure(p1, data)
for i, e in data.Quests.List do assert(e.Id == again[i].Id, "quests changed on the same day") end
print("quests:", data.Quests.List[1].Id, data.Quests.List[2].Id, data.Quests.List[3].Id)
-- force a known set so we can play them
data.Quests.List = { { Id = "SolvePractice", Progress = 0, Claimed = false }, { Id = "PlayOnline", Progress = 0, Claimed = false }, { Id = "FewGuesses", Progress = 0, Claimed = false } }
local r = Request.OnServerInvoke(p1, "ClaimQuest", 1)
assert(not r.Ok, "claimed an unfinished quest")
for _ = 1, 3 do
	assert(Request.OnServerInvoke(p1, "Practice", "Easy").Ok)
	SIM.advance(0.5)
	local m = Match.Of(p1)
	Request.OnServerInvoke(p1, "Guess", Dictionary.WordAt(m.Puzzle.Answer))
	SIM.advance(1)
end
print("practice quest:", data.Quests.List[1].Progress, "few guesses:", data.Quests.List[3].Progress)
assert(data.Quests.List[1].Progress == 3 and data.Quests.List[3].Progress == 1)
local questToast = false
for _, t in toasts do if t:find("Quest done") then questToast = true end end
assert(questToast, "no quest-done message")
local coins = data.Coins
r = Request.OnServerInvoke(p1, "ClaimQuest", 1)
assert(r.Ok and data.Coins == coins + 40, "claim didn't pay")
r = Request.OnServerInvoke(p1, "ClaimQuest", 1)
assert(not r.Ok, "claimed twice")
r = Request.OnServerInvoke(p1, "ClaimQuest", "1; drop")
assert(not r.Ok)
r = Request.OnServerInvoke(p1, "ClaimQuest", 99)
assert(not r.Ok)
print("claim ok, double claim blocked")

-- ===== bot win: quests count it, weekly board doesn't =====
assert(Matchmaking.Join(p1, "Duel", "Easy", 2, 1))
SIM.advance(26)
local bm = Match.Of(p1)
assert(bm and bm.VsBot)
Request.OnServerInvoke(p1, "Guess", Dictionary.WordAt(bm.Puzzle.Answer))
SIM.advance(15)
assert(data.Quests.List[2].Progress == 1, "online quest didn't count the bot match")
SIM.advance(65) -- (leaderboard flush)
local weekStore = game:GetService("DataStoreService"):GetOrderedDataStore("MW_Weekly_v1_" .. Leaderboards.Week())
assert(weekStore.__data["101"] == nil, "bot win counted on the weekly board")

-- ===== real win counts on the weekly board =====
local p2 = SIM.newPlayer(202, "Sam")
SIM.Players.PlayerAdded:Fire(p2)
SIM.advance(2)
assert(Matchmaking.Join(p1, "Duel", "Hard", 5, 1))
assert(Matchmaking.Join(p2, "Duel", "Hard", 5, 2))
SIM.advance(7)
local rm = Match.Of(p1)
assert(rm and not rm.VsBot)
Request.OnServerInvoke(p1, "Guess", Dictionary.WordAt(rm.Puzzle.Answer))
SIM.advance(1)
Request.OnServerInvoke(p2, "GiveUp")
SIM.advance(15)
SIM.advance(65)
print("weekly wins:", weekStore.__data["101"])
assert(weekStore.__data["101"] == 1, "real win not on the weekly board")
print("weekly reset in (h):", Leaderboards.WeekLeft() // 3600)
assert(Leaderboards.WeekLeft() > 0 and Leaderboards.WeekLeft() <= 7 * 86400)
-- weeks start on Monday: 1 Jan 2024 00:00 UTC was a Monday
assert(Leaderboards.Week(1704067200) == Leaderboards.Week(1704067200 - 1) + 1, "week doesn't start on Monday")

-- ===== last week's top 3 get prizes once =====
local lastWeek = game:GetService("DataStoreService"):GetOrderedDataStore("MW_Weekly_v1_" .. (Leaderboards.Week() - 1))
lastWeek:SetAsync("303", 9)
lastWeek:SetAsync("404", 5)
SIM.advance(610) -- (the server re-checks last week's board every 10 minutes)
local p3 = SIM.newPlayer(303, "Top")
SIM.Players.PlayerAdded:Fire(p3)
SIM.advance(2)
local d3 = PlayerData.Get(p3)
print("1st place coins:", d3.Coins, "announce:", got["Announce:Top"] and got["Announce:Top"][1])
assert(d3.Coins == Config.StartingCoins + Config.WeeklyPrizes[1], "no weekly prize")
assert(d3.WeeklyPrize == Leaderboards.Week() - 1)
-- rejoin: no second prize
SIM.Players.PlayerRemoving:Fire(p3)
p3.Parent = nil
SIM.advance(2)

-- ===== streak reminders =====
local DAY = 86400
local now = fakeOs.time()
local today = now // DAY
local fake = { Daily = { LastDay = today, Streak = 4 }, DailyHard = { LastDay = -1, Streak = 0 } }
local at, streak = Reminders.When(fake, now)
print("solved today -> remind at day+", (at // DAY) - today, "hour", (at % DAY) // 3600, "streak", streak)
assert(at and streak == 4 and at // DAY == today + 1 and at < (today + 2) * DAY)
fake.Daily = { LastDay = today - 1, Streak = 4 }
at = Reminders.When(fake, today * DAY + 3600)
assert(at and at // DAY == today and at > today * DAY + 3600, "not solved yet today: should remind later today")
assert(Reminders.When(fake, (today + 1) * DAY - 1800) == nil, "too late: shouldn't remind")
fake.Daily = { LastDay = today, Streak = 1 }
assert(Reminders.When(fake, now) == nil, "1-day streak shouldn't remind")
-- end to end with a fake Open Cloud package
Config.Notifications.StreakMessageId = "test-message-id"
local sent = {}
local oc = new("Folder", "OpenCloud")
oc.Parent = game:GetService("ServerScriptService")
local v2 = new("Folder", "V2")
v2.Parent = oc
local un = new("ModuleScript", "UserNotification")
un.Parent = v2
un.__src = true
un.__path = "fake/UserNotification"
SOURCES["fake/UserNotification"] = "local M = { Sent = {} } function M.createUserNotification(id, n) table.insert(M.Sent, { id, n }) return { statusCode = 200 } end return M"
local SENT_NOTES = SIM.req(un).Sent
data.Daily = { LastDay = today, Streak = 6, Best = 3, Wins = 6 }
SIM.Players.PlayerRemoving:Fire(p1)
p1.Parent = nil
SIM.advance(1)
local map = game:GetService("MemoryStoreService"):GetSortedMap("MW_StreakReminders_v1")
assert(map.__items["101"], "no reminder saved when leaving")
SIM.advance(120)
assert(#SENT_NOTES == 0, "sent too early")
-- jump to the next day
SIM.advance((map.__items["101"].sortKey - fakeOs.time()) + 70)
if #SENT_NOTES == 0 then
	print("item:", map.__items["101"], map.__items["101"] and map.__items["101"].sortKey, fakeOs.time())
	for _, l in SIM.LOG do if l:find("WARN") then print(l) end end
	print("pcall req:", pcall(SIM.req, un))
	print("range:", #map:GetRangeAsync(Enum.SortDirection.Ascending, 20, nil, { sortKey = fakeOs.time() }))
end
assert(#SENT_NOTES == 1, "reminder not sent")
local note = SENT_NOTES[1]
print("sent to", note[1], "streak", note[2].payload.parameters.streak.stringValue, "msg", note[2].payload.messageId)
assert(note[1] == 101 and note[2].payload.parameters.streak.stringValue == "6" and note[2].payload.type == "MOMENT")
assert(map.__items["101"] == nil, "reminder not removed after sending")
SIM.advance(120)
assert(#SENT_NOTES == 1, "sent twice")
-- coming back cancels
map:SetAsync("202", { Streak = 3 }, 100, fakeOs.time() + 5000)
SIM.Players.PlayerAdded:Fire(SIM.newPlayer(202, "Sam2"))
SIM.advance(1)
assert(map.__items["202"] == nil, "rejoining didn't cancel the reminder")
print("reminders ok")
print("errors:", ERRORS or 0)
