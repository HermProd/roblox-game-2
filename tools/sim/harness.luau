-- Tiny fake Roblox, just enough to run MIDDLE WORD's scripts.
local SOURCES = SOURCES -- (filled in by build.py)
local LOG = {}
local function log(...) local t = table.pack(...) for i = 1, t.n do t[i] = tostring(t[i]) end table.insert(LOG, table.concat(t, " ")) end

-- ===== virtual time + scheduler =====
local now = 1000
local sleeping = {} -- { co, wake, args }
local function resume(co, ...)
	local ok, err = coroutine.resume(co, ...)
	if not ok then
		print("SCRIPT ERROR: " .. tostring(err))
		print(debug.traceback(co))
		ERRORS = (ERRORS or 0) + 1
	end
end
local task = {}
function task.spawn(f, ...)
	local co = type(f) == "thread" and f or coroutine.create(f)
	resume(co, ...)
	return co
end
function task.defer(f, ...)
	local co = coroutine.create(f)
	table.insert(sleeping, { co = co, wake = now, args = table.pack(...) })
	return co
end
function task.delay(t, f, ...)
	local co = coroutine.create(f)
	table.insert(sleeping, { co = co, wake = now + (t or 0), args = table.pack(...) })
	return co
end
function task.wait(t)
	t = t or 0.03
	local co = coroutine.running()
	table.insert(sleeping, { co = co, wake = now + t, args = table.pack(t) })
	return coroutine.yield()
end
local function advance(seconds)
	local target = now + seconds
	while true do
		table.sort(sleeping, function(a, b) return a.wake < b.wake end)
		local nextItem = sleeping[1]
		if not nextItem or nextItem.wake > target then break end
		table.remove(sleeping, 1)
		now = math.max(now, nextItem.wake)
		resume(nextItem.co, table.unpack(nextItem.args, 1, nextItem.args.n))
	end
	now = target
end
local fakeOs = setmetatable({ clock = function() return now end, time = function() return math.floor(1765400000 + now) end }, { __index = os })

-- ===== "Any": stands in for values we don't care about =====
local Any
local AnyMT = {}
AnyMT.__index = function() return Any end
AnyMT.__newindex = function() end
AnyMT.__call = function() return Any end
for _, m in { "__add", "__sub", "__mul", "__div", "__mod", "__pow", "__unm", "__idiv" } do AnyMT[m] = function() return Any end end
AnyMT.__concat = function(a, b) return tostring(a) .. tostring(b) end
AnyMT.__tostring = function() return "<any>" end
AnyMT.__len = function() return 0 end
AnyMT.__iter = function() return function() return nil end end
Any = setmetatable({}, AnyMT)

-- ===== Vector2/Vector3 (real numbers, used in math) =====
local function vecType(name, keys)
	local T = {}
	local MT = {}
	local function make(...) local v = { ... } local o = {} for i, k in keys do o[k] = v[i] or 0 end return setmetatable(o, MT) end
	MT.__index = function(_, k) if k == "Magnitude" then return 0 end if k == "Unit" then return make() end return Any end
	local function op(f) return function(a, b)
		if type(a) == "table" and getmetatable(a) ~= MT then return Any end
		if type(b) == "table" and getmetatable(b) ~= MT then return Any end
		local out = {}
		for i, k in keys do
			local x = type(a) == "number" and a or a[k]
			local y = type(b) == "number" and b or b[k]
			out[i] = f(x, y)
		end
		return make(table.unpack(out))
	end end
	MT.__add = op(function(x, y) return x + y end)
	MT.__sub = op(function(x, y) return x - y end)
	MT.__mul = op(function(x, y) return x * y end)
	MT.__div = op(function(x, y) return x / y end)
	MT.__unm = function(a) return op(function(x) return -x end)(a, 0) end
	MT.__tostring = function() return name end
	T.new = make
	T.zero = make()
	T.one = make(1, 1, 1)
	T.xAxis, T.yAxis, T.zAxis = make(1), make(0, 1), make(0, 0, 1)
	return T
end
local Vector3 = vecType("Vector3", { "X", "Y", "Z" })
local Vector2 = vecType("Vector2", { "X", "Y" })

