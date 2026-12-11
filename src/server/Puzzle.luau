-- Makes puzzles: a secret answer and two starting words, one alphabetically before it and one after.
-- The same seed always makes the same puzzle (every player in a match, and everyone in the world for
-- the Daily, gets the same one). All three words are common words.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Dictionary = require(script.Parent.Dictionary)

local Puzzle = {}

-- Largest value in the sorted list that is <= target (or nil)
local function atOrBelow(list, target)
	local lo, hi, found = 1, #list, nil
	while lo <= hi do
		local mid = (lo + hi) // 2
		if list[mid] <= target then
			found = list[mid]
			lo = mid + 1
		else
			hi = mid - 1
		end
	end
	return found
end

-- Smallest value in the sorted list that is >= target (or nil)
local function atOrAbove(list, target)
	local lo, hi, found = 1, #list, nil
	while lo <= hi do
		local mid = (lo + hi) // 2
		if list[mid] >= target then
			found = list[mid]
			hi = mid - 1
		else
			lo = mid + 1
		end
	end
	return found
end

-- Returns { Answer, Left, Right } (dictionary indices, Left < Answer < Right)
function Puzzle.Generate(seed, difficulty)
	local pool = Dictionary.AnswerIndices()
	local gaps = Config.Difficulty[difficulty] or Config.Difficulty.Normal
	local rng = Random.new(seed)
	for _ = 1, 200 do
		local answer = pool[rng:NextInteger(1, #pool)]
		local left = atOrBelow(pool, answer - rng:NextInteger(gaps.Min, gaps.Max))
		local right = atOrAbove(pool, answer + rng:NextInteger(gaps.Min, gaps.Max))
		if left and right and left < answer and answer < right then
			return { Answer = answer, Left = left, Right = right }
		end
	end
	error("could not make a puzzle") -- (can't happen with a real dictionary)
end

-- Today's number (UTC days since 1970). The Daily puzzle and Daily streaks use it.
function Puzzle.Today()
	return os.time() // 86400
end

function Puzzle.DailySeed(day)
	return day * 7919 + 104729
end

-- Checks one guess against a player's round. Changes `round` only if the guess counts.
-- round = { Answer, Left, Right, Used = { [index] = true }, Count, Solved, Log = { {Word, Distance} } }
-- Returns { Ok = true, Word, Distance, Replaced = "Left"/"Right"/nil, Solved } or { Ok = false, Error }
function Puzzle.Guess(round, text)
	if type(text) ~= "string" then
		return { Ok = false, Error = "Type a word to guess." }
	end
	if #text > 40 then
		return { Ok = false, Error = "That's way too long to be a word!" }
	end
	local word = string.lower((string.gsub(text, "^%s*(.-)%s*$", "%1")))
	if word == "" then
		return { Ok = false, Error = "Type a word to guess." }
	end
	if #word > 30 or not string.match(word, "^%a+$") then
		return { Ok = false, Error = "Letters only: one whole word, no numbers or spaces." }
	end
	if #word < 2 then
		return { Ok = false, Error = "Guess a whole word, not a single letter." }
	end
	local index = Dictionary.IndexOf(word)
	if not index then
		return { Ok = false, Error = string.upper(word) .. " isn't in the dictionary." }
	end
	if round.Used[index] then
		return { Ok = false, Error = "You already used " .. string.upper(word) .. "." }
	end

	round.Used[index] = true
	round.Count += 1
	local distance = math.abs(index - round.Answer)
	local replaced = nil
	if distance == 0 then
		round.Solved = true
	else
		-- the guess replaces whichever starting word is closer to it in the dictionary
		if math.abs(index - round.Left) <= math.abs(index - round.Right) then
			round.Left = index
			replaced = "Left"
		else
			round.Right = index
			replaced = "Right"
		end
	end
	round.Best = math.min(round.Best or math.huge, distance)
	table.insert(round.Log, { Word = word, Distance = distance })
	return { Ok = true, Word = word, Distance = distance, Replaced = replaced, Solved = round.Solved }
end

-- A fresh round for a player on a puzzle
function Puzzle.NewRound(puzzle)
	return {
		Answer = puzzle.Answer,
		Left = puzzle.Left,
		Right = puzzle.Right,
		Used = { [puzzle.Left] = true, [puzzle.Right] = true }, -- the starting words can't be guessed
		Count = 0,
		Solved = false,
		Log = {},
	}
end

return Puzzle
