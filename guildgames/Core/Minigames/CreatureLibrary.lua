local addonName, addon = ...

-- The creature library: every creature the addon knows, for teams no player owns (NPC duels). Two parts:
--   shipped  Core/Data/CreatureData.lua, generated from real player data (tools/creature_library.lua); the only part
--            teams are drawn from, so every client of one addon version builds the same team from the same seed
--   learned  db.creatures.learned: every NPC my characters find (account-wide, any language), the input of the
--            next generated file; never used for teams
-- Pure: no client calls. The shipped entries are checked once on first use (a broken entry is dropped alone) and
-- kept sorted by npc id, whatever order the file has.
---@class CreatureLibraryModule
local CreatureLibrary = {}
addon.CreatureLibrary = CreatureLibrary

CreatureLibrary.MAXIMUM_LEARNED = 5000
CreatureLibrary.MAXIMUM_NAME_BYTES = 64
CreatureLibrary.MAXIMUM_LEVEL = 255
-- creature types never fielded in a team (totems)
CreatureLibrary.NO_TEAM_TYPES = { [11] = true }
CreatureLibrary.clientLocale = nil   -- the client's language (set by Core/Game/Catcher.lua; the learned names carry it)
CreatureLibrary.LOCALES = { deDE = true, enUS = true, enGB = true, frFR = true, esES = true, esMX = true, ruRU = true,
    itIT = true, ptBR = true, koKR = true, zhCN = true, zhTW = true }

---@class LibraryCreature
---@field npc integer
---@field lo integer lowest level seen
---@field hi integer highest level seen
---@field hl? integer 1: only a "??" level was seen, `lo`/`hi` are the highest lower bound (my level + 10) seen
---@field cls string classification
---@field disp? integer CreatureDisplayInfo id
---@field ty? integer creature type id
---@field sex? integer
---@field pw? integer power type
---@field cb? string class base (WARRIOR, PALADIN, ...)
---@field n? table<string, string> name per client language
---@field fam? table<string, string> family per client language

-- A name or family: clean UTF-8 of at most MAXIMUM_NAME_BYTES, no "|" (no escape sequences), not empty; else nil.
---@param value any
---@return string|nil
local function cleanName(value)
    local name = addon.Utility.CleanString(value, CreatureLibrary.MAXIMUM_NAME_BYTES)
    if not name or name == "" or name == "?" or name:find("|", 1, true) then return nil end
    return name
end

local shipped   -- { list = LibraryCreature[] sorted by npc, byNpc = table<integer, LibraryCreature>, dropped = integer }

---@param values any
---@return table<string, string>|nil
local function cleanNames(values)
    if type(values) ~= "table" then return nil end
    local clean, any = {}, false
    for locale, value in pairs(values) do
        local name = CreatureLibrary.LOCALES[locale] and cleanName(value)
        if name then clean[locale], any = name, true end
    end
    return any and clean or nil
end

-- A clean copy of a library entry (allow-listed fields, numbers clamped), or nil when it has no npc id or level.
---@param raw any
---@return LibraryCreature|nil
function CreatureLibrary.Sanitize(raw)
    if type(raw) ~= "table" then return nil end
    local SafeInteger, AzeCaught = addon.Utility.SafeInteger, addon.AzeCaught
    local npc = SafeInteger(raw.npc, 1, AzeCaught.MAXIMUM_ID)
    local low = SafeInteger(raw.lo, 1, CreatureLibrary.MAXIMUM_LEVEL)
    local high = SafeInteger(raw.hi, 1, CreatureLibrary.MAXIMUM_LEVEL)
    if not (npc and low and high) then return nil end
    if high < low then low, high = high, low end
    local classBase = addon.Utility.CleanString(raw.cb, 16)
    return { npc = npc, lo = low, hi = high, cls = AzeCaught.RARITY_MALUS[raw.cls] and raw.cls or "normal",
        disp = SafeInteger(raw.disp, 1, AzeCaught.MAXIMUM_ID), ty = SafeInteger(raw.ty, 1, 100), sex = SafeInteger(raw.sex, 1, 3),
        pw = SafeInteger(raw.pw, 0, 30), cb = classBase and classBase:match("^%u+$") and classBase or nil,
        n = cleanNames(raw.n), fam = cleanNames(raw.fam), hl = (raw.hl == 1 or raw.hl == true) and 1 or nil }
