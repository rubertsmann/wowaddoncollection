-- Builds Core/Data/CreatureData.lua (the shipped creature library) from GuildGames SavedVariables files.
--
--   luajit tools/creature_library.lua <SavedVariables folder> [out file] [data version]
--
-- Reads GuildGames.lua and GuildGames-Dev.lua in the folder (whichever exist): every character's seen list
-- (caught.collection), the account's learned creatures (creatures.learned) and what guild members sent on the
-- maintainer's ask (creatures.collected). Merges per npc id: level range from
-- the lowest to the highest level seen (a "??" sighting, hl = 1, is only a lower bound: any real level wins over it), the first display id, the highest classification, creature type, sex and
-- power type, names and families per client language. A seen list has no language: an entry's language is guessed
-- from its creature type name (English or German), else from the type names of the character's whole list. Writes only game data, sorted by npc id: no
-- character names, counts, catches or dates. Run from the addon folder (guildgames/).

local folder, outPath, dataVersion = arg[1], arg[2] or "Core/Data/CreatureData.lua", tonumber(arg[3])
if not folder then
    io.stderr:write("usage: luajit tools/creature_library.lua <SavedVariables folder> [out file] [data version]\n")
    os.exit(2)
end

local CLASS_ORDER = { normal = 1, rare = 2, elite = 3, rareelite = 4, worldboss = 5 }
local TYPE_IDS = { beast = 1, wildtier = 1, dragonkin = 2, drachkin = 2, demon = 3, ["d\195\164mon"] = 3, elemental = 4,
    elementar = 4, giant = 5, riese = 5, undead = 6, untoter = 6, humanoid = 7, critter = 8, kleintier = 8, mechanical = 9,
    mechanisch = 9, ["not specified"] = 10, ["nicht spezifiziert"] = 10, totem = 11, aberration = 15 }
local ENGLISH = { beast = true, dragonkin = true, demon = true, elemental = true, giant = true, undead = true, critter = true,
    mechanical = true, ["not specified"] = true }
local GERMAN = { wildtier = true, drachkin = true, ["d\195\164mon"] = true, elementar = true, riese = true, untoter = true,
    kleintier = true, mechanisch = true, ["nicht spezifiziert"] = true, tier = true }
local LOCALES = { deDE = true, enUS = true, enGB = true, frFR = true, esES = true, esMX = true, ruRU = true, itIT = true,
    ptBR = true, koKR = true, zhCN = true, zhTW = true }

local function integer(value, low, high)
    value = tonumber(value)
    if not value or value ~= value or value < low or value > high then return nil end
    return math.floor(value)
end

local function text(value)
    if type(value) ~= "string" then return nil end
    value = value:gsub("[%c|]", ""):match("^%s*(.-)%s*$")
    if value == "" or value == "?" then return nil end
    return value:sub(1, 64)
end

local function load(path)
    local chunk = loadfile(path)
    if not chunk then return nil end
    local environment = {}
    setfenv(chunk, environment)
    if not pcall(chunk) then return nil end
    return environment
end

-- the language a character's seen list was recorded in, from its creature type names
local function guessLocale(collection)
    local english, german = 0, 0
    for _, entry in pairs(collection) do
        local name = type(entry) == "table" and type(entry.st) == "table" and type(entry.st.typeName) == "string"
            and entry.st.typeName:lower()
        if name and ENGLISH[name] then english = english + 1 end
        if name and GERMAN[name] then german = german + 1 end
    end
    if english == 0 and german == 0 then return nil end
    return english > german and "enUS" or "deDE"
end

local library, sources = {}, {}

local function merge(npc, raw, locale)
    npc = integer(npc, 1, 9999999)
    if not npc or type(raw) ~= "table" then return end
    local stats = type(raw.st) == "table" and raw.st or {}
    local entry = library[npc] or { npc = npc, names = {}, families = {} }
    library[npc] = entry
    local low, high = integer(raw.lo or raw.lvl, 1, 255), integer(raw.hi or raw.lvl, 1, 255)
    local bound = raw.hl == 1 or raw.hl == true
    if low and high and bound then
        -- a "??" level is only a lower bound: kept while no real level is known, the highest bound counts
        if not entry.lo or (entry.hl and high > entry.hi) then entry.lo, entry.hi, entry.hl = high, high, true end
    elseif low and high then
        if entry.hl then entry.lo, entry.hi, entry.hl = nil, nil, nil end
        entry.lo, entry.hi = math.min(entry.lo or low, low), math.max(entry.hi or high, high)
    end
    local class = CLASS_ORDER[raw.cls] and raw.cls or nil
    if class and (not entry.cls or CLASS_ORDER[class] > CLASS_ORDER[entry.cls]) then entry.cls = class end
    local display = integer(raw.disp, 1, 9999999)
    if display and not entry.disp then entry.disp = display end
    local typeID = integer(raw.ty or stats.type, 1, 100)
        or (type(stats.typeName) == "string" and TYPE_IDS[stats.typeName:lower()]) or nil
    if typeID and not entry.ty then entry.ty = typeID end
    local sex = integer(raw.sex or stats.sex, 1, 3)
    if sex and not entry.sex then entry.sex = sex end
    local power = integer(raw.pw or stats.power, 0, 30)
    if power and not entry.pw then entry.pw = power end
    local class2 = text(raw.cb)
    if class2 and not entry.cb then entry.cb = class2:upper():sub(1, 16) end
    locale = LOCALES[raw.loc] and raw.loc or locale or "deDE"
    -- a seen list holds one name (in the guessed language); learned and collected entries hold one per language
    local function add(target, value)
        if type(value) == "table" then
            for language, item in pairs(value) do
                local clean = LOCALES[language] and text(item)
                if clean and not target[language] then target[language] = clean end
            end
        else
            local clean = text(value)
            if clean and not target[locale] then target[locale] = clean end
        end
    end
    add(entry.names, raw.n)
    add(entry.families, raw.fam or stats.family)