-- ===== signals =====
local function Signal()
	local s = { handlers = {} }
	function s:Connect(f) table.insert(self.handlers, f) return { Disconnect = function() for i, h in self.handlers do if h == f then table.remove(self.handlers, i) end end end, Connected = true } end
	s.Once = s.Connect
	function s:Fire(...) for _, h in table.clone(self.handlers) do task.spawn(h, ...) end end
	function s:Wait() local co = coroutine.running() self:Connect(function(...) task.spawn(co, ...) end) return coroutine.yield() end
	return s
end

-- ===== Instances =====
local EVENTS = { PromptGamePassPurchaseFinished = true, PromptProductPurchaseFinished = true, PlayerAdded = true, PlayerRemoving = true, CharacterAdded = true, OnClientEvent = true, OnServerEvent = true, Triggered = true, Heartbeat = true, RenderStepped = true, Stepped = true, Activated = true, MouseButton1Click = true, MouseEnter = true, MouseLeave = true, SelectionGained = true, SelectionLost = true, FocusLost = true, Focused = true, Changed = true, Completed = true, Ended = true, InputBegan = true, InputEnded = true, Event = true, Touched = true, ChildAdded = true, Died = true, LastInputTypeChanged = true, PromptTriggered = true, AncestryChanged = true, DescendantAdded = true }
local DEFAULTS = { WalkSpeed = 16, JumpPower = 50, JumpHeight = 7.2, Text = "", Visible = true, Transparency = 0, TextTransparency = 0, BackgroundTransparency = 0, Value = 0, Enabled = true, Health = 100, MaxHealth = 100, DisplayDistanceType = 0, Sit = false, Scale = 1, Rotation = 0, UserId = 0, TextEditable = true }
local InstMT = {}
local methods = {}
local function new(class, name)
	local self = setmetatable({ __p = { ClassName = class, Name = name or class }, __c = {}, __a = {}, __s = {} }, InstMT)
	return self
end
InstMT.__index = function(self, k)
	local m = methods[k]
	if m then return m end
	local p = rawget(self, "__p")
	local v = p[k]
	if v ~= nil then return v end
	if EVENTS[k] then local s = self.__s[k] or Signal() self.__s[k] = s return s end
	for _, c in self.__c do if c.__p.Name == k then return c end end
	if DEFAULTS[k] ~= nil then return DEFAULTS[k] end
	if k == "Parent" then return nil end
	return Any
end
InstMT.__newindex = function(self, k, v)
	local p = self.__p
	if k == "Parent" then
		local old = p.Parent
		if old then for i, c in old.__c do if c == self then table.remove(old.__c, i) break end end end
		p.Parent = v
		if v then table.insert(v.__c, self) end
		return
	end
	p[k] = v
	local s = self.__s["prop:" .. k]
	if s then s:Fire() end
end
InstMT.__tostring = function(self) return self.__p.Name end
local ISA = { BasePart = { Part = true, SpawnLocation = true, Seat = true, MeshPart = true, WedgePart = true, TrussPart = true }, GuiObject = { Frame = true, TextLabel = true, TextButton = true, TextBox = true, ImageLabel = true, ImageButton = true, ScrollingFrame = true }, LuaSourceContainer = { ModuleScript = true } }
function methods:IsA(class) return self.__p.ClassName == class or (ISA[class] and ISA[class][self.__p.ClassName]) or false end
function methods:FindFirstChild(name, recursive)
	for _, c in self.__c do if c.__p.Name == name then return c end end
	if recursive then for _, c in self.__c do local f = c:FindFirstChild(name, true) if f then return f end end end
	return nil
end
function methods:WaitForChild(name)
	local c = self:FindFirstChild(name)
	if not c then error("WaitForChild would hang: " .. self.__p.Name .. "." .. name) end
	return c
