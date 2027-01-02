-- © 2026 VortexQ8. Vortex UI. All rights reserved.
local _, ns = ...
local M = ns:GetModule("Bugs")

--[[ A QR code, so that a phone can open a link the game shows (Link.lua). Written from the standard (ISO/IEC 18004): bytes only,
    error correction L, versions 1 to 16 (586 characters; a larger one would need modules too small for a phone on a
    1440p screen). The mask is always the first one: the text is compressed and Base64, so it has no pattern of its own
    that another mask would have to break up, and weighing all eight costs more than the code itself.
    M.QR(text) -> rows[y][x] = true where it is dark (1-based), and how many modules a side has; nil when the text is too long. ]]
local EC = { 7, 10, 15, 20, 26, 18, 20, 24, 30, 18, 20, 24, 26, 30, 22, 24 } -- check bytes of a block, per version
local BLOCKS = { 1, 1, 1, 1, 1, 2, 2, 2, 2, 4, 4, 4, 4, 4, 6, 6 }
local FORMAT = 0x77C4 -- level L, mask 0, with its own check bits
-- what versions 7 to 16 say about their size
local VERSION = { 0x07C94, 0x085BC, 0x09A99, 0x0A4D3, 0x0BBF6, 0x0C762, 0x0D847, 0x0E60D, 0x0F928, 0x10B78 }
local floor, xor = math.floor, bit.bxor

-- where the centres of the small squares stand, in both directions
local function alignment(version)
    if version == 1 then return {} end
    local n, size = floor(version / 7) + 2, version * 4 + 17
    local step, out = math.ceil((size - 13) / (n * 2 - 2)) * 2, { 6 }
    for i = n, 2, -1 do out[i] = size - 7 - (n - i) * step end
    return out
end

-- all bytes a version holds, check bytes included
local function room(version)
    local bits = (16 * version + 128) * version + 64
    if version >= 2 then
        local n = floor(version / 7) + 2
        bits = bits - ((25 * n - 10) * n - 55)
        if version >= 7 then bits = bits - 36 end
    end
    return floor(bits / 8)
end
local function capacity(version) -- characters
    return room(version) - EC[version] * BLOCKS[version] - (version < 10 and 2 or 3)
