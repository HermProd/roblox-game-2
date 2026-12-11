-- Number formatting used everywhere: 950, 1.5K, 25K, 3.2M, 1B, 4.75T, 2Qd ...
-- and rounding prices to flat numbers.
local Format = {}

-- K = thousand, M = million, B = billion, T = trillion, Qd = quadrillion, Qn = quintillion,
-- Sx = sextillion, Sp = septillion, Oc = octillion, No = nonillion, Dc = decillion
local SUFFIXES = { "K", "M", "B", "T", "Qd", "Qn", "Sx", "Sp", "Oc", "No", "Dc" }

-- Up to 3 digits plus a suffix: 1.25M, 12.5M, 125M. Numbers under 1,000 are shown whole.
function Format.Number(n)
	n = tonumber(n) or 0
	if n ~= n then
		return "0"
	end
	local negative = n < 0
	n = math.abs(n)
	local result
	if n < 1000 then
		result = tostring(math.floor(n))
	else
		local tier = math.min(math.floor(math.log10(n) / 3), #SUFFIXES)
		local scaled = n / 10 ^ (tier * 3)
		-- round down so it never shows more than you have (999.99K shows as 999K, not 1M)
		local decimals = scaled < 10 and 2 or scaled < 100 and 1 or 0
		local factor = 10 ^ decimals
		scaled = math.floor(scaled * factor + 1e-9) / factor
		if scaled >= 1000 and tier < #SUFFIXES then
			tier += 1
			scaled /= 1000
		end
		local text = string.format("%." .. decimals .. "f", scaled)
		if decimals > 0 then
			text = text:gsub("0+$", ""):gsub("%.$", "")
		end
		result = text .. SUFFIXES[tier]
	end
	return negative and ("-" .. result) or result
end

-- Rounds a price to a flat number with 2 leading digits: 1,850 -> 1,900; 34,219 -> 34,000.
function Format.RoundPrice(n)
	if n < 100 then
		return math.floor(n + 0.5)
	end
	local step = 10 ^ (math.floor(math.log10(n)) - 1)
	return math.floor(n / step + 0.5) * step
end

return Format