end

for _, file in ipairs({ "GuildGames.lua", "GuildGames-Dev.lua" }) do
    local environment = load(folder .. "/" .. file)
    for _, database in pairs(environment or {}) do
        if type(database) == "table" and type(database.characters) == "table" then
            local seen, learned = 0, 0
            for _, character in pairs(database.characters) do
                local collection = type(character) == "table" and type(character.caught) == "table"
                    and type(character.caught.collection) == "table" and character.caught.collection or {}
                local locale = guessLocale(collection)
                for npc, raw in pairs(collection) do
                    -- the entry's own type name decides when it has one; otherwise the character's language
                    local own = type(raw) == "table" and type(raw.st) == "table" and type(raw.st.typeName) == "string"
                        and raw.st.typeName:lower()
                    merge(npc, raw, own and (ENGLISH[own] and "enUS" or GERMAN[own] and "deDE") or locale)
                    seen = seen + 1
                end
            end
            local creatures = type(database.creatures) == "table" and database.creatures or {}
            for npc, raw in pairs(type(creatures.learned) == "table" and creatures.learned or {}) do
                merge(npc, raw, nil) learned = learned + 1
            end
            -- what guild members sent on the maintainer's ask (names carry their language)
            local collected = 0
            for npc, raw in pairs(type(creatures.collected) == "table" and creatures.collected or {}) do
                merge(npc, raw, nil) collected = collected + 1
            end
            sources[#sources + 1] = ("%s: %d seen, %d learned, %d collected from the guild"):format(file, seen, learned, collected)
        end
    end
end

local ids = {}
for npc, entry in pairs(library) do
    if entry.lo and entry.hi then ids[#ids + 1] = npc end
end
table.sort(ids)

local function quote(value) return ("%q"):format(value) end
local function localeTable(values)
    local keys = {}
    for key in pairs(values) do keys[#keys + 1] = key end
    table.sort(keys)
    if #keys == 0 then return nil end
    local parts = {}
    for _, key in ipairs(keys) do parts[#parts + 1] = key .. " = " .. quote(values[key]) end
    return "{ " .. table.concat(parts, ", ") .. " }"
end

local previous = io.open(outPath, "r")
local oldVersion = previous and tonumber(previous:read("*a"):match("DATA_VERSION = (%d+)")) or 0
if previous then previous:close() end
dataVersion = dataVersion or (oldVersion + 1)

local lines = {
    "local addonName, addon = ...",
    "",
    "-- The shipped creature library: generated by tools/creature_library.lua from real player data (SavedVariables).",
    "-- Do not edit by hand: regenerate. One entry per npc id, sorted; only game data. Fields: npc, lo/hi (level range),",
    "-- cls (classification), disp (CreatureDisplayInfo id), ty (creature type id), sex, pw (power type), cb (class base),",
    "-- hl = 1 (only a \"??\" level was seen: lo/hi are a lower bound),",
    "-- n and fam (name and family per client language). Read by Core/Minigames/CreatureLibrary.lua.",
    "addon.CreatureData = {",
    ("    DATA_VERSION = %d,"):format(dataVersion),
    "    ENTRIES = {",
}
for _, npc in ipairs(ids) do
    local entry = library[npc]
    local parts = { "npc = " .. npc, "lo = " .. entry.lo, "hi = " .. entry.hi, "cls = " .. quote(entry.cls or "normal") }
    if entry.disp then parts[#parts + 1] = "disp = " .. entry.disp end
    if entry.ty then parts[#parts + 1] = "ty = " .. entry.ty end
    if entry.sex then parts[#parts + 1] = "sex = " .. entry.sex end
    if entry.pw then parts[#parts + 1] = "pw = " .. entry.pw end
    if entry.cb then parts[#parts + 1] = "cb = " .. quote(entry.cb) end
    if entry.hl then parts[#parts + 1] = "hl = 1" end
    local names, families = localeTable(entry.names), localeTable(entry.families)
    if names then parts[#parts + 1] = "n = " .. names end
    if families then parts[#parts + 1] = "fam = " .. families end
    lines[#lines + 1] = "        { " .. table.concat(parts, ", ") .. " },"
end
lines[#lines + 1] = "    },"
lines[#lines + 1] = "}"

local out = assert(io.open(outPath, "wb"))
out:write(table.concat(lines, "\n"), "\n")
out:close()
for _, line in ipairs(sources) do print(line) end
print(("%d creatures written to %s (data version %d)"):format(#ids, outPath, dataVersion))