end
M.QR_MAX = capacity(#EC)

local exp, log
local function field()
    exp, log = {}, {}
    local x = 1
    for i = 0, 254 do
        exp[i], exp[i + 255], log[x] = x, x, i
        x = x * 2
        if x > 255 then x = xor(x, 0x11D) end
    end
end

-- the check bytes of one block (Reed-Solomon)
local function checks(data, n)
    local gen = { 1 }
    for i = 0, n - 1 do
        local nextGen = {}
        for j = 1, #gen + 1 do
            local a, b = gen[j] or 0, gen[j - 1] or 0
            nextGen[j] = xor(a, b == 0 and 0 or exp[log[b] + i])
        end
        gen = nextGen
    end
    local rest = {}
    for i = 1, n do rest[i] = 0 end
    for _, byte in ipairs(data) do
        local f = xor(byte, rest[1])
        for i = 1, n do
            local g = gen[i + 1]
            rest[i] = xor(rest[i + 1] or 0, (f == 0 or g == 0) and 0 or exp[log[f] + log[g]])
        end
    end
    return rest
end

-- the text as bytes: kind, length, the characters, filled up
local function bytes(text, version)
    local total, out, half = room(version) - EC[version] * BLOCKS[version], {}, 4
    local function put(v) out[#out + 1] = half * 16 + floor(v / 16); half = v % 16 end -- (everything is half a byte off)
    if version >= 10 then put(floor(#text / 256)) end
    put(#text % 256)
    for i = 1, #text do put(text:byte(i)) end
    out[#out + 1] = half * 16
    local pad = 0xEC
    while #out < total do out[#out + 1] = pad; pad = pad == 0xEC and 0x11 or 0xEC end
    return out
end

-- cut into blocks, each with its check bytes, and woven into one another
local function weave(data, version)
    local all, n, ec = room(version), BLOCKS[version], EC[version]
    local short, long = floor(all / n) - ec, all % n
    local blocks, at = {}, 1
    for b = 1, n do
        local block = {}
        for _ = 1, short + (b > n - long and 1 or 0) do block[#block + 1] = data[at]; at = at + 1 end
        blocks[b] = { data = block, ec = checks(block, ec) }
    end
    local out = {}
    for i = 1, short + 1 do for b = 1, n do out[#out + 1] = blocks[b].data[i] end end
    for i = 1, ec do for b = 1, n do out[#out + 1] = blocks[b].ec[i] end end
    return out
end

-- bit i (from 0) of v
local function at(v, i) return floor(v / 2 ^ i) % 2 == 1 end

-- what every code of this size has: three large squares, small ones, the dotted lines, and what it says about itself
local function frame(version, size)
    local rows, fixed = {}, {}
    for y = 0, size - 1 do rows[y], fixed[y] = {}, {} end
    local function set(x, y, dark)
        if x >= 0 and y >= 0 and x < size and y < size then rows[y][x], fixed[y][x] = dark or nil, true end
    end
    for i = 0, size - 1 do set(6, i, i % 2 == 0); set(i, 6, i % 2 == 0) end
    for _, c in ipairs({ { 3, 3 }, { size - 4, 3 }, { 3, size - 4 } }) do
        for dy = -4, 4 do
            for dx = -4, 4 do
                local d = math.max(math.abs(dx), math.abs(dy))
                set(c[1] + dx, c[2] + dy, d ~= 2 and d ~= 4)
            end
        end
    end
    local pos = alignment(version)
    for i, x in ipairs(pos) do
        for j, y in ipairs(pos) do
            if not (i == 1 and j == 1 or i == 1 and j == #pos or i == #pos and j == 1) then
                for dy = -2, 2 do
                    for dx = -2, 2 do set(x + dx, y + dy, math.max(math.abs(dx), math.abs(dy)) ~= 1) end
                end
            end
        end
    end
    for i = 0, 5 do set(8, i, at(FORMAT, i)) end
    set(8, 7, at(FORMAT, 6)); set(8, 8, at(FORMAT, 7)); set(7, 8, at(FORMAT, 8))
    for i = 9, 14 do set(14 - i, 8, at(FORMAT, i)) end
    for i = 0, 7 do set(size - 1 - i, 8, at(FORMAT, i)) end
    for i = 8, 14 do set(8, size - 15 + i, at(FORMAT, i)) end
    set(8, size - 8, true)
    local own = VERSION[version - 6]
    if own then
        for i = 0, 17 do
            local a, b, dark = size - 11 + i % 3, floor(i / 3), at(own, i)
            set(a, b, dark); set(b, a, dark)
        end
    end
    return rows, fixed
end

function M.QR(text)
    local version = 1
    while version <= #EC and capacity(version) < #text do version = version + 1 end
    if version > #EC then return nil end
    if not exp then field() end
    local size = version * 4 + 17
    local rows, fixed = frame(version, size)
    local words = weave(bytes(text, version), version)
    -- two columns at a time from the right, up and down in turns, around what is fixed
    local i, right, up = 0, size - 1, true
    while right >= 1 do
        if right == 6 then right = 5 end
        for step = 0, size - 1 do
            local y = up and size - 1 - step or step
            for x = right, right - 1, -1 do
                if not fixed[y][x] then
                    local word = words[floor(i / 8) + 1]
                    local dark = word ~= nil and at(word, 7 - i % 8)
                    if (x + y) % 2 == 0 then dark = not dark end
                    rows[y][x] = dark or nil
                    i = i + 1
                end
            end
        end
        right, up = right - 2, not up
    end
    local out = {}
    for y = 0, size - 1 do
        out[y + 1] = {}
        for x = 0, size - 1 do out[y + 1][x + 1] = rows[y][x] end
    end
    return out, size
end

-- The dark parts as few rectangles: each as wide as it goes, then as far down as the rows below are dark there too.
function M.QRBoxes(rows, size)
    local taken, out = {}, {}
    for y = 1, size do taken[y] = {} end
    for y = 1, size do
        for x = 1, size do
            if rows[y][x] and not taken[y][x] then
                local w, h = 1, 1
                while rows[y][x + w] and not taken[y][x + w] do w = w + 1 end
                while y + h <= size do
                    local whole = true
                    for i = x, x + w - 1 do if not rows[y + h][i] or taken[y + h][i] then whole = false; break end end
                    if not whole then break end
                    h = h + 1
                end
                for j = y, y + h - 1 do for i = x, x + w - 1 do taken[j][i] = true end end
                out[#out + 1] = { x - 1, y - 1, w, h }
            end
        end
    end
    return out
end
