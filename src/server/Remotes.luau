-- The RemoteEvents/RemoteFunctions the server and players' games use to talk.
-- Everything a player sends is checked on the server; players never decide words, distances,
-- winners, coins or stats.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local folder = Instance.new("Folder")
folder.Name = "Remotes"
folder.Parent = ReplicatedStorage

local function make(className, name)
	local remote = Instance.new(className)
	remote.Name = name
	remote.Parent = folder
	return remote
end

return {
	Request = make("RemoteFunction", "Request"), -- player -> server: every action ("Guess", "Queue", ...). Returns a result.
	Profile = make("RemoteEvent", "Profile"), -- server -> player: your coins, level, stats
	QueueStatus = make("RemoteEvent", "QueueStatus"), -- server -> player: matchmaking queue info (or nil = not queued)
	MatchStart = make("RemoteEvent", "MatchStart"), -- server -> player: a round is starting (the starting words, who's playing)
	Progress = make("RemoteEvent", "Progress"), -- server -> players in a match: someone's guess count / solved
	MatchEnd = make("RemoteEvent", "MatchEnd"), -- server -> player: results
	Toast = make("RemoteEvent", "Toast"), -- server -> player: a short message
	Announce = make("RemoteEvent", "Announce"), -- server -> player(s): a big message across the screen
	OpenPlay = make("RemoteEvent", "OpenPlay"), -- server -> player: open the PLAY menu (stepped on a mode pad)
}
