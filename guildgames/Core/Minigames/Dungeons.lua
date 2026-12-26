local addonName, addon = ...

-- The Classic dungeons (pure; the client facts come from Api.DungeonFacts): which one I am inside (the instance map id
-- the client reports; every creature in it is hidden, so the bosses come from the shipped data) and that data: the
-- bosses in fighting order, their creatures, the names per client language.
---@class DungeonsModule
local Dungeons = {}
addon.Dungeons = Dungeons

-- The client's instance map id (GetInstanceInfo, 8th value) -> dungeon key. Ragefire Chasm (389) was read in game;
-- the others are the Classic map ids, to be confirmed by a visit.
Dungeons.INSTANCES = {
    [389] = "ragefire", [36] = "deadmines", [43] = "wailing", [33] = "shadowfang", [48] = "blackfathom",
    [34] = "stockade", [90] = "gnomeregan", [47] = "razorfenkraul", [189] = "scarlet", [129] = "razorfendowns",
    [70] = "uldaman", [209] = "zulfarrak", [349] = "maraudon", [109] = "sunkentemple", [230] = "blackrockdepths",
    [229] = "blackrockspire", [429] = "diremaul", [289] = "scholomance", [329] = "stratholme",
    [409] = "moltencore", [249] = "onyxia", [469] = "blackwing", [309] = "zulgurub", [509] = "aq20", [531] = "aq40",
    [533] = "naxxramas",
}
-- a dungeon the shipped data brings along names its own instance id
for _, dungeon in ipairs(type(addon.DungeonData) == "table" and addon.DungeonData.DUNGEONS or {}) do
    Dungeons.INSTANCES[dungeon.instance] = Dungeons.INSTANCES[dungeon.instance] or dungeon.key
end

-- The instance ids read in game so far (the others are the Classic map ids above, not yet checked by a visit).
Dungeons.CONFIRMED = { [389] = true, [229] = true }

-- The raids, which have an instance id but no shipped bosses yet: key, names per client language, level range.
Dungeons.RAIDS = {
    { key = "zulgurub", n = { enUS = "Zul'Gurub", deDE = "Zul'Gurub" }, lo = 60, hi = 60 },
    { key = "moltencore", n = { enUS = "Molten Core", deDE = "Geschmolzener Kern" }, lo = 60, hi = 60 },
    { key = "onyxia", n = { enUS = "Onyxia's Lair", deDE = "Onyxias Hort" }, lo = 60, hi = 60 },
    { key = "blackwing", n = { enUS = "Blackwing Lair", deDE = "Pechschwingenhort" }, lo = 60, hi = 60 },
    { key = "aq20", n = { enUS = "Ruins of Ahn'Qiraj", deDE = "Ruinen von Ahn'Qiraj" }, lo = 60, hi = 60 },
    { key = "aq40", n = { enUS = "Temple of Ahn'Qiraj", deDE = "Tempel von Ahn'Qiraj" }, lo = 60, hi = 60 },
    { key = "naxxramas", n = { enUS = "Naxxramas", deDE = "Naxxramas" }, lo = 60, hi = 60 },
}

---@class DungeonFacts
---@field instance? { kind?: string, id?: integer } what IsInInstance/GetInstanceInfo say (nil values: hidden)
---@field position? { x: number, y: number, continent?: integer } my world position (nil inside or when hidden)
---@field map? integer the uiMapID I am on
---@field combat? boolean

-- The dungeon I am inside, or nil: a known instance map id while the instance type is a dungeon or raid.
---@param facts DungeonFacts|nil
---@return string|nil key
function Dungeons.Inside(facts)
    local instance = type(facts) == "table" and facts.instance
    if type(instance) ~= "table" or (instance.kind ~= "party" and instance.kind ~= "raid") then return nil end
    return type(instance.id) == "number" and Dungeons.INSTANCES[instance.id] or nil
end

