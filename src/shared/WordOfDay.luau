-- Word of the Day, shown on a board in the lobby. A new one every UTC day, going round this list.
local WordOfDay = {
	{ "serendipity", "Finding something good by happy accident." },
	{ "dazzling", "So bright or impressive it almost blinds you." },
	{ "ephemeral", "Lasting only a very short time." },
	{ "quixotic", "Wildly idealistic and not very practical." },
	{ "luminous", "Giving off light; bright and glowing." },
	{ "gregarious", "Loves being around other people." },
	{ "labyrinth", "A maze of winding paths that's hard to find your way through." },
	{ "nebula", "A huge glowing cloud of gas and dust in space." },
	{ "zephyr", "A soft, gentle breeze." },
	{ "whimsical", "Playful and a little bit odd in a fun way." },
	{ "resilient", "Able to bounce back quickly after something tough." },
	{ "cacophony", "A loud, harsh mix of clashing sounds." },
	{ "eloquent", "Able to speak or write clearly and beautifully." },
	{ "mellifluous", "Sweet and smooth to listen to." },
	{ "kaleidoscope", "A tube of mirrors that makes ever-changing colorful patterns." },
	{ "nostalgia", "A warm, wistful longing for the past." },
	{ "ubiquitous", "Found everywhere at the same time." },
	{ "tenacious", "Holding on tight; never giving up." },
	{ "effervescent", "Bubbly, fizzy and full of energy." },
	{ "conundrum", "A confusing and difficult problem or puzzle." },
	{ "halcyon", "Calm, peaceful and happy, like the good old days." },
	{ "brouhaha", "A noisy fuss over something." },
	{ "lexicon", "All the words of a language: a dictionary." },
	{ "flabbergasted", "So surprised you don't know what to say." },
	{ "sesquipedalian", "Using really long words (like this one)." },
	{ "gobbledygook", "Language that's so complicated it means nothing." },
	{ "discombobulate", "To confuse and throw someone completely off." },
	{ "hullabaloo", "A big commotion or uproar." },
	{ "persnickety", "Overly fussy about small details." },
	{ "kerfuffle", "A small commotion or argument." },
	{ "wanderlust", "A strong urge to travel and explore the world." },
	{ "pandemonium", "Total chaos and wild confusion." },
	{ "vivacious", "Lively, cheerful and full of life." },
	{ "enigma", "Something or someone mysterious and hard to figure out." },
	{ "jubilant", "Bursting with joy, especially after a win." },
	{ "riddle", "A question or puzzle with a clever, hidden answer." },
}

function WordOfDay.Today()
	local day = os.time() // 86400
	local entry = WordOfDay[day % #WordOfDay + 1]
	return entry[1], entry[2]
end

return WordOfDay
