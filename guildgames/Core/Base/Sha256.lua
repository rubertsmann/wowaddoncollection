local addonName, addon = ...

-- SHA-256 of a short text (FIPS 180-4), for a hash another client cannot guess the text from. Pure; the published
-- examples are in tests/test_sha256.lua.
---@class Sha256Module
local Sha256 = {}
addon.Sha256 = Sha256

local band, bnot, bxor, rshift = bit.band, bit.bnot, bit.bxor, bit.rshift
local WORD = 4294967296

-- the first 32 bits of the fractions of the cube roots of the first 64 primes, and of the square roots of the first 8
local ROUND, START = {}, {}
do
    -- a double holds 53 bits; the integer part of these roots takes at most 5 of them, so 32 bits of the fraction are exact
    local number = 2
    while #ROUND < 64 do
        local isPrime = true
        for divisor = 2, math.floor(math.sqrt(number)) do if number % divisor == 0 then isPrime = false break end end
        if isPrime then
            local cube = number ^ (1 / 3)
            cube = cube - (cube * cube * cube - number) / (3 * cube * cube)
            ROUND[#ROUND + 1] = math.floor(cube % 1 * WORD)
            if #START < 8 then START[#START + 1] = math.floor(math.sqrt(number) % 1 * WORD) end
        end
        number = number + 1
    end
end

---@param value number
---@param count integer
---@return number
local function ror(value, count)
    value = value % WORD
    return bxor(rshift(value, count), value * 2 ^ (32 - count) % WORD)
end

---@param text string
---@return string hex 64 characters
function Sha256.Hex(text)
    local bits = #text * 8
    text = text .. "\128" .. ("\0"):rep((55 - #text) % 64) .. "\0\0\0\0"
        .. string.char(math.floor(bits / 16777216) % 256, math.floor(bits / 65536) % 256, math.floor(bits / 256) % 256, bits % 256)
    local hash = {}
    for index = 1, 8 do hash[index] = START[index] end
    local words = {}
    for block = 1, #text, 64 do
        for index = 1, 16 do
            local first, second, third, fourth = text:byte(block + index * 4 - 4, block + index * 4 - 1)
            words[index] = first * 16777216 + second * 65536 + third * 256 + fourth
        end
        for index = 17, 64 do
            local low, high = words[index - 15], words[index - 2]
            local small = bxor(ror(low, 7), ror(low, 18), rshift(low, 3)) % WORD
            local large = bxor(ror(high, 17), ror(high, 19), rshift(high, 10)) % WORD
            words[index] = (words[index - 16] + small + words[index - 7] + large) % WORD
        end
        local a, b, c, d, e, f, g, h = unpack(hash)
        for index = 1, 64 do
            local sum = bxor(ror(e, 6), ror(e, 11), ror(e, 25)) % WORD
            local choice = bxor(band(e, f), band(bnot(e), g)) % WORD
            local first = (h + sum + choice + ROUND[index] + words[index]) % WORD
            local other = bxor(ror(a, 2), ror(a, 13), ror(a, 22)) % WORD
            local majority = bxor(band(a, b), band(a, c), band(b, c)) % WORD
            h, g, f, e, d, c, b, a = g, f, e, (d + first) % WORD, c, b, a, (first + other + majority) % WORD
        end
        for index, value in ipairs({ a, b, c, d, e, f, g, h }) do hash[index] = (hash[index] + value) % WORD end
    end
    local parts = {}
    for index = 1, 8 do parts[index] = ("%04x%04x"):format(math.floor(hash[index] / 65536), hash[index] % 65536) end
    return table.concat(parts)
end