-- The shipped dungeon data (Core/Data/DungeonData.lua), indexed on first use. Entries that are not tables or lack
-- their key are skipped, so a broken data file shows as missing dungeons, not as an error.
local shipped
local function shippedPart()
    if shipped then return shipped end
    local data = type(addon.DungeonData) == "table" and addon.DungeonData or {}
    shipped = { dungeons = {}, creatures = {}, version = addon.Utility.SafeInteger(data.DATA_VERSION, 0, 1000000) or 0 }
    for _, creature in ipairs(type(data.CREATURES) == "table" and data.CREATURES or {}) do
        if type(creature) == "table" and type(creature.npc) == "number" then shipped.creatures[creature.npc] = creature end
    end
    shipped.bossOf = {}
    for _, dungeon in ipairs(type(data.DUNGEONS) == "table" and data.DUNGEONS or {}) do
        if type(dungeon) == "table" and type(dungeon.key) == "string" then
            shipped.dungeons[dungeon.key] = dungeon
            for _, npc in ipairs(type(dungeon.bosses) == "table" and dungeon.bosses or {}) do
                if type(npc) == "number" and not shipped.bossOf[npc] then shipped.bossOf[npc] = dungeon.key end
            end
        end
    end
    return shipped
end

-- The shipped dungeons' keys in the data's order.
---@return string[]
function Dungeons.List()
    local keys = {}
    local data = type(addon.DungeonData) == "table" and addon.DungeonData or {}
    for _, dungeon in ipairs(type(data.DUNGEONS) == "table" and data.DUNGEONS or {}) do
        if type(dungeon) == "table" and shippedPart().dungeons[dungeon.key] == dungeon then keys[#keys + 1] = dungeon.key end
    end
    return keys
end

-- Forgets the index (tests swap the data).
function Dungeons.Reload() shipped = nil end

---@return integer the shipped data's version (0 without data)
function Dungeons.DataVersion() return shippedPart().version end

-- A dungeon's shipped entry: { key, instance, n = names per client language, lo, hi, bosses = npc ids in fighting
-- order, trash = npc ids for boss teams }, or nil (unknown key, or a raid without data).
---@param key string|nil
---@return table|nil
function Dungeons.Info(key) return shippedPart().dungeons[key] end

-- A dungeon creature (boss or trash) by npc id, in the creature library's entry shape, or nil.
---@param npc integer|nil
---@return table|nil
function Dungeons.Creature(npc) return shippedPart().creatures[npc] end

-- The dungeon's bosses in fighting order (creature entries; ids without an entry are left out). Empty when unknown.
---@param key string|nil
---@return table[]
function Dungeons.Bosses(key)
    local list, dungeon = {}, Dungeons.Info(key)
    for _, npc in ipairs(dungeon and type(dungeon.bosses) == "table" and dungeon.bosses or {}) do
        local creature = Dungeons.Creature(npc)
        if creature then list[#list + 1] = creature end
    end
    return list
end

-- The dungeon's name in the client's language (enUS, then any, else the key).
---@param key string
---@param locale string|nil
---@return string
function Dungeons.Name(key, locale)
    local dungeon = Dungeons.Info(key)
    if not dungeon then return tostring(key) end
    local name = addon.CreatureLibrary.Name(dungeon, locale)
    return name ~= "?" and name or tostring(key)
end

-- The dungeon whose bubble shows: the one I am inside, when the shipped data has its bosses; else nil.
---@param facts DungeonFacts|nil
---@return string|nil key
function Dungeons.BubbleDungeon(facts)
    local key = Dungeons.Inside(facts)
    return key and #Dungeons.Bosses(key) > 0 and key or nil
end

-- The dungeon whose boss `npc` is (the first one listing it), or nil.
---@param npc integer|nil
---@return string|nil key
function Dungeons.BossOf(npc) return shippedPart().bossOf[npc] end

-- The boss of `key` at `index` (fighting order) as a dialogue NPC: its npc id, name in `locale`, its level (a "??"
-- boss: the dungeon's strongest boss level, as the data sets it), its classification and look, and where it belongs
-- (dungeon, index). Nil when there is no such boss.
---@param key string|nil
---@param index integer|nil
---@param locale string|nil
---@return DialogNpc|nil
function Dungeons.DialogNpc(key, index, locale)
    local boss = Dungeons.Bosses(key)[index]
    if not boss then return nil end
    local level = math.floor(tonumber(boss.hi) or tonumber(boss.lo) or 1)
    return { npc = boss.npc, name = addon.CreatureLibrary.Name(boss, locale), level = math.max(1, level), map = 0,
        classification = boss.cls, display = boss.disp, dungeon = key, index = index }
end
