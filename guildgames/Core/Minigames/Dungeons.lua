local addonName, addon = ...

-- Where the player is in relation to the Classic dungeons (pure; the client facts come from Api.DungeonFacts):
-- inside one (the instance map id the client reports) or at its meeting stone outside (my world position near a
-- stored stone point). Inside an instance every creature is hidden, so a dungeon duel only happens at the stone.
---@class DungeonsModule
local Dungeons = {}
addon.Dungeons = Dungeons

Dungeons.STONE_RANGE = 25   -- yards from a stone point within which I am "at the stone"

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

-- Meeting stone points, recorded in game with /ggd dungeon stone <key>. Each:
-- { keys = { dungeon key, ... } (one stone can serve several), continent = the world map id UnitPosition gives,
--   x, y = world yards (as Api.PlayerPosition returns them), map = the uiMapID I stood on (nil: any) }.
---@type { keys: string[], continent: integer, x: number, y: number, map?: integer }[]
Dungeons.STONES = {
    { keys = { "blackrockspire" }, continent = 0, x = -1186.4, y = -7960.8, map = 1428 },   -- Blackrock Mountain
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

-- The nearest stone on my continent (and my uiMap, when the stone names one) and its distance in yards, or nil.
---@param facts DungeonFacts|nil
---@param stones? table the stone list (default STONES)
---@return table|nil stone
---@return number|nil distance
function Dungeons.NearestStone(facts, stones)
    local position = type(facts) == "table" and facts.position
    if type(position) ~= "table" or type(position.x) ~= "number" or type(position.y) ~= "number" then return nil end
    local best, bestDistance
    for _, stone in ipairs(stones or Dungeons.STONES) do
        local sameWorld = stone.continent == nil or stone.continent == position.continent
        local sameMap = stone.map == nil or facts.map == nil or stone.map == facts.map
        if sameWorld and sameMap and type(stone.x) == "number" and type(stone.y) == "number" then
            local distance = math.sqrt((stone.x - position.x) ^ 2 + (stone.y - position.y) ^ 2)
            if not bestDistance or distance < bestDistance then best, bestDistance = stone, distance end
        end
    end
    return best, bestDistance
end

-- Where I am: { inside = key } in a known dungeon; { stone = stone, distance = yards } at a stone within STONE_RANGE;
-- { nearest = stone, distance = yards } when a stone is known but farther; {} when nothing is known.
---@param facts DungeonFacts|nil
---@param stones? table
---@return { inside?: string, stone?: table, nearest?: table, distance?: number }
function Dungeons.Where(facts, stones)
    local inside = Dungeons.Inside(facts)
    if inside then return { inside = inside } end
    local stone, distance = Dungeons.NearestStone(facts, stones)
    if not stone then return {} end
    if distance <= Dungeons.STONE_RANGE then return { stone = stone, distance = distance } end
    return { nearest = stone, distance = distance }
end

-- Whether the meeting stone can be used now: true and the stone, or false and why: "instance" (inside: creatures are
-- hidden), "combat", "position" (the client hides where I am), "far" (no stone within STONE_RANGE).
---@param facts DungeonFacts|nil
---@param stones? table
---@return boolean usable
---@return table|string stoneOrReason
function Dungeons.CanUseStone(facts, stones)
    facts = type(facts) == "table" and facts or {}
    local kind = type(facts.instance) == "table" and facts.instance.kind or nil
    if kind ~= nil and kind ~= "none" then return false, "instance" end
    if facts.combat then return false, "combat" end
    if type(facts.position) ~= "table" then return false, "position" end
    local where = Dungeons.Where(facts, stones)
    if not where.stone then return false, "far" end
    return true, where.stone
end

-- A stone point from where I stand, for the journal (and later Dungeons.STONES), or nil without a world position.
---@param key string the dungeon key
---@param facts DungeonFacts|nil
---@return table|nil
function Dungeons.StonePoint(key, facts)
    local position = type(facts) == "table" and facts.position
    if type(key) ~= "string" or not key:match("^%l+%d*$") then return nil end
    if type(position) ~= "table" or type(position.x) ~= "number" or type(position.y) ~= "number" then return nil end
    return { keys = { key }, continent = position.continent, x = math.floor(position.x * 10 + 0.5) / 10,
        y = math.floor(position.y * 10 + 0.5) / 10, map = facts.map }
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