end
function methods:FindFirstChildOfClass(class) for _, c in self.__c do if c.__p.ClassName == class then return c end end return nil end
methods.FindFirstChildWhichIsA = function(self, class) for _, c in self.__c do if c:IsA(class) then return c end end return nil end
function methods:GetChildren() return table.clone(self.__c) end
function methods:GetDescendants() local out = {} local function walk(i) for _, c in i.__c do table.insert(out, c) walk(c) end end walk(self) return out end
function methods:Destroy() self.Parent = nil end
function methods:ClearAllChildren() for _, c in table.clone(self.__c) do c.Parent = nil end end
function methods:Clone() local c = new(self.__p.ClassName, self.__p.Name) for k, v in self.__p do if k ~= "Parent" then c.__p[k] = v end end return c end
function methods:SetAttribute(k, v) self.__a[k] = v local s = self.__s["attr:" .. k] if s then s:Fire() end end
function methods:GetAttribute(k) return self.__a[k] end
function methods:GetAttributes() return table.clone(self.__a) end
function methods:GetAttributeChangedSignal(k) local s = self.__s["attr:" .. k] or Signal() self.__s["attr:" .. k] = s return s end
function methods:GetPropertyChangedSignal(k) local s = self.__s["prop:" .. k] or Signal() self.__s["prop:" .. k] = s return s end
function methods:PivotTo(cf) self.__p.Pivot = cf end
function methods:GetPivot() return self.__p.Pivot or Any end
function methods:GetBoundingBox() return Any, Vector3.new(4, 5, 2) end
function methods:FireClient(player, ...)
	log("FireClient", self.__p.Name, player.Name)
	local h = CLIENT_EVENTS and CLIENT_EVENTS[self.__p.Name]
	if h then h(player, ...) end
	if player == LOCAL_PLAYER then self.OnClientEvent:Fire(...) end
end
function methods:FireAllClients(...) log("FireAllClients", self.__p.Name) end
function methods:InvokeServer(...) return self.__p.OnServerInvoke(LOCAL_PLAYER, ...) end
function methods:Fire(...) self.Event:Fire(...) end
function methods:Play() end
function methods:Stop() end
function methods:CaptureFocus() end
function methods:ReleaseFocus() end
function methods:SendAsync(text) log("CHAT", text) end
function methods:MoveTo() end
function methods:LoadAnimation() return Any end
function methods:Emit() end

-- ===== the place =====
local game = new("DataModel", "Game")
local services = {}
local function service(name)
	if not services[name] then
		local s = new(name, name)
		s.Parent = game
		services[name] = s
	end
	return services[name]
end
function methods:GetService(name) return service(name) end
local workspace = service("Workspace")
local camera = new("Camera", "Camera")
camera.ViewportSize = Vector2.new(1280, 720)
workspace.CurrentCamera = camera
function workspace:Raycast() return nil end
local Players = service("Players")
local playerList = {}
function Players:GetPlayers() local out = {} for _, p in playerList do if p.Parent then table.insert(out, p) end end return out end
function Players:GetUserThumbnailAsync() return "rbxthumb://x", true end
function Players:CreateHumanoidModelFromUserId() local m = new("Model", "Statue") new("Humanoid").Parent = m return m end
function Players:GetNameFromUserIdAsync(id) return "User" .. id end
function Players:GetPlayerByUserId(id) for _, p in playerList do if p.UserId == id and p.Parent then return p end end return nil end
function Players:GetPlayerFromCharacter(char) for _, p in playerList do if p.Character == char and char ~= nil then return p end end return nil end
local DataStoreService = service("DataStoreService")
local stores = {}
local function makeStore(name)
	if stores[name] then return stores[name] end
	local data = {}
	local st = {}
	function st:GetAsync(k) return data[k] end
	function st:SetAsync(k, v) data[k] = v end
	function st:UpdateAsync(k, f) local v = f(data[k]) if v ~= nil then data[k] = v end return data[k] end
	function st:IncrementAsync(k, n) data[k] = (data[k] or 0) + n return data[k] end
	function st:GetSortedAsync(asc, size)
		local list = {}
		for k, v in data do table.insert(list, { key = k, value = v }) end
		table.sort(list, function(a, b) if asc then return a.value < b.value end return a.value > b.value end)
		return { GetCurrentPage = function() return list end, IsFinished = true }
	end
	st.__data = data
	stores[name] = st
	return st
