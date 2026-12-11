-- Bot opponents for 1v1 Duels: if nobody else sits down at a 1v1 table within Config.Bot.JoinAfter
-- seconds, a bot takes the other seat so the match still starts.
--
-- The bot plays fair-ish like a person: every guess is a real, common word between the two words it
-- can see, and it takes a few seconds to "think" before each one. It aims at where the secret word
-- is, but with a human-sized error (Config.Bot[difficulty].Aim): a bigger Aim = sloppier guesses =
-- more guesses. Easy bots are a bit worse than an average player, Hard bots a bit better.
--
-- A bot is a plain table pretending to be a player (Parent = nil, so nothing ever fires a remote at it).
-- Use Bot.Is(player) to tell; never index a property that only bots have on a real Player.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Dictionary = require(script.Parent.Dictionary)

local Bot = {}

local bots = setmetatable({}, { __mode = "k" }) -- [bot] = true
local nextId = 0

local NAMES = { "Ziggy", "Pixel", "Nova", "Biscuit", "Echo", "Waffles", "Juniper", "Rocket", "Mochi", "Sprocket", "Clover", "Quill" }

function Bot.Is(player)
	return bots[player] == true
end

function Bot.New()
	nextId += 1
	local name = "🤖 " .. NAMES[Random.new():NextInteger(1, #NAMES)]
	local bot = {
		Name = "Bot" .. nextId,
		DisplayName = name,
		UserId = -nextId, -- (never a real account)
		Parent = nil,
		Character = nil,
	}
	bots[bot] = true
	return bot
end

local function gaussian(rng)
	return math.sqrt(-2 * math.log(1 - rng:NextNumber())) * math.cos(2 * math.pi * rng:NextNumber())
end

-- Index of the first value in the sorted list that is >= target
local function lowerBound(list, target)
	local lo, hi = 1, #list + 1
	while lo < hi do
		local mid = (lo + hi) // 2
		if list[mid] < target then
			lo = mid + 1
		else
			hi = mid
		end
	end
	return lo
end

-- The word a bot guesses next in a round (a Puzzle round: Left < Answer < Right).
-- A person sees "N words away" for both shown words, so they know roughly where the answer is; the bot
-- aims there with an error of about `aim` x the size of the gap, then says the nearest word it "knows".
function Bot.PickWord(round, aim, rng, common)
	local left, right = round.Left, round.Right
	local gap = right - left
	local spot = (round.Answer - left) / gap
	spot = math.clamp(spot + gaussian(rng) * aim, 0.01, 0.99)
	local target = left + spot * gap
	if rng:NextNumber() >= (common or 1) then
		-- (sometimes any dictionary word, like a person who thinks of a less common word)
		-- (skipping silly ones like 45-letter science words: step toward the answer, which is always fine)
		local index = math.clamp(math.floor(target + 0.5), left + 1, right - 1)
		local step = index < round.Answer and 1 or -1
		while index ~= round.Answer and not string.match(Dictionary.WordAt(index), "^%a%a?%a?%a?%a?%a?%a?%a?%a?%a?%a?%a?%a?%a?%a?$") do
			index += step
		end
		return Dictionary.WordAt(index)
	end
	-- words it knows: every word that can be a secret word (common words)
	local known = Dictionary.AnswerIndices("Hard")
	local i = lowerBound(known, target)
	local best, bestDiff = nil, math.huge
	for _, j in { i - 1, i } do
		local index = known[j]
		if index and index > left and index < right and math.abs(index - target) < bestDiff then
			best, bestDiff = index, math.abs(index - target)
		end
	end
	if not best then
		-- (nothing it knows in the gap: walk outward to the nearest known word that's still in the gap)
		local lo, hi = lowerBound(known, left + 1), lowerBound(known, right) - 1
		if lo <= hi then
			best = known[math.clamp(i, lo, hi)]
		else
			best = math.clamp(math.floor(target + 0.5), left + 1, right - 1)
		end
	end
	return Dictionary.WordAt(best)
end

-- Seconds the bot "thinks" before a guess (a little faster near the end, like a person who's close)
function Bot.ThinkTime(skill, rng, count)
	local t = skill.ThinkMin + (skill.ThinkMax - skill.ThinkMin) * rng:NextNumber()
	if count >= 8 then
		t *= 0.8
	end
	return t
end

-- Plays the bot's side of a match until it solves, the match ends, or it runs out of time
function Bot.Play(match, bot)
	local state = match.States[bot]
	local skill = Config.Bot[match.Difficulty] or Config.Bot.Easy
	local rng = Random.new()
	-- wait for the "3, 2, 1"
	while not match.Ended and os.clock() < match.StartClock do
		task.wait(0.25)
	end
	while not match.Ended and not state.Round.Solved and not state.GaveUp do
		task.wait(Bot.ThinkTime(skill, rng, state.Round.Count))
		if match.Ended or state.Round.Solved then
			break
		end
		match:Guess(bot, Bot.PickWord(state.Round, skill.Aim, rng, skill.Common))
	end
end

return Bot
