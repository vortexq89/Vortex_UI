local _, ns = ...

--[[ How large numbers are written, in one place (unit frames, damage meter): "short" (12.3K), "full" (12,345) or "asian" (万 / 億).
    All of it is the game's own C code, which takes secret numbers (AllowedWhenTainted); here a number is never compared, added or
    looked at unless it is plain. ]]
local N = {}
ns.Numbers = N

-- Breakpoints for AbbreviateNumbers: 1.2K with the decimals, 12K with none (a bar's number, read at a glance). even: the
-- decimals at every size, 12.8K as well (a single hit, where the next digit says something).
local abbrev = {}
function N.AbbrevOptions(decimals, even)
    decimals = math.max(0, math.min(2, decimals or 1))
    local key = even and decimals + 10 or decimals
    if abbrev[key] then return abbrev[key] end
    local f = 10 ^ decimals
    local data = {}
    for _, step in ipairs({ { 1e12, "T" }, { 1e9, "B" }, { 1e6, "M" }, { 1e3, "K" } }) do
        local n, letter = step[1], step[2]
        if not even then
            data[#data + 1] = { breakpoint = n * 10, abbreviation = letter, significandDivisor = n, fractionDivisor = 1,
                abbreviationIsGlobal = false }
        end
        data[#data + 1] = { breakpoint = n, abbreviation = letter, significandDivisor = n / f, fractionDivisor = f,
            abbreviationIsGlobal = false }
    end
    abbrev[key] = { breakpointData = data }
    return abbrev[key]
end

local ASIAN = { koKR = true, zhCN = true, zhTW = true }
local asian -- (the options never change while the game runs)

-- 1,234,567 with the separator of the player's language.
function N.Full(n)
    if type(n) == "number" and not ns.Secret.IsSecret(n) then n = math.floor(n + 0.5) end
    return BreakUpLargeNumbers(n)
end

function N.Asian(n)
    asian = asian or { locale = ASIAN[GetLocale()] and GetLocale() or "zhCN" }
    return AbbreviateNumbers(n, asian)
end

function N.Text(n, style, decimals, even)
    if style == "full" then return N.Full(n) end
    if style == "asian" then return N.Asian(n) end
    return AbbreviateNumbers(n, N.AbbrevOptions(decimals, even))
end
