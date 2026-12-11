-- The connection to the server, and the latest profile it sent (Net.Data: coins, level, stats).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local Net = {
	Remotes = remotes,
	Data = nil, -- the latest profile (coins, level, stats). (Net.Profile is the RemoteEvent.)
	ProfileChanged = Instance.new("BindableEvent"),
}

for _, name in { "Request", "Profile", "QueueStatus", "MatchStart", "Progress", "MatchEnd", "Toast", "Announce", "OpenPlay" } do
	Net[name] = remotes:WaitForChild(name)
end

-- Ask the server to do something. Always returns a table (never errors).
function Net.Ask(action, ...)
	local ok, result = pcall(Net.Request.InvokeServer, Net.Request, action, ...)
	if not ok or type(result) ~= "table" then
		return { Ok = false, Error = "Couldn't reach the server, try again." }
	end
	return result
end

Net.Profile.OnClientEvent:Connect(function(profile)
	Net.Data = profile
	Net.ProfileChanged:Fire(profile)
end)

return Net