end

-- The shipped part, checked and sorted (built on first use; `CreatureLibrary.Reload()` forgets it).
---@return { list: LibraryCreature[], byNpc: table<integer, LibraryCreature>, dropped: integer, version: integer }
local function shippedPart()
    if shipped then return shipped end
    local data = type(addon.CreatureData) == "table" and addon.CreatureData or {}
    shipped = { list = {}, byNpc = {}, dropped = 0,
        version = addon.Utility.SafeInteger(data.DATA_VERSION, 0, 1000000) or 0 }
    for _, raw in ipairs(type(data.ENTRIES) == "table" and data.ENTRIES or {}) do
        local entry = CreatureLibrary.Sanitize(raw)
        if entry and not shipped.byNpc[entry.npc] then
            shipped.byNpc[entry.npc] = entry
            shipped.list[#shipped.list + 1] = entry
        else
            shipped.dropped = shipped.dropped + 1
        end
    end
    table.sort(shipped.list, function(left, right) return left.npc < right.npc end)
    return shipped
end

-- Forgets the checked shipped part (tests, the dev command after a data swap).
function CreatureLibrary.Reload() shipped = nil end

-- The shipped data version (0 without data).
---@return integer
function CreatureLibrary.Version() return shippedPart().version end

-- A shipped creature by npc id.
---@param npc integer
---@return LibraryCreature|nil
function CreatureLibrary.Get(npc) return shippedPart().byNpc[npc] end

-- Every shipped creature, sorted by npc id (do not change the entries).
---@return LibraryCreature[]
function CreatureLibrary.All() return shippedPart().list end

-- How many shipped entries were dropped as broken.
---@return integer
function CreatureLibrary.Dropped() return shippedPart().dropped end

-- The name in `locale`, else English, else any language (the first in sorted order), else "?".
---@param entry LibraryCreature
---@param locale? string
---@return string
function CreatureLibrary.Name(entry, locale)
    local names = type(entry) == "table" and entry.n
    if not names then return "?" end
    if locale and names[locale] then return names[locale] end
    if names.enUS then return names.enUS end
    local first
    for key in pairs(names) do if not first or key < first then first = key end end
    return first and names[first] or "?"
end

-- Whether an entry may be fielded in a team: it has a look and a creature type that fights.
---@param entry LibraryCreature
---@return boolean
function CreatureLibrary.CanField(entry)
    return type(entry) == "table" and entry.disp ~= nil and entry.ty ~= nil and not CreatureLibrary.NO_TEAM_TYPES[entry.ty]
end

---@class CreaturePoolFilter
---@field lo? integer the creature's level range must reach this level or higher
---@field hi? integer and start at this level or lower
---@field types? table<integer, boolean> only these creature types
---@field classes? table<string, boolean> only these classifications

-- The shipped creatures a team may draw from, sorted by npc id.
---@param filter? CreaturePoolFilter
---@return LibraryCreature[]
function CreatureLibrary.Pool(filter)
    filter = filter or {}
    local pool = {}
    for _, entry in ipairs(shippedPart().list) do
        if CreatureLibrary.CanField(entry)
            and (not filter.lo or entry.hi >= filter.lo) and (not filter.hi or entry.lo <= filter.hi)
            and (not filter.types or filter.types[entry.ty]) and (not filter.classes or filter.classes[entry.cls]) then
            pool[#pool + 1] = entry
        end
    end
    return pool
end

-- `count` different entries of `pool` in the order `random` picks them.
---@param pool LibraryCreature[]
---@param random fun(): number
---@param count integer
---@return LibraryCreature[]
function CreatureLibrary.Pick(pool, random, count)
    local left, picked = {}, {}
    for index = 1, #pool do left[index] = pool[index] end
    for _ = 1, math.min(count, #left) do
        local index = math.min(#left, 1 + math.floor(random() * #left))
        picked[#picked + 1] = table.remove(left, index)
    end
    return picked
end

-- A duel fighter of `entry` at creature level `level` (stats as a caught one of that level and classification at
-- arena level `arenaLevel`, 4 abilities its type may learn from `random`). Same inputs, same fighter.
---@param entry LibraryCreature
---@param level integer
---@param random fun(): number
---@param options? { arenaLevel?: integer, locale?: string }
---@return table|nil fighter an arena fighter snapshot with `mv`
function CreatureLibrary.Fighter(entry, level, random, options)
    if not CreatureLibrary.CanField(entry) then return nil end
    options = options or {}
    local Arena, AzeCaught = addon.Arena, addon.AzeCaught
    level = math.max(1, math.min(AzeCaught.MAXIMUM_LEVEL, math.floor(tonumber(level) or entry.lo)))
    local arenaLevel = math.max(1, math.min(Arena.MAXIMUM_LEVEL, math.floor(tonumber(options.arenaLevel) or 1)))
    local base = AzeCaught.CombatStats(entry.npc, { lvl = level, cls = entry.cls, st = { type = entry.ty } })
    local values = { atk = base.attack, def = base.defense, spd = base.speed,
        vit = math.floor((base.attack + base.defense) / 2 + 0.5) }
    local fighter = { npc = entry.npc, n = CreatureLibrary.Name(entry, options.locale), cls = entry.cls, disp = entry.disp,
        ty = entry.ty, al = arenaLevel, tl = level, ab = Arena.ABILITY_BY_TYPE[entry.ty] or "strike" }
    for _, stat in ipairs(Arena.STATS) do
        local value = values[stat] * (1 + Arena.LEVEL_BONUS * (arenaLevel - 1))
        fighter[stat] = math.max(1, math.min(Arena.MAXIMUM_STAT, math.floor(value + 0.5)))
    end
    fighter.mv = addon.DuelAbilities.RandomLoadout(entry.ty, random)
    return fighter
end

-- Merges the level range of `entry` into `held` (both library entries): real levels widen the range; a "??" bound
-- (`hl`) never changes a real range, the first real range replaces bounds, and among bounds the highest counts.
-- Returns whether `held` changed.
---@param held LibraryCreature
---@param entry LibraryCreature
---@return boolean
function CreatureLibrary.MergeLevels(held, entry)
    if entry.hl then
        if not held.hl or entry.hi <= held.hi then return false end
        held.lo, held.hi = entry.hi, entry.hi
        return true
    end
    if held.hl then
        held.lo, held.hi, held.hl = entry.lo, entry.hi, nil
        return true
    end
    local low, high = math.min(held.lo, entry.lo), math.max(held.hi, entry.hi)
    if low == held.lo and high == held.hi then return false end
    held.lo, held.hi = low, high
    return true
end

-- Merges `entry` into `held` (both clean library entries of one npc): the levels (MergeLevels), every field `held`
-- lacks, and names and families in languages it lacks. The classification stays `held`'s.
---@param held LibraryCreature
---@param entry LibraryCreature
function CreatureLibrary.Merge(held, entry)
    CreatureLibrary.MergeLevels(held, entry)
    for _, key in ipairs({ "disp", "ty", "sex", "pw", "cb" }) do if held[key] == nil then held[key] = entry[key] end end
    for _, key in ipairs({ "n", "fam" }) do
        for language, text in pairs(entry[key] or {}) do
            held[key] = held[key] or {}
            if held[key][language] == nil then held[key][language] = text end
        end
    end
end

------------------------------------------------------------------ the learned part

-- The account's learned creatures (db.creatures.learned), every table present.
---@return table<integer, table>
function CreatureLibrary.Learned()
    local database = addon.Store.db
    if type(database.creatures) ~= "table" then database.creatures = {} end
    if type(database.creatures.learned) ~= "table" then database.creatures.learned = {} end
    return database.creatures.learned
end

-- Notes a found NPC in the learned part (`information` as AzeCaught.NoteFound gets it; `locale` the client's
-- language; `classBase` the unit's class token). Fills what is missing and widens the level range. A "??" level
-- (`information.hidden`) is only a lower bound: it is kept as one (`hl`) while no real level is known, and the first
-- real level replaces the bounds. Returns whether something changed. Nothing in a read-only session or past
-- MAXIMUM_LEARNED new creatures.
---@param information NpcInformation
---@param locale? string
---@param classBase? string
---@return boolean
function CreatureLibrary.Learn(information, locale, classBase)
    if type(information) ~= "table" or addon.Store.db.readonly then return false end
    local Utility, AzeCaught = addon.Utility, addon.AzeCaught
    local npc = Utility.SafeInteger(information.npc, 1, AzeCaught.MAXIMUM_ID)
    local level = Utility.SafeInteger(information.level, 1, CreatureLibrary.MAXIMUM_LEVEL)
    if not npc or not level then return false end
    local hidden = information.hidden == true
    local learned = CreatureLibrary.Learned()
    local entry, changed = learned[npc], false
    if not entry then
        if Utility.Count(learned) >= CreatureLibrary.MAXIMUM_LEARNED then return false end
        entry, changed = { lo = level, hi = level, cls = "normal", hl = hidden and 1 or nil }, true
        learned[npc] = entry
    end
    local function set(key, value)
        if value ~= nil and entry[key] == nil then entry[key], changed = value, true end
    end
    if CreatureLibrary.MergeLevels(entry, { lo = level, hi = level, hl = hidden and 1 or nil }) then changed = true end
    local class = information.classification
    if AzeCaught.RARITY_MALUS[class] and class ~= "normal" and entry.cls == "normal" then entry.cls, changed = class, true end
    local stats = type(information.stats) == "table" and information.stats or {}
    set("disp", Utility.SafeInteger(information.display, 1, AzeCaught.MAXIMUM_ID))
    set("ty", AzeCaught.CreatureTypeID(stats.type, stats.typeName))
    set("sex", Utility.SafeInteger(stats.sex, 1, 3))
    set("pw", Utility.SafeInteger(stats.power, 0, 30))
    local token = Utility.CleanString(classBase, 16)
    set("cb", token and token:match("^%u+$") and token or nil)
    locale = CreatureLibrary.LOCALES[locale] and locale or "enUS"
    local name = cleanName(information.name)
    if name then
        entry.n = entry.n or {}
        if entry.n[locale] == nil then entry.n[locale], changed = name, true end
    end
    local family = cleanName(stats.family)
    if family then
        entry.fam = entry.fam or {}
        if entry.fam[locale] == nil then entry.fam[locale], changed = family, true end
    end
    return changed
end

-- Re-checks the learned part on load (SavedVariables are untrusted): broken entries dropped, fields clamped, at most
-- MAXIMUM_LEARNED kept (the lowest npc ids). Returns how many were dropped.
---@param savedVariables table
---@return integer
function CreatureLibrary.SanitizePersisted(savedVariables)
    local creatures = savedVariables.creatures
    if creatures == nil then return 0 end
    if type(creatures) ~= "table" then savedVariables.creatures = nil return 1 end
    local raw = type(creatures.learned) == "table" and creatures.learned or {}
    local ids, dropped = {}, 0
    for npc in pairs(raw) do
        if addon.Utility.SafeInteger(npc, 1, addon.AzeCaught.MAXIMUM_ID) == npc then ids[#ids + 1] = npc else dropped = dropped + 1 end
    end
    table.sort(ids)
    local clean = {}
    for index, npc in ipairs(ids) do
        local source = raw[npc]
        local entry = index <= CreatureLibrary.MAXIMUM_LEARNED and type(source) == "table"
            and CreatureLibrary.Sanitize({ npc = npc, lo = source.lo, hi = source.hi, cls = source.cls, disp = source.disp,
                ty = source.ty, sex = source.sex, pw = source.pw, cb = source.cb, n = source.n, fam = source.fam, hl = source.hl })
        if entry then
            entry.npc = nil
            -- the NPC duel record (found, lost, won), Core/Minigames/NpcDuels.lua
            local duel = type(source.duel) == "table" and source.duel or nil
            if duel then
                local SafeInteger = addon.Utility.SafeInteger
                entry.duel = { f = SafeInteger(duel.f, 0, 1e9) or 0, l = SafeInteger(duel.l, 0, 1e9) or 0, w = SafeInteger(duel.w, 0, 1e9) or 0,
                    t = SafeInteger(duel.t, 1, 4000000000), m = SafeInteger(duel.m, 1, 1000000), x = SafeInteger(duel.x, 1, 9999),
                    y = SafeInteger(duel.y, 1, 9999) }
                if not (entry.duel.m and entry.duel.x and entry.duel.y) then entry.duel.m, entry.duel.x, entry.duel.y = nil, nil, nil end
                entry.duel.last = addon.NpcDuels.SanitizeLast(duel.last)
            end
            clean[npc] = entry
        else
            dropped = dropped + 1
        end
    end
    local collected, last, collectDropped = addon.CreatureCollect.SanitizeStored(creatures)
    savedVariables.creatures = { learned = clean, collected = collected, last = last }
    return dropped + collectDropped
end