end
function DataStoreService:GetDataStore(name) return makeStore(name) end
function DataStoreService:GetOrderedDataStore(name) return makeStore("O_" .. name) end
local MemoryStoreService = service("MemoryStoreService")
local sortedMaps = {}
function MemoryStoreService:GetSortedMap(name)
	if sortedMaps[name] then return sortedMaps[name] end
	local items = {} -- [key] = { value, sortKey }
	local m = { __items = items }
	function m:SetAsync(k, v, _, sortKey) items[k] = { value = v, sortKey = sortKey } return true end
	function m:GetAsync(k) local it = items[k] return it and it.value, it and it.sortKey end
	function m:RemoveAsync(k) items[k] = nil end
	function m:UpdateAsync(k, f)
		local it = items[k]
		local v, sk = f(it and it.value, it and it.sortKey)
		if v == nil then return it and it.value, it and it.sortKey end
		items[k] = { value = v, sortKey = sk }
		return v, sk
	end
	function m:GetRangeAsync(_, count, _, upper)
		local list = {}
		for k, it in items do
			if not upper or not upper.sortKey or (it.sortKey or 0) < upper.sortKey then
				table.insert(list, { key = k, value = it.value, sortKey = it.sortKey })
			end
		end
		table.sort(list, function(a, b) return (a.sortKey or 0) < (b.sortKey or 0) end)
		while #list > count do table.remove(list) end
		return list
	end
	sortedMaps[name] = m
	return m
end
local UserInputService = service("UserInputService")
function UserInputService:GetLastInputType() return { Name = LAST_INPUT or "Keyboard" } end
UserInputService.TouchEnabled = false
UserInputService.KeyboardEnabled = true
UserInputService.GamepadEnabled = false
local TweenService = service("TweenService")
function TweenService:Create(inst, info, props) local t = { Completed = Signal() } function t:Play() for k, v in props do inst[k] = v end task.delay(0, function() t.Completed:Fire() end) end function t:Cancel() end return t end
local ContextActionService = service("ContextActionService")
local boundActions = {}
function ContextActionService:BindAction(name, f, _, ...) boundActions[name] = f end
function ContextActionService:UnbindAction(name) boundActions[name] = nil end
local GuiService = service("GuiService")
local TextChatService = service("TextChatService")
local channels = new("Folder", "TextChannels")
channels.Parent = TextChatService
new("TextChannel", "RBXGeneral").Parent = channels
local RunService = service("RunService")
function RunService:IsStudio() return true end
function RunService:IsServer() return SIDE == "server" end
function RunService:IsClient() return SIDE == "client" end
service("Lighting")
service("SoundService")
service("Debris")
local ServerScriptService = service("ServerScriptService")
local ReplicatedStorage = service("ReplicatedStorage")
local StarterPlayer = service("StarterPlayer")
local Teams = service("Teams")

local function newInstance(class, parent)
	local i = new(class)
	if class == "SpawnLocation" then new("Decal", "Decal").Parent = i end
	if parent then i.Parent = parent end
	return i
end

-- ===== types =====
local function anyType() return setmetatable({ new = function() return Any end }, { __index = function() return function() return Any end end }) end
local CFrame = anyType()
local Color3 = anyType()
local UDim2 = anyType()
local UDim = anyType()
local enumCache = {}
local Enum = setmetatable({}, { __index = function(_, k)
	enumCache[k] = enumCache[k] or setmetatable({}, { __index = function(t, k2) local v = setmetatable({ Name = k2, EnumType = k }, { __tostring = function() return k .. "." .. k2 end }) rawset(t, k2, v) return v end })
	return enumCache[k]
end })
local Random = { new = function(seed)
	local state = (seed or 12345) % 2147483647
	if state <= 0 then state += 2147483646 end
	local function nxt() state = (state * 48271) % 2147483647 return state end
	return {
		NextInteger = function(_, a, b) return a + nxt() % (b - a + 1) end,
		NextNumber = function(_, a, b) a = a or 0 b = b or 1 return a + (nxt() / 2147483647) * (b - a) end,
	}
end }

-- ===== scripts =====
local loaded = {}
local makeEnv
local function req(module)
	if type(module) ~= "table" or not module.__src then error("require of something that isn't a module: " .. tostring(module)) end
	local key = module.__path
	if loaded[key] == nil then
		local f, err = loadstring(SOURCES[key], "=" .. key)
		if not f then error(err) end
		setfenv(f, makeEnv(module))
		loaded[key] = f()
	end
	return loaded[key]
