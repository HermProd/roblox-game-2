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
	local gaps = Config.Difficulty[difficulty] or Config.Difficulty.Normal
	local pool = Dictionary.AnswerIndices(gaps.Pool)
	local rng = Random.new(seed)
	for _ = 1, 200 do
		local answer = pool[rng:NextInteger(1, #pool)]
		while gaps.MaxLetters and #Dictionary.WordAt(answer) > gaps.MaxLetters do
			answer = pool[rng:NextInteger(1, #pool)] -- (Easy: short words only)
		end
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

function Puzzle.DailySeed(day, difficulty)
	return day * 7919 + 104729 + (difficulty == "Hard" and 500009 or 0)
end

-- Checks one guess against a player's round. Changes `round` only if the guess counts.
-- round = { Answer, Left, Right, Used = { [index] = true }, Count, Solved, Log = { {Word, Distance} } }
-- Returns { Ok = true, Word, Distance, Replaced = "Left"/"Right"/nil, Solved } or { Ok = false, Error }
-- A guess only counts if it is closer to the answer than at least one of the two shown words; it then
-- replaces the farther one, and the two words are kept in A-Z order.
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

	local distance = math.abs(index - round.Answer)
	local leftDistance = math.abs(round.Left - round.Answer)
	local rightDistance = math.abs(round.Right - round.Answer)
	-- only guesses closer to the secret word than at least one of the two shown words count
	-- (a farther guess isn't accepted: it doesn't count as a guess and can be tried again later)
	if distance >= math.max(leftDistance, rightDistance) then
		return { Ok = false, Error = string.upper(word) .. " is farther away than both words. Try a word closer to the secret word!" }
	end

	round.Used[index] = true
	round.Count += 1
	local replaced = nil
	if distance == 0 then
		round.Solved = true
	else
		-- the guess replaces whichever of the two words is farther from the secret word
		if leftDistance >= rightDistance then
			round.Left = index
			replaced = "Left"
		else
			round.Right = index
			replaced = "Right"
		end
		-- keep the two words in A-Z order: the top word is always the one nearer A
		if round.Left > round.Right then
			round.Left, round.Right = round.Right, round.Left
			replaced = replaced == "Left" and "Right" or "Left"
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