end
makeEnv = function(scriptObj)
	return setmetatable({
		script = scriptObj, game = game, workspace = workspace, Workspace = workspace, task = task, os = fakeOs, require = req,
		Instance = { new = newInstance }, Vector3 = Vector3, Vector2 = Vector2, CFrame = CFrame, Color3 = Color3, UDim2 = UDim2, UDim = UDim,
		Enum = Enum, Random = Random, TweenInfo = anyType(), BrickColor = anyType(), NumberSequence = anyType(), NumberRange = anyType(),
		ColorSequence = anyType(), ColorSequenceKeypoint = anyType(), NumberSequenceKeypoint = anyType(), PhysicalProperties = anyType(), Rect = anyType(), Font = anyType(),
		warn = function(...) log("WARN", ...) print("warn:", ...) end, print = function(...) log("PRINT", ...) end, typeof = function(v) return type(v) end, tick = function() return now end,
		DateTime = { now = function() return { UnixTimestamp = fakeOs.time() } end },
	}, { __index = _G })
end

-- build the Rojo tree: path "src/server/Match.luau" -> ServerScriptService.Server.Match
local roots = { ["src/server"] = { ServerScriptService, "Server" }, ["src/shared"] = { ReplicatedStorage, "Shared" }, ["src/client"] = { new("Folder", "PlayerScripts"), "Client" } }
local CLIENT_ROOT
local scripts = {}
for rootPath, info in roots do
	local folder = new("Folder", info[2])
	folder.Parent = info[1]
	if rootPath == "src/client" then CLIENT_ROOT = folder end
	local paths = {}
	for path in SOURCES do if path:sub(1, #rootPath + 1) == rootPath .. "/" then table.insert(paths, path) end end
	table.sort(paths)
	local dirs = { [""] = folder }
	local function dir(rel)
		if dirs[rel] then return dirs[rel] end
		local parentRel, name = rel:match("^(.-)/?([^/]+)$")
		local d = new("Folder", name)
		d.Parent = dir(parentRel)
		dirs[rel] = d
		return d
	end
	for _, path in paths do
		local rel = path:sub(#rootPath + 2)
		local parentRel, file = rel:match("^(.-)/?([^/]+)$")
		local name, kind = file:match("^(.-)%.(%a+)%.luau$")
		if not name then name, kind = file:gsub("%.luau$", ""), "module" end
		if name == "init" then
			-- folder becomes the module
			local d = dir(parentRel)
			d.__p.ClassName = "ModuleScript"
			rawset(d, "__src", true)
			rawset(d, "__path", path)
		else
			local s = new(kind == "module" and "ModuleScript" or (kind == "server" and "Script" or "LocalScript"), name)
			rawset(s, "__src", true)
			rawset(s, "__path", path)
			s.Parent = dir(parentRel)
			scripts[path] = s
		end
	end
end

local function runScript(path)
	local s = scripts[path]
	local f, err = loadstring(SOURCES[path], "=" .. path)
	if not f then error(err) end
	setfenv(f, makeEnv(s))
	task.spawn(f)
end

-- sit a player's character in a seat (or pass nil to stand up)
local function sit(player, seat)
	local humanoid = player.Character and player.Character:FindFirstChild("Humanoid")
	local old = humanoid and humanoid.SeatPart
	if old then
		old.Occupant = nil
		humanoid.SeatPart = nil
	end
	if seat then
		humanoid.SeatPart = seat
		seat.Occupant = humanoid
	end
end

local function newPlayer(id, name)
	local p = new("Player", name)
	p.UserId = id
	p.DisplayName = name
	local char = new("Model", name)
	new("Part", "Head").Parent = char
	new("Part", "HumanoidRootPart").Parent = char
	new("Humanoid", "Humanoid").Parent = char
	char.Parent = workspace
	p.Character = char
	new("PlayerGui", "PlayerGui").Parent = p
	p.Parent = Players
	table.insert(playerList, p)
	return p
end

SIM = { newInstance = newInstance, advance = advance, runScript = runScript, newPlayer = newPlayer, sit = sit, Players = Players, ReplicatedStorage = ReplicatedStorage, LOG = LOG, stores = stores, CLIENT_ROOT = CLIENT_ROOT, scripts = scripts, makeEnv = makeEnv, req = req, boundActions = boundActions, now = function() return now end, workspace = workspace, setNow = function(t) now = t end }
